//
//  RawBodyViewController.swift
//  DebugSwift
//
//  Created by DebugSwift on 14/01/26.
//

import UIKit

final class RawBodyViewController: BaseController {
    private let data: Data?
    private let headers: [String: Any]?
    private let bodyTitle: String
    private let isRequest: Bool
    private let endpoint: String?
    private var document: RawBodyDocument?
    
    // MARK: Search state
    
    /// Seconds to wait after typing before searching (large responses).
    var searchDebounce: TimeInterval = 0.25
    /// Search large responses off the main thread (tests turn this off).
    var searchesInBackground = true
    private var searchGeneration = 0
    private var searchQuery = ""
    private var matches: [SearchMatch] = []
    private var currentMatch: Int?
    private var pendingSearch: DispatchWorkItem?
    
    private lazy var matchCountLabel: UILabel = {
        let label = UILabel()
        label.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        label.textAlignment = .center
        label.accessibilityIdentifier = "rawBody.searchCount"
        return label
    }()
    
    private lazy var previousMatchButton = makeMatchButton(
        systemName: "chevron.up", identifier: "rawBody.searchPrev", action: #selector(showPreviousMatch)
    )
    private lazy var nextMatchButton = makeMatchButton(
        systemName: "chevron.down", identifier: "rawBody.searchNext", action: #selector(showNextMatch)
    )
    
    /// Floating "‹ 2 of 9 ›" pill, shown while a search is active.
    private lazy var matchBar: UIView = {
        let stack = UIStackView(arrangedSubviews: [previousMatchButton, matchCountLabel, nextMatchButton])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        
        let container = UIView()
        container.backgroundColor = UIColor(white: 0.18, alpha: 0.98)
        container.layer.cornerRadius = 16
        container.layer.borderWidth = 1
        container.layer.borderColor = UIColor.white.withAlphaComponent(0.2).cgColor
        container.translatesAutoresizingMaskIntoConstraints = false
        container.isHidden = true
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 2),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -2),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -6),
            matchCountLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 72)
        ])
        return container
    }()
    
    private func makeMatchButton(systemName: String, identifier: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: systemName), for: .normal)
        button.tintColor = .white
        button.accessibilityIdentifier = identifier
        button.addTarget(self, action: action, for: .touchUpInside)
        button.widthAnchor.constraint(equalToConstant: 32).isActive = true
        button.heightAnchor.constraint(equalToConstant: 32).isActive = true
        return button
    }
    
    /// Seconds the selection must stay unchanged before it is copied
    /// (selection handles report every drag step, not just the end).
    var selectionCopyDelay: TimeInterval = 0.4
    private var pendingCopy: DispatchWorkItem?
    
    /// Floating "Copy" next to "Select All": the selection is copied automatically,
    /// but this makes it explicit and works again after the clipboard changed.
    private lazy var floatingCopyButton: UIButton = {
        let button = makeFloatingButton(title: "Copy", identifier: "rawBody.copySelection")
        button.addTarget(self, action: #selector(copySelectionTapped), for: .touchUpInside)
        return button
    }()

    private func makeFloatingButton(title: String, identifier: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        button.backgroundColor = UIColor(white: 0.18, alpha: 0.98)
        button.layer.cornerRadius = 14
        button.layer.borderWidth = 1
        button.layer.borderColor = UIColor.white.withAlphaComponent(0.2).cgColor
        button.contentEdgeInsets = UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16)
        button.accessibilityIdentifier = identifier
        button.isHidden = true
        return button
    }

    @objc private func copySelectionTapped() {
        pendingCopy?.cancel()
        copySelectionNow()
    }

    /// Floating "Select All" shown above a text selection. Selecting copies
    /// automatically, so this is the one extra action left to offer. (The
    /// system edit menu is not reliably shown inside the debugger window.)
    private lazy var selectAllButton: UIButton = {
        let button = makeFloatingButton(title: "Select All", identifier: "rawBody.selectAll")
        button.addTarget(self, action: #selector(selectWholeText), for: .touchUpInside)
        return button
    }()
    
    /// Non-modal confirmation, so the text selection is kept.
    private lazy var toastLabel: UILabel = {
        let label = PaddedToastLabel()
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        label.backgroundColor = UIColor(white: 0.18, alpha: 0.98)
        label.layer.cornerRadius = 12
        label.layer.masksToBounds = true
        label.textAlignment = .center
        label.alpha = 0
        label.accessibilityIdentifier = "rawBody.toast"
        return label
    }()
    /// Opening lines of the JSON regions that are currently collapsed.
    private var collapsedLines: Set<Int> = []
    /// Headers start folded; tapping the "Headers" title (or a header match) opens them.
    private var headersCollapsed = true

    /// A huge response is shown as a window of body rows `firstRow..<rowLimit`
    /// that grows in both directions as the user scrolls, instead of laying out
    /// everything up front.
    static let rowChunk = 400
    private(set) var firstRow = 0
    private(set) var rowLimit = RawBodyViewController.rowChunk
    private var hasMoreRows = false
    /// True while the text is being rebuilt; scroll callbacks fired by that must not re-enter.
    private var isRendering = false
    /// Pinch zoom, applied on top of the base font. Not remembered between screens.
    private(set) var zoom: CGFloat = 1
    private var zoomAtPinchStart: CGFloat = 1
    static let zoomRange: ClosedRange<CGFloat> = 0.6...3
    
    /// Full URL of the request, small, above the text.
    private lazy var endpointLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .monospacedSystemFont(ofSize: 9, weight: .regular)
        label.textColor = .systemGray
        label.numberOfLines = 0
        label.lineBreakMode = .byCharWrapping
        label.text = endpoint
        label.accessibilityIdentifier = "rawBody.endpoint"
        return label
    }()

    private lazy var textView: UITextView = {
        let textView = UITextView()
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.backgroundColor = .black
        textView.textColor = .white
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.isEditable = false
        textView.alwaysBounceVertical = true // bounce even when the content fits
        textView.isSelectable = true
        textView.delegate = self
        return textView
    }()
    
    private let loadingIndicator: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .large)
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.hidesWhenStopped = true
        return indicator
    }()
    
    init(data: Data?, headers: [String: Any]?, title: String, isRequest: Bool, endpoint: String? = nil) {
        self.endpoint = endpoint
        self.data = data
        self.headers = headers
        self.bodyTitle = title
        self.isRequest = isRequest
        super.init()
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadContent()
    }
    
    private func setupUI() {
        title = bodyTitle
        view.backgroundColor = .black
        
        view.addSubview(endpointLabel)
        view.addSubview(textView)
        view.addSubview(loadingIndicator)
        view.addSubview(floatingCopyButton)
        view.addSubview(selectAllButton)
        view.addSubview(toastLabel)
        view.addSubview(matchBar)
        
        NSLayoutConstraint.activate([
            matchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            matchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            endpointLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: endpoint == nil ? 0 : 4),
            endpointLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            endpointLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            textView.topAnchor.constraint(equalTo: endpointLabel.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor), // stay clear of the tab bar
            
            loadingIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        
        // Tap on a ▾/▸ marker (or a collapsed "… n keys" summary) folds that region.
        // Selection stays native: long-press / double-tap select text, and the
        // system menu copies just the selection.
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        textView.addGestureRecognizer(tap)

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.delegate = self
        textView.addGestureRecognizer(pinch)
        
        navigationItem.rightBarButtonItems = [copyButton, foldButton]
        setupSearch()
    }

    private func setupSearch() {
        let search = UISearchController(searchResultsController: nil)
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        search.searchBar.placeholder = "Search headers and body..."
        search.searchBar.delegate = self
        search.hidesNavigationBarDuringPresentation = false
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
    }
    
    private lazy var copyButton = UIBarButtonItem(
        image: UIImage(systemName: "doc.on.doc"),
        style: .plain,
        target: self,
        action: #selector(showCopyOptions)
    )
    
    private lazy var foldButton: UIBarButtonItem = {
        let item = UIBarButtonItem(
            image: UIImage(systemName: "arrow.up.and.line.horizontal.and.arrow.down"),
            style: .plain,
            target: self,
            action: #selector(toggleFoldAll)
        )
        item.accessibilityLabel = "Collapse or expand all"
        item.isEnabled = false
        return item
    }()
    
    private func loadContent() {
        let capturedData = data
        let capturedHeaders = headers?.map { ($0.key, "\($0.value)") } ?? []
        let totalSize = (data?.count ?? 0) + estimatedHeadersSize()
        let font = textView.font ?? .monospacedSystemFont(ofSize: 12, weight: .regular)

        // For large data, format and colour off the main thread.
        if totalSize > 100_000 {
            loadingIndicator.startAnimating()
            textView.isHidden = true

            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let document = RawBodyFormatter.document(data: capturedData, headers: capturedHeaders, font: font)
                DispatchQueue.main.async {
                    self?.show(document)
                    self?.textView.isHidden = false
                    self?.loadingIndicator.stopAnimating()
                }
            }
        } else {
            show(RawBodyFormatter.document(data: capturedData, headers: capturedHeaders, font: font))
        }
    }

    private func show(_ document: RawBodyDocument) {
        self.document = document
        firstRow = 0
        rowLimit = Self.rowChunk
        foldButton.isEnabled = !document.foldableLines.isEmpty
        if searchQuery.isEmpty {
            render()
        } else {
            applySearch() // a query typed while a large response was still loading
        }
    }

    /// Re-renders the text for the current fold and search state. Keeps the
    /// scroll position, or centres the current match when `scrollToMatch`.
    /// Copy of `text` with every font scaled by `factor`.
    private static func scaled(_ text: NSAttributedString, by factor: CGFloat) -> NSAttributedString {
        let result = NSMutableAttributedString(attributedString: text)
        result.enumerateAttribute(.font, in: NSRange(location: 0, length: result.length)) { value, range, _ in
            guard let font = value as? UIFont else { return }
            result.addAttribute(.font, value: font.withSize(font.pointSize * factor), range: range)
        }
        return result
    }

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        switch gesture.state {
        case .began:
            zoomAtPinchStart = zoom
        case .changed:
            setZoom(zoomAtPinchStart * gesture.scale)
        default:
            break
        }
    }

    /// Re-renders at a new zoom, keeping the same part of the text on screen.
    func setZoom(_ value: CGFloat) {
        let new = min(max(value, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
        guard abs(new - zoom) > 0.02, !isRendering else { return }
        let ratio = new / zoom
        let offset = textView.contentOffset
        zoom = new
        render(keepOffset: false)
        let maxY = max(textView.contentSize.height - textView.bounds.height, 0)
        textView.contentOffset = CGPoint(x: offset.x, y: min(max(offset.y * ratio, 0), maxY))
    }

    private func render(scrollToMatch: Bool = false, keepOffset: Bool = true) {
        guard let document, !isRendering else { return }
        isRendering = true
        defer { isRendering = false }
        selectAllButton.isHidden = true
        floatingCopyButton.isHidden = true
        pendingCopy?.cancel()
        let offset = textView.contentOffset
        let built = document.attributed(
            collapsed: collapsedLines, matches: matches, current: currentMatch,
            rowRange: firstRow..<rowLimit, headersCollapsed: headersCollapsed
        )
        textView.attributedText = zoom == 1 ? built : Self.scaled(built, by: zoom)
        hasMoreRows = document.rowCount(collapsed: collapsedLines) > rowLimit
        textView.layoutIfNeeded()
        if scrollToMatch, let current = currentMatch, scrollToHighlight(index: current) { return }
        guard keepOffset else { return }
        let maxY = max(textView.contentSize.height - textView.bounds.height, 0)
        textView.contentOffset = CGPoint(x: offset.x, y: min(offset.y, maxY))
    }

    // MARK: - Search

    private func applySearch() {
        searchGeneration += 1
        guard let document else {
            updateMatchBar()
            return
        }
        let query = searchQuery
        guard !query.isEmpty, searchesInBackground, document.isLarge else {
            finishSearch(document.matches(for: query))
            return
        }

        // Scanning a big response takes a while; keep typing responsive and drop
        // the result if the query changed in the meantime.
        let generation = searchGeneration
        matchBar.isHidden = false
        matchCountLabel.text = "Searching…"
        previousMatchButton.isEnabled = false
        nextMatchButton.isEnabled = false
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = document.matches(for: query)
            DispatchQueue.main.async {
                guard let self, generation == self.searchGeneration else { return }
                self.finishSearch(found)
            }
        }
    }

    private func finishSearch(_ found: [SearchMatch]) {
        matches = found
        currentMatch = found.isEmpty ? nil : 0
        revealCurrentMatch()
        updateMatchBar()
        render(scrollToMatch: true)
    }

    private func revealCurrentMatch() {
        guard let document, let current = currentMatch else { return }
        collapsedLines = document.collapsed(revealing: matches[current], from: collapsedLines)
        if case .header = matches[current].location { headersCollapsed = false }
        // The match may be outside the rendered window: re-centre the window on it.
        if let row = document.row(of: matches[current], collapsed: collapsedLines),
           row < firstRow || row >= rowLimit {
            firstRow = max(row - Self.rowChunk / 2, 0)
            rowLimit = firstRow + Self.rowChunk
        }
    }

    private func moveToMatch(forward: Bool) {
        guard let next = RawBodySearch.step(from: currentMatch, count: matches.count, forward: forward) else { return }
        currentMatch = next
        revealCurrentMatch()
        updateMatchBar()
        render(scrollToMatch: true)
    }

    private func updateMatchBar() {
        matchBar.isHidden = searchQuery.isEmpty
        if let current = currentMatch {
            matchCountLabel.text = "\(current + 1) of \(matches.count)"
        } else {
            matchCountLabel.text = "No results"
        }
        previousMatchButton.isEnabled = !matches.isEmpty
        nextMatchButton.isEnabled = !matches.isEmpty
        view.bringSubviewToFront(matchBar)
    }

    /// Centres the highlighted match `index`. Returns `false` when it is not rendered.
    private func scrollToHighlight(index: Int) -> Bool {
        var target: NSRange?
        let attributed = textView.attributedText ?? NSAttributedString()
        attributed.enumerateAttribute(
            RawBodySearch.matchKey,
            in: NSRange(location: 0, length: attributed.length)
        ) { value, range, stop in
            if let value = value as? Int, value == index {
                target = range
                stop.pointee = true
            }
        }
        guard let target else { return false }

        // UITextView lays text out lazily, so positions (and contentSize) far
        // down are estimates until the whole container is laid out.
        let layoutManager = textView.layoutManager
        layoutManager.ensureLayout(for: textView.textContainer)
        let glyphs = layoutManager.glyphRange(forCharacterRange: target, actualCharacterRange: nil)
        let rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: textView.textContainer)
        let contentHeight = layoutManager.usedRect(for: textView.textContainer).height
            + textView.textContainerInset.top + textView.textContainerInset.bottom
        let maxY = max(contentHeight - textView.bounds.height, 0)
        let y = rect.midY + textView.textContainerInset.top - textView.bounds.height / 3
        textView.setContentOffset(CGPoint(x: 0, y: min(max(y, 0), maxY)), animated: false)
        return true
    }

    @objc private func showNextMatch() { moveToMatch(forward: true) }
    @objc private func showPreviousMatch() { moveToMatch(forward: false) }

    // MARK: - Folding

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let point = gesture.location(in: textView)
        guard let line = foldTarget(near: point) else { return }

        if line == RawBodyFormatter.headersFoldKey {
            headersCollapsed.toggle()
        } else if collapsedLines.contains(line) {
            collapsedLines.remove(line)
        } else {
            collapsedLines.insert(line)
        }
        render()
    }

    /// The fold control closest to `point`, if one is within reach. The ▾/▸
    /// marker is tiny, so its tap area is widened to at least 44×44 pt.
    func foldTarget(near point: CGPoint) -> Int? {
        let storage = textView.textStorage
        guard storage.length > 0 else { return nil }
        let layoutManager = textView.layoutManager
        let container = textView.textContainer
        let inset = textView.textContainerInset
        let local = CGPoint(x: point.x - inset.left, y: point.y - inset.top)
        let lineHeight = (textView.font?.lineHeight ?? 14) * zoom
        let text = storage.string as NSString

        var best: (line: Int, distance: CGFloat)?
        var scanned = Set<Int>()
        for dy in [-lineHeight, 0, lineHeight] {
            let probe = CGPoint(x: 0, y: local.y + dy)
            let glyph = layoutManager.glyphIndex(for: probe, in: container)
            let character = min(layoutManager.characterIndexForGlyph(at: glyph), storage.length - 1)
            let paragraph = text.lineRange(for: NSRange(location: character, length: 0))
            guard scanned.insert(paragraph.location).inserted else { continue }

            storage.enumerateAttribute(JSONFolding.foldKey, in: paragraph) { value, range, _ in
                guard let line = value as? Int else { return }
                let glyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
                var rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: container)
                rect = rect.insetBy(dx: -max((44 - rect.width) / 2, 8), dy: -max((44 - rect.height) / 2, 4))
                guard rect.contains(local) else { return }
                let distance = hypot(rect.midX - local.x, rect.midY - local.y)
                if best == nil || distance < best!.distance { best = (line, distance) }
            }
        }
        return best?.line
    }

    @objc private func toggleFoldAll() {
        guard let document else { return }
        collapsedLines = collapsedLines.isEmpty ? document.collapsedAllExceptRoot : []
        render()
    }

    private func estimatedHeadersSize() -> Int {
        Self.calculateHeadersSize(headers)
    }

    private static func calculateHeadersSize(_ headers: [String: Any]?) -> Int {
        guard let headers = headers else { return 0 }
        return headers.reduce(0) { $0 + $1.key.count + "\($1.value)".count }
    }

    @objc private func showCopyOptions() {
        let alert = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        let rawTitle = isRequest ? "Copy Raw Request" : "Copy Raw Response"
        
        alert.addAction(UIAlertAction(title: rawTitle, style: .default) { [weak self] _ in
            self?.copyRawContent()
        })
        
        alert.addAction(UIAlertAction(title: "Copy JSON Body", style: .default) { [weak self] _ in
            self?.copyJSONBody()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = copyButton
        }
        
        present(alert, animated: true)
    }
    
    private func copyRawContent() {
        UIPasteboard.general.string = document?.plainText ?? ""
        showCopyConfirmation()
    }
    
    private func copyJSONBody() {
        let body = data.flatMap { RawBodyFormatter.prettyJSON(from: $0) ?? $0.formattedString() } ?? "No data"
        UIPasteboard.general.string = body
        showCopyConfirmation()
    }
    
    private func showCopyConfirmation() {
        let alert = UIAlertController(title: nil, message: "Copied to clipboard", preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            alert.dismiss(animated: true)
        }
    }
}

// MARK: - UIGestureRecognizerDelegate

extension RawBodyViewController: UIGestureRecognizerDelegate {
    func gestureRecognizer(
        _: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer
    ) -> Bool {
        true
    }
}

// MARK: - Selection copy

extension RawBodyViewController: UITextViewDelegate {

    func textViewDidChangeSelection(_ textView: UITextView) {
        updateSelectAllButton()
        scheduleSelectionCopy()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === textView else { return }
        updateSelectAllButton()
        loadMoreRowsIfNeeded()
    }

    /// Grows the rendered window when the user gets within two screens of an edge.
    private func loadMoreRowsIfNeeded() {
        guard !isRendering else { return }
        let height = textView.bounds.height
        let offsetY = textView.contentOffset.y

        if hasMoreRows, textView.contentSize.height - (offsetY + height) < height * 2 {
            rowLimit += Self.rowChunk
            render()
        } else if firstRow > 0, offsetY < height * 2 {
            prependRows()
        }
    }

    /// Adds rows above the window without moving what the user is looking at.
    private func prependRows() {
        let layoutManager = textView.layoutManager
        let inset = textView.textContainerInset
        let oldLength = textView.attributedText.length

        // Anchor: the line at the top of the screen, and how far into it we are.
        let point = CGPoint(x: 0, y: max(textView.contentOffset.y - inset.top, 0))
        let glyph = layoutManager.glyphIndex(for: point, in: textView.textContainer)
        let character = layoutManager.characterIndexForGlyph(at: glyph)
        let oldY = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY
        let within = textView.contentOffset.y - (oldY + inset.top)

        firstRow = max(firstRow - Self.rowChunk, 0)
        render(keepOffset: false)

        // Only rows were added above, so the anchor moved by the added length.
        let target = min(character + (textView.attributedText.length - oldLength), textView.attributedText.length - 1)
        layoutManager.ensureLayout(forCharacterRange: NSRange(location: 0, length: target + 1))
        let newGlyph = layoutManager.glyphIndexForCharacter(at: target)
        let newY = layoutManager.lineFragmentRect(forGlyphAt: newGlyph, effectiveRange: nil).minY
        textView.contentOffset = CGPoint(x: 0, y: newY + inset.top + within)
    }

    /// Copies the selection once it has stopped changing (i.e. the drag ended).
    private func scheduleSelectionCopy() {
        pendingCopy?.cancel()
        guard textView.selectedRange.length > 0 else { return }

        let work = DispatchWorkItem { [weak self] in self?.copySelectionNow() }
        pendingCopy = work
        DispatchQueue.main.asyncAfter(deadline: .now() + selectionCopyDelay, execute: work)
    }

    private func copySelectionNow() {
        let range = textView.selectedRange
        guard range.length > 0 else { return }
        UIPasteboard.general.string = JSONFolding.text(in: textView.attributedText, range: range)
        showToast("Copied")
    }

    /// Shows "Select All" above the selection; hidden when nothing is selected
    /// or everything already is.
    fileprivate func updateSelectAllButton() {
        let everything = NSRange(location: 0, length: textView.attributedText.length)
        let hideAll = {
            self.selectAllButton.isHidden = true
            self.floatingCopyButton.isHidden = true
        }
        guard let range = textView.selectedTextRange, !range.isEmpty else { return hideAll() }
        let rect = view.convert(textView.firstRect(for: range), from: textView)
        guard !rect.isNull, !rect.isInfinite else { return hideAll() }

        // "Copy" is always offered; "Select All" only while something is left to select.
        let buttons = textView.selectedRange == everything ? [floatingCopyButton] : [floatingCopyButton, selectAllButton]
        buttons.forEach { $0.sizeToFit() }
        let gap: CGFloat = 8
        let totalWidth = buttons.reduce(0) { $0 + $1.bounds.width } + gap * CGFloat(buttons.count - 1)
        let height = buttons[0].bounds.height
        var originY = rect.minY - height - 8
        if originY < view.safeAreaInsets.top { originY = rect.maxY + 8 }
        var x = min(max(rect.midX - totalWidth / 2, 8), max(view.bounds.width - totalWidth - 8, 8))

        let visible = view.bounds.intersects(rect) // selection scrolled away
        for button in [floatingCopyButton, selectAllButton] {
            button.isHidden = !(visible && buttons.contains(button))
        }
        for button in buttons {
            button.frame = CGRect(x: x, y: originY, width: button.bounds.width, height: height)
            x += button.bounds.width + gap
            view.bringSubviewToFront(button)
        }
    }

    @objc fileprivate func selectWholeText() {
        if hasMoreRows || firstRow > 0 || headersCollapsed { // "all" must mean the whole response, not just what is rendered
            headersCollapsed = false
            firstRow = 0
            rowLimit = .max
            render()
        }
        textView.selectedRange = NSRange(location: 0, length: textView.attributedText.length)
        // Programmatic changes may not reach the delegate; update explicitly.
        updateSelectAllButton()
        scheduleSelectionCopy()
    }

    fileprivate func showToast(_ message: String) {
        toastLabel.text = message
        toastLabel.sizeToFit()
        let size = toastLabel.bounds.size
        toastLabel.frame = CGRect(
            x: (view.bounds.width - size.width) / 2,
            y: view.bounds.height - view.safeAreaInsets.bottom - size.height - 90,
            width: size.width,
            height: size.height
        )
        view.bringSubviewToFront(toastLabel)
        toastLabel.layer.removeAllAnimations()
        toastLabel.alpha = 1
        UIView.animate(withDuration: 0.3, delay: 1.0, options: [.allowUserInteraction]) {
            self.toastLabel.alpha = 0
        }
    }
}

private final class PaddedToastLabel: UILabel {
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let base = super.sizeThatFits(size)
        return CGSize(width: base.width + 28, height: base.height + 14)
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.insetBy(dx: 14, dy: 7))
    }
}

// MARK: - UISearchResultsUpdating

extension RawBodyViewController: UISearchResultsUpdating, UISearchBarDelegate {

    func updateSearchResults(for searchController: UISearchController) {
        searchQuery = searchController.searchBar.text ?? ""
        pendingSearch?.cancel()

        if searchDebounce <= 0 || searchQuery.isEmpty {
            applySearch()
            return
        }
        let work = DispatchWorkItem { [weak self] in self?.applySearch() }
        pendingSearch = work
        DispatchQueue.main.asyncAfter(deadline: .now() + searchDebounce, execute: work)
    }

    /// Return on the keyboard jumps to the next match.
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        moveToMatch(forward: true)
    }
}
