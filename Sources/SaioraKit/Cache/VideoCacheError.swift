//
//  VideoCacheError.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - MEDIA CACHE ERROR

/// Errors surfaced during video download and on-disk cache operations.
public enum MediaCacheError: Error, Sendable {
    case invalidTempURL
    case downloadFailed(String)
    case fileCopyFailed(String)
    case invalidRemoteURL
}
