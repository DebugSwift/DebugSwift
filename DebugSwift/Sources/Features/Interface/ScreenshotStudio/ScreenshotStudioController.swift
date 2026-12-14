@preconcurrency import PhotosUI
import UIKit
@preconcurrency import UniformTypeIdentifiers

final class ScreenshotStudioController: BaseController {
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let previewView = UIView()
    private let previewGradient = CAGradientLayer()
    private let headlineLabel = UILabel()
    private let captionLabel = UILabel()
    private let deviceFrameView = UIView()
    private let screenshotImageView = UIImageView()
    private let emptyStateStack = UIStackView()
    private let dynamicIslandView = UIView()
    private let headlineEditor = UITextView()
    private let captionEditor = UITextView()
    private let headlinePlaceholder = UILabel()
    private let captionPlaceholder = UILabel()
    private let canvasControl = UISegmentedControl(
        items: ScreenshotCanvasPreset.allCases.map(\.title)
    )
    private let deviceFrameSwitch = UISwitch()
    private let exportButton = UIBarButtonItem(title: "Export", style: .done, target: nil, action: nil)

    private var selectedImage: UIImage?
    private var selectedBackground: ScreenshotStudioBackground = .aurora
    private var selectedCanvas: ScreenshotCanvasPreset = .iphone69
    private var showsDeviceFrame = true
    private var backgroundButtons: [UIButton] = []

    override init() {
        self.selectedImage = nil
        super.init()
    }

    init(initialImage: UIImage?) {
        self.selectedImage = initialImage
        super.init()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Screenshot Studio"
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.rightBarButtonItem = exportButton
        exportButton.target = self
        exportButton.action = #selector(exportScreenshot)
        exportButton.isEnabled = false

        setupLayout()
        updatePreview()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewGradient.frame = previewView.bounds
    }
}

extension ScreenshotStudioController {
    private func setupLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .interactive
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .fill
        contentStack.spacing = DebugSwiftTheme.Spacing.xLarge
        scrollView.addSubview(contentStack)

        contentStack.addArrangedSubview(makePreview())
        contentStack.addArrangedSubview(makeSection(title: "Screenshot", content: makeImportControls()))
        contentStack.addArrangedSubview(makeSection(title: "Your message", content: makeMessageControls()))
        contentStack.addArrangedSubview(makeSection(title: "Background", content: makeBackgroundControls()))
        contentStack.addArrangedSubview(makeSection(title: "Layout", content: makeLayoutControls()))

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28)
        ])
    }

    private func makePreview() -> UIView {
        configurePreviewSurface()
        configurePreviewText()
        configureDevicePreview()
        activatePreviewConstraints()
        return previewView
    }

    private func configurePreviewSurface() {
        previewView.translatesAutoresizingMaskIntoConstraints = false
        previewView.backgroundColor = selectedBackground.colors.first
        previewView.layer.cornerRadius = 24
        previewView.layer.cornerCurve = .continuous
        previewView.clipsToBounds = true

        previewGradient.startPoint = .zero
        previewGradient.endPoint = CGPoint(x: 1, y: 1)
        previewView.layer.insertSublayer(previewGradient, at: 0)
    }

    private func configurePreviewText() {
        headlineLabel.translatesAutoresizingMaskIntoConstraints = false
        headlineLabel.font = UIFontMetrics(forTextStyle: .title2).scaledFont(
            for: .systemFont(ofSize: 25, weight: .bold)
        )
        headlineLabel.adjustsFontForContentSizeCategory = true
        headlineLabel.textColor = .white
        headlineLabel.textAlignment = .center
        headlineLabel.numberOfLines = 3
        headlineLabel.minimumScaleFactor = 0.75
        headlineLabel.isAccessibilityElement = false

        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        captionLabel.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 14, weight: .medium)
        )
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.textColor = UIColor.white.withAlphaComponent(0.84)
        captionLabel.textAlignment = .center
        captionLabel.numberOfLines = 2
        captionLabel.isAccessibilityElement = false
        previewView.addSubview(headlineLabel)
        previewView.addSubview(captionLabel)
    }

    private func configureDevicePreview() {
        deviceFrameView.translatesAutoresizingMaskIntoConstraints = false
        deviceFrameView.backgroundColor = .black
        deviceFrameView.layer.cornerRadius = 28
        deviceFrameView.layer.cornerCurve = .continuous
        deviceFrameView.layer.borderColor = UIColor.white.withAlphaComponent(0.56).cgColor
        deviceFrameView.clipsToBounds = true

        screenshotImageView.translatesAutoresizingMaskIntoConstraints = false
        screenshotImageView.contentMode = .scaleAspectFill
        screenshotImageView.clipsToBounds = true
        deviceFrameView.addSubview(screenshotImageView)

        dynamicIslandView.translatesAutoresizingMaskIntoConstraints = false
        dynamicIslandView.backgroundColor = .black
        dynamicIslandView.layer.cornerRadius = 6
        dynamicIslandView.isUserInteractionEnabled = false
        deviceFrameView.addSubview(dynamicIslandView)

        emptyStateStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStateStack.axis = .vertical
        emptyStateStack.alignment = .center
        emptyStateStack.spacing = 8
        emptyStateStack.isUserInteractionEnabled = false
        let emptyIcon = UIImageView(image: UIImage(systemName: "photo"))
        emptyIcon.tintColor = UIColor.white.withAlphaComponent(0.72)
        emptyIcon.contentMode = .scaleAspectFit
        emptyIcon.translatesAutoresizingMaskIntoConstraints = false
        emptyIcon.widthAnchor.constraint(equalToConstant: 26).isActive = true
        emptyIcon.heightAnchor.constraint(equalToConstant: 26).isActive = true
        let emptyLabel = UILabel()
        emptyLabel.text = "Your screenshot goes here"
        emptyLabel.textColor = UIColor.white.withAlphaComponent(0.72)
        emptyLabel.font = .preferredFont(forTextStyle: .caption1)
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 2
        emptyStateStack.addArrangedSubview(emptyIcon)
        emptyStateStack.addArrangedSubview(emptyLabel)
        deviceFrameView.addSubview(emptyStateStack)
        previewView.addSubview(deviceFrameView)
        previewView.accessibilityIdentifier = "DebugSwift.screenshotStudio.preview"
        deviceFrameView.accessibilityIdentifier = "DebugSwift.screenshotStudio.deviceFrame"
    }

    private func activatePreviewConstraints() {
        NSLayoutConstraint.activate([
            headlineLabel.topAnchor.constraint(equalTo: previewView.topAnchor, constant: 24),
            headlineLabel.leadingAnchor.constraint(equalTo: previewView.leadingAnchor, constant: 22),
            headlineLabel.trailingAnchor.constraint(equalTo: previewView.trailingAnchor, constant: -22),

            captionLabel.topAnchor.constraint(equalTo: headlineLabel.bottomAnchor, constant: 7),
            captionLabel.leadingAnchor.constraint(equalTo: previewView.leadingAnchor, constant: 24),
            captionLabel.trailingAnchor.constraint(equalTo: previewView.trailingAnchor, constant: -24),

            deviceFrameView.topAnchor.constraint(equalTo: captionLabel.bottomAnchor, constant: 20),
            deviceFrameView.centerXAnchor.constraint(equalTo: previewView.centerXAnchor),
            deviceFrameView.widthAnchor.constraint(equalTo: previewView.widthAnchor, multiplier: 0.58),
            deviceFrameView.heightAnchor.constraint(equalTo: deviceFrameView.widthAnchor, multiplier: 2.16),
            deviceFrameView.bottomAnchor.constraint(equalTo: previewView.bottomAnchor, constant: -24),

            screenshotImageView.topAnchor.constraint(equalTo: deviceFrameView.topAnchor, constant: 5),
            screenshotImageView.leadingAnchor.constraint(equalTo: deviceFrameView.leadingAnchor, constant: 5),
            screenshotImageView.trailingAnchor.constraint(equalTo: deviceFrameView.trailingAnchor, constant: -5),
            screenshotImageView.bottomAnchor.constraint(equalTo: deviceFrameView.bottomAnchor, constant: -5),

            dynamicIslandView.topAnchor.constraint(equalTo: screenshotImageView.topAnchor, constant: 8),
            dynamicIslandView.centerXAnchor.constraint(equalTo: screenshotImageView.centerXAnchor),
            dynamicIslandView.widthAnchor.constraint(equalToConstant: 42),
            dynamicIslandView.heightAnchor.constraint(equalToConstant: 12),

            emptyStateStack.centerXAnchor.constraint(equalTo: screenshotImageView.centerXAnchor),
            emptyStateStack.centerYAnchor.constraint(equalTo: screenshotImageView.centerYAnchor),
            emptyStateStack.leadingAnchor.constraint(greaterThanOrEqualTo: screenshotImageView.leadingAnchor, constant: 8),
            emptyStateStack.trailingAnchor.constraint(lessThanOrEqualTo: screenshotImageView.trailingAnchor, constant: -8)
        ])
    }

    private func makeImportControls() -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = DebugSwiftTheme.Spacing.small

        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle("Choose a screenshot", for: .normal)
        button.setImage(UIImage(systemName: "photo"), for: .normal)
        button.tintColor = .white
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = DebugSwiftTheme.Colors.accent
        button.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        button.layer.cornerCurve = .continuous
        button.titleLabel?.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 15, weight: .semibold)
        )
        button.accessibilityIdentifier = "DebugSwift.screenshotStudio.import"
        button.accessibilityHint = "Choose an image from Photos or Files."
        button.addTarget(self, action: #selector(importScreenshot), for: .touchUpInside)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 50).isActive = true

        let helper = UILabel()
        helper.text = "Start with a screen capture from your app."
        helper.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .preferredFont(forTextStyle: .footnote))
        helper.adjustsFontForContentSizeCategory = true
        helper.textColor = DebugSwiftTheme.Colors.secondaryText
        helper.numberOfLines = 0

        stack.addArrangedSubview(button)
        stack.addArrangedSubview(helper)
        return stack
    }

    private func makeMessageControls() -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = DebugSwiftTheme.Spacing.small
        headlineEditor.text = "Your app, in its best light."
        captionEditor.text = "Show the moments that matter."
        stack.addArrangedSubview(makeTextEditor(
            title: "Headline",
            placeholder: "A short, memorable headline",
            editor: headlineEditor,
            placeholderLabel: headlinePlaceholder,
            identifier: "DebugSwift.screenshotStudio.headline"
        ))
        stack.addArrangedSubview(makeTextEditor(
            title: "Caption",
            placeholder: "Add a little more context",
            editor: captionEditor,
            placeholderLabel: captionPlaceholder,
            identifier: "DebugSwift.screenshotStudio.caption"
        ))
        return stack
    }

    private func makeTextEditor(
        title: String,
        placeholder: String,
        editor: UITextView,
        placeholderLabel: UILabel,
        identifier: String
    ) -> UIView {
        let card = UIView()
        card.backgroundColor = DebugSwiftTheme.Colors.surface
        card.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 1
        card.layer.borderColor = DebugSwiftTheme.Colors.separator.cgColor

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = title
        titleLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 12, weight: .semibold)
        )
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = DebugSwiftTheme.Colors.secondaryText

        editor.translatesAutoresizingMaskIntoConstraints = false
        editor.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: .preferredFont(forTextStyle: .body))
        editor.textColor = .white
        editor.backgroundColor = .clear
        editor.textContainerInset = .zero
        editor.textContainer.lineFragmentPadding = 0
        editor.isScrollEnabled = false
        editor.delegate = self
        editor.accessibilityIdentifier = identifier

        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        placeholderLabel.text = placeholder
        placeholderLabel.font = editor.font
        placeholderLabel.textColor = DebugSwiftTheme.Colors.tertiaryText
        placeholderLabel.isUserInteractionEnabled = false
        placeholderLabel.isHidden = !(editor.text ?? "").isEmpty
        placeholderLabel.numberOfLines = 1

        card.addSubview(titleLabel)
        card.addSubview(editor)
        card.addSubview(placeholderLabel)
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            titleLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            editor.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            editor.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            editor.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            editor.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
            editor.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            placeholderLabel.leadingAnchor.constraint(equalTo: editor.leadingAnchor),
            placeholderLabel.topAnchor.constraint(equalTo: editor.topAnchor, constant: 2)
        ])
        return card
    }

    private func makeBackgroundControls() -> UIView {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.alignment = .center
        stack.distribution = .equalSpacing
        stack.spacing = DebugSwiftTheme.Spacing.medium

        backgroundButtons = ScreenshotStudioBackground.allCases.map { background in
            let button = UIButton(type: .system)
            button.translatesAutoresizingMaskIntoConstraints = false
            button.backgroundColor = background.colors.first
            button.layer.cornerRadius = 22
            button.layer.cornerCurve = .continuous
            button.layer.borderWidth = 2
            button.accessibilityLabel = "\(background.title) background"
            button.accessibilityIdentifier = "DebugSwift.screenshotStudio.background.\(background.rawValue)"
            button.tag = background.rawValue
            button.addTarget(self, action: #selector(selectBackground(_:)), for: .touchUpInside)
            button.widthAnchor.constraint(equalToConstant: 44).isActive = true
            button.heightAnchor.constraint(equalToConstant: 44).isActive = true
            stack.addArrangedSubview(button)
            return button
        }
        updateBackgroundSelection()
        return stack
    }

    private func makeLayoutControls() -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = DebugSwiftTheme.Spacing.medium

        let sizeLabel = UILabel()
        sizeLabel.text = "Export size"
        sizeLabel.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 14, weight: .medium)
        )
        sizeLabel.adjustsFontForContentSizeCategory = true
        sizeLabel.textColor = DebugSwiftTheme.Colors.primaryText

        canvasControl.selectedSegmentIndex = selectedCanvas.rawValue
        canvasControl.accessibilityLabel = "Export size"
        canvasControl.accessibilityIdentifier = "DebugSwift.screenshotStudio.canvas"
        DebugSwiftTheme.apply(to: canvasControl)
        canvasControl.addTarget(self, action: #selector(canvasChanged(_:)), for: .valueChanged)

        let frameRow = UIStackView()
        frameRow.axis = .horizontal
        frameRow.alignment = .center
        frameRow.spacing = DebugSwiftTheme.Spacing.medium
        let frameLabel = UILabel()
        frameLabel.text = "Device frame"
        frameLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: .preferredFont(forTextStyle: .body))
        frameLabel.adjustsFontForContentSizeCategory = true
        frameLabel.textColor = DebugSwiftTheme.Colors.primaryText
        frameLabel.numberOfLines = 0
        deviceFrameSwitch.isOn = showsDeviceFrame
        deviceFrameSwitch.onTintColor = DebugSwiftTheme.Colors.success
        deviceFrameSwitch.accessibilityLabel = "Device frame"
        deviceFrameSwitch.accessibilityHint = "Include an iPhone frame around the screenshot."
        deviceFrameSwitch.accessibilityIdentifier = "DebugSwift.screenshotStudio.deviceFrameSwitch"
        deviceFrameSwitch.addTarget(self, action: #selector(deviceFrameChanged(_:)), for: .valueChanged)
        frameRow.addArrangedSubview(frameLabel)
        frameRow.addArrangedSubview(UIView())
        frameRow.addArrangedSubview(deviceFrameSwitch)

        stack.addArrangedSubview(sizeLabel)
        stack.addArrangedSubview(canvasControl)
        stack.addArrangedSubview(frameRow)
        return stack
    }

    private func makeSection(title: String, content: UIView) -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = DebugSwiftTheme.Spacing.small

        let heading = UILabel()
        heading.text = title
        heading.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 16, weight: .semibold)
        )
        heading.adjustsFontForContentSizeCategory = true
        heading.textColor = DebugSwiftTheme.Colors.secondaryText

        stack.addArrangedSubview(heading)
        stack.addArrangedSubview(content)
        return stack
    }
}

extension ScreenshotStudioController {
    private func updatePreview() {
        previewGradient.colors = selectedBackground.colors.map(\.cgColor)
        previewView.backgroundColor = selectedBackground.colors.first
        headlineLabel.text = headlineEditor.text
        captionLabel.text = captionEditor.text
        screenshotImageView.image = selectedImage
        emptyStateStack.isHidden = selectedImage != nil
        deviceFrameView.layer.borderWidth = showsDeviceFrame ? 5 : 0
        deviceFrameView.layer.cornerRadius = showsDeviceFrame ? 28 : 18
        dynamicIslandView.isHidden = !showsDeviceFrame || selectedImage == nil
        exportButton.isEnabled = selectedImage != nil
        headlinePlaceholder.isHidden = !headlineEditor.text.isEmpty
        captionPlaceholder.isHidden = !captionEditor.text.isEmpty
        updateBackgroundSelection()
    }

    private func updateBackgroundSelection() {
        for (index, button) in backgroundButtons.enumerated() {
            let isSelected = index == selectedBackground.rawValue
            button.layer.borderColor = isSelected
                ? UIColor.white.cgColor
                : UIColor.white.withAlphaComponent(0.2).cgColor
            button.setImage(isSelected ? UIImage(systemName: "checkmark") : nil, for: .normal)
            button.tintColor = .white
            button.accessibilityValue = isSelected ? "Selected" : nil
            button.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
    }

    private func presentPhotoPicker() {
        guard #available(iOS 14.0, *) else { return }
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.filter = .images
        configuration.selectionLimit = 1
        configuration.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }

    private func showImportError() {
        let alert = UIAlertController(
            title: "Couldn’t open image",
            message: "Choose a PNG, JPEG or HEIC screenshot and try again.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    @objc private func importScreenshot() {
        let picker = UIAlertController(title: "Add a screenshot", message: nil, preferredStyle: .actionSheet)
        if #available(iOS 14.0, *) {
            picker.addAction(UIAlertAction(title: "Choose from Photos", style: .default) { [weak self] _ in
                self?.presentPhotoPicker()
            })
        }
        picker.addAction(UIAlertAction(title: "Browse Files", style: .default) { [weak self] _ in
            let documentPicker: UIDocumentPickerViewController
            if #available(iOS 14.0, *) {
                documentPicker = UIDocumentPickerViewController(forOpeningContentTypes: [.image], asCopy: true)
            } else {
                documentPicker = UIDocumentPickerViewController(documentTypes: ["public.image"], in: .import)
            }
            documentPicker.delegate = self
            self?.present(documentPicker, animated: true)
        })
        picker.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        if let popover = picker.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(origin: CGPoint(x: view.bounds.midX, y: view.bounds.midY), size: .zero)
        }
        present(picker, animated: true)
    }

    @objc private func selectBackground(_ sender: UIButton) {
        guard let background = ScreenshotStudioBackground(rawValue: sender.tag) else { return }
        selectedBackground = background
        updatePreview()
    }

    @objc private func canvasChanged(_ sender: UISegmentedControl) {
        guard let canvas = ScreenshotCanvasPreset(rawValue: sender.selectedSegmentIndex) else { return }
        selectedCanvas = canvas
    }

    @objc private func deviceFrameChanged(_ sender: UISwitch) {
        showsDeviceFrame = sender.isOn
        updatePreview()
    }

    @objc private func exportScreenshot() {
        guard let selectedImage else { return }
        let image = ScreenshotStudioRenderer.render(
            image: selectedImage,
            configuration: ScreenshotStudioRenderConfiguration(
                headline: headlineEditor.text,
                caption: captionEditor.text,
                background: selectedBackground,
                canvas: selectedCanvas,
                showsDeviceFrame: showsDeviceFrame
            )
        )
        guard let data = image.pngData() else { return }

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("DebugSwift-Screenshot-\(UUID().uuidString).png")
        do {
            try data.write(to: fileURL, options: .atomic)
        } catch {
            let alert = UIAlertController(
                title: "Couldn’t export screenshot",
                message: "Try exporting again.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }

        let activity = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        activity.completionWithItemsHandler = { _, _, _, _ in
            try? FileManager.default.removeItem(at: fileURL)
        }
        if let popover = activity.popoverPresentationController {
            popover.barButtonItem = exportButton
        }
        present(activity, animated: true)
    }
}

extension ScreenshotStudioController: UITextViewDelegate {
    func textViewDidChange(_: UITextView) {
        updatePreview()
    }
}

@available(iOS 14.0, *)
extension ScreenshotStudioController: PHPickerViewControllerDelegate {
    func picker(_: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        dismiss(animated: true)
        guard let provider = results.first?.itemProvider else { return }
        provider.loadDataRepresentation(forTypeIdentifier: "public.image") { [weak self] data, _ in
            guard let data else { return }
            Task { @MainActor [weak self] in
                guard let self, let image = UIImage(data: data) else {
                    self?.showImportError()
                    return
                }
                self.selectedImage = image
                self.updatePreview()
            }
        }
    }
}

extension ScreenshotStudioController: UIDocumentPickerDelegate {
    func documentPicker(_: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
            showImportError()
            return
        }
        selectedImage = image
        updatePreview()
    }
}
