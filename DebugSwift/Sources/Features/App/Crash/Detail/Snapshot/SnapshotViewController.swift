//
//  SnapshotViewController.swift
//  DebugSwift
//
//  Created by Matheus Gois on 20/12/23.
//

import UIKit

final class SnapshotViewController: BaseController {
    // MARK: - Properties

    private let descriptionLabel: UILabel = {
        let label = UILabel()
        label.numberOfLines = .zero
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = DebugSwiftTheme.Colors.secondaryText
        return label
    }()

    private let imageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.backgroundColor = DebugSwiftTheme.Colors.surface
        return imageView
    }()

    private let snapshot: UIImage

    // MARK: - Initialization

    init(title: String? = nil, image: UIImage, description: String = "") {
        snapshot = image
        imageView.image = image
        descriptionLabel.text = description
        descriptionLabel.isHidden = description.isEmpty
        super.init()

        self.title = title ?? "Snapshot"
    }

    // MARK: - View Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupShareButton()
    }

    // MARK: - UI Setup

    private func setupUI() {
        view.backgroundColor = DebugSwiftTheme.Colors.canvas

        view.addSubview(descriptionLabel)
        view.addSubview(imageView)

        NSLayoutConstraint.activate([
            descriptionLabel.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 20
            ),
            descriptionLabel.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -20
            ),
            descriptionLabel.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 16
            )
        ])

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 20
            ),
            imageView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -20
            ),
            imageView.topAnchor.constraint(equalTo: descriptionLabel.bottomAnchor, constant: 12),
            imageView.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -16
            )
        ])

        imageView.layer.cornerRadius = 12
        imageView.layer.cornerCurve = .continuous
        imageView.layer.masksToBounds = true
    }

    private func setupShareButton() {
        let shareButton = UIBarButtonItem(
            barButtonSystemItem: .action,
            target: self,
            action: #selector(shareSnapshot)
        )
        shareButton.accessibilityLabel = "Share snapshot"
        navigationItem.rightBarButtonItem = shareButton
    }

    @objc private func shareSnapshot() {
        let activity = UIActivityViewController(activityItems: [snapshot], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }
        present(activity, animated: true)
    }
}
