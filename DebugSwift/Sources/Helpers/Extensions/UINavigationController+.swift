//
//  UINavigationController+.swift
//  DebugSwift
//
//  Created by Matheus Gois on 18/12/23.
//

import Foundation
import UIKit

extension UINavigationController {
    func setBackgroundColor(color: UIColor = UIColor.black) {
        DebugSwiftTheme.apply(to: navigationBar, backgroundColor: color)
    }
}

extension UITabBar {
    func setBackgroundColor(color: UIColor = UIColor.black) {
        DebugSwiftTheme.apply(to: self, backgroundColor: color)
        backgroundColor = color
        barTintColor = color
    }
}
