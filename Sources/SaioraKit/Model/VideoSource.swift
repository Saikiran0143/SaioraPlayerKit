//
//  VideoSource.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - VIDEO SOURCE

/// Describes where video media comes from: remote stream, cacheable CDN URL, or bundle asset.
public enum VideoSource: Equatable, Hashable, Sendable {
    case stream(url: String)
    case cacheable(
        url: String,
        subDir: VideoOpenForEnum,
        storage: StorageLocation = .documents
    )
    case bundle(name: String, ext: String = "mp4", bundleIdentifier: String? = nil)
}

public extension VideoSource {

    // MARK: - SESSION KEY COMPONENT

    /// Stable string used as part of a coordinator session id for deduplication.
    var sessionKeyComponent: String {
        switch self {
        case .stream(let url):
            return "stream-\(url)"
        case .cacheable(let url, let subDir, let storage):
            return "cache-\(subDir.rawValue)-\(storage)-\(url)"
        case .bundle(let name, let ext, let bundleIdentifier):
            let bundleKey = bundleIdentifier ?? "main"
            return "bundle-\(bundleKey)-\(name).\(ext)"
        }
    }
}
