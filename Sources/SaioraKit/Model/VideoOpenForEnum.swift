//
//  VideoOpenForEnum.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - VIDEO OPEN FOR ENUM

/// Subdirectory label for cached video storage. Extend in your app as needed.
public enum VideoOpenForEnum: String, Sendable, Hashable, CaseIterable {
    case solo
    case findOpponentSheet
    case custom
}
