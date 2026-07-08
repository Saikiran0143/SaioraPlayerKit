//
//  VideoCacheManager.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - VIDEO CACHE MANAGER

/// Coordinates cache lookups and downloads on the thread-safe `VideoDownloader` actor.
public enum VideoCacheManager {

    // MARK: - FETCH VIDEO

    /// Checks for cache and then downloads the video. Falls back to streaming URL on failure.
    public static func fetchVideo(
        url: URL,
        subDir: VideoOpenForEnum,
        storageLocation: StorageLocation = .cache
    ) async -> Result<URL, MediaCacheError> {
        let downloader = VideoDownloader.shared

        if await downloader.isVideoCached(
            for: url,
            subdirectory: subDir,
            storageLocation: storageLocation
        ) {
            VideoPlayerLogger.log("[VideoCacheManager] loading video from cache")
            let localURL = await downloader.localFileURL(
                for: url,
                subdirectory: subDir,
                storageLocation: storageLocation
            )
            return .success(localURL)
        }

        VideoPlayerLogger.log("[VideoCacheManager] downloading video from CDN")
        do {
            let localURL = try await downloader.downloadAndCacheVideo(
                from: url,
                subdirectory: subDir,
                storageLocation: storageLocation
            )
            return .success(localURL)
        } catch let error as MediaCacheError {
            VideoPlayerLogger.log("[VideoCacheManager] download failed, falling back to stream: \(error)")
            return .success(url) /// fallback to streaming
        } catch {
            VideoPlayerLogger.log("[VideoCacheManager] download failed, falling back to stream: \(error)")
            return .success(url) /// fallback to streaming
        }
    }

    // MARK: - CLEAR ALL VIDEO CACHE

    /// Clears all cached videos from disk.
    public static func clearAllVideoCache() async {
        await VideoDownloader.shared.clearAllCachedVideos()
    }

    // MARK: - CLEAR VIDEOS FOR SUB DIRECTORY

    /// Clears cached videos for a selected subdirectory.
    public static func clearVideosForSubDirectory(_ subDirectory: VideoOpenForEnum) async {
        await VideoDownloader.shared.deleteVideos(in: subDirectory.rawValue)
    }
}
