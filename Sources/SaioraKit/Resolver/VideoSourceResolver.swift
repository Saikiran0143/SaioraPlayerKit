//
//  VideoSourceResolver.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - RESOLVED VIDEO

/// Result of resolving a `VideoSource` to a concrete playable URL.
public struct ResolvedVideo: Sendable {
    public let url: URL
    public let isLocal: Bool

    public init(url: URL, isLocal: Bool) {
        self.url = url
        self.isLocal = isLocal
    }
}

// MARK: - VIDEO SOURCE RESOLVER ERROR

public enum VideoSourceResolverError: Error, LocalizedError, Sendable {
    case invalidStreamURL
    case invalidCacheableURL
    case cacheResolveFailed(MediaCacheError)
    case bundleVideoNotFound(name: String, ext: String)

    /// Human-readable description for each resolver failure case.
    public var errorDescription: String? {
        switch self {
        case .invalidStreamURL:
            return "Invalid stream URL"
        case .invalidCacheableURL:
            return "Invalid cacheable URL"
        case .cacheResolveFailed:
            return "Failed to resolve cached video"
        case .bundleVideoNotFound(let name, let ext):
            return "Bundle video not found: \(name).\(ext)"
        }
    }
}

// MARK: - VIDEO SOURCE RESOLVER

public enum VideoSourceResolver {

    // MARK: - RESOLVE

    /// Resolves a `VideoSource` to a playable URL.
    /// Bundle lookups use `Bundle.main` unless `bundleIdentifier` is set on `.bundle` sources.
    public static func resolve(_ source: VideoSource) async -> Result<ResolvedVideo, VideoSourceResolverError> {
        switch source {
        case .stream(let urlString):
            guard let url = URL(string: urlString) else {
                return .failure(.invalidStreamURL)
            }
            return .success(ResolvedVideo(url: url, isLocal: false))

        case .cacheable(let urlString, let subDir, let storage):
            guard let remoteURL = URL(string: urlString) else {
                return .failure(.invalidCacheableURL)
            }

            switch await VideoCacheManager.fetchVideo(
                url: remoteURL,
                subDir: subDir,
                storageLocation: storage
            ) {
            case .success(let local):
                VideoPlayerLogger.log("[VideoSourceResolver] Resolved cacheable video: \(local)")
                return .success(ResolvedVideo(url: local, isLocal: local.isFileURL))
            case .failure(let error):
                VideoPlayerLogger.log("[VideoSourceResolver] Cache resolve failed: \(error)")
                return .failure(.cacheResolveFailed(error))
            }

        case .bundle(let name, let ext, let bundleIdentifier):
            let bundle: Bundle
            if let bundleIdentifier,
               let resolved = Bundle(identifier: bundleIdentifier) {
                bundle = resolved
            } else {
                bundle = .main
            }

            guard let url = bundle.url(forResource: name, withExtension: ext) else {
                return .failure(.bundleVideoNotFound(name: name, ext: ext))
            }
            return .success(ResolvedVideo(url: url, isLocal: true))
        }
    }
}
