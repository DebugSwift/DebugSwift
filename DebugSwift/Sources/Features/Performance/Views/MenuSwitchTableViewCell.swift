//
//  MenuSwitchTableViewCell.swift
//  DebugSwift
//
//  Created by Matheus Gois on 15/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

@MainActor
protocol MenuSwitchTableViewCellDelegate: AnyObject {
    func menuSwitchTableViewCell(_ cell: MenuSwitchTableViewCell, didSetOn isOn: Bool)
}

final class MenuSwitchTableViewCell: UITableViewCell {
    weak var delegate: MenuSwitchTableViewCellDelegate?

    lazy var titleLabel: UILabel = {
        let label = UILabel()
        DebugSwiftTheme.apply(to: label, textStyle: .body)
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    lazy var valueSwitch: UISwitch = {
        let switchControl = UISwitch()
        switchControl.translatesAutoresizingMaskIntoConstraints = false
        switchControl.addTarget(self, action: #selector(switchValueChanged(_:)), for: .valueChanged)
        switchControl.overrideUserInterfaceStyle = .dark
        switchControl.thumbTintColor = DebugSwiftTheme.Colors.primaryText

        return switchControl
    }()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        setupViews()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        valueSwitch.accessibilityLabel = titleLabel.text
        valueSwitch.accessibilityValue = valueSwitch.isOn ? "On" : "Off"
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setupViews()
    }

    func setupViews() {
        contentView.addSubview(titleLabel)
        contentView.addSubview(valueSwitch)
        contentView.backgroundColor = DebugSwiftTheme.Colors.canvas
        backgroundColor = DebugSwiftTheme.Colors.canvas
        titleLabel.isAccessibilityElement = false
        valueSwitch.accessibilityLabel = titleLabel.text
        valueSwitch.accessibilityIdentifier = "DebugSwift.settingSwitch"
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: valueSwitch.leadingAnchor, constant: -12),
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 12),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -12),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            valueSwitch.trailingAnchor.constraint(
                equalTo: contentView.layoutMarginsGuide.trailingAnchor
            ),
            valueSwitch.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 56)
        ])
    }

    @objc func switchValueChanged(_ sender: UISwitch) {
        sender.accessibilityValue = sender.isOn ? "On" : "Off"
        delegate?.menuSwitchTableViewCell(self, didSetOn: sender.isOn)
    }
}

extension MenuSwitchTableViewCell {
    static let identifier = "MenuSwitchTableViewCell"
}
