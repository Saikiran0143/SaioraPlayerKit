//
//  VideoDownloader.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import CryptoKit
import Foundation

// MARK: - VIDEO DOWNLOADER

/// Thread-safe actor that downloads videos and stores them on disk under `VideoCache/`.
public actor VideoDownloader {

    public static let shared = VideoDownloader()

    private let fileManager = FileManager.default
    private var inFlightDownloads: [String: Task<URL, Error>] = [:]

    private init() {}

    // MARK: - DIRECTORY
    /// Returns (and creates if needed) the cache directory for a given subdirectory name.
    private func directory(
        for subdirectory: String,
        storageLocation: StorageLocation
    ) -> URL {
        let baseURL: URL

        switch storageLocation {
        case .cache:
            baseURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        case .documents:
            baseURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        }

        let videoCacheURL = baseURL.appendingPathComponent("VideoCache/\(subdirectory)", isDirectory: true)

        if !fileManager.fileExists(atPath: videoCacheURL.path) {
            try? fileManager.createDirectory(at: videoCacheURL, withIntermediateDirectories: true)
        }

        return videoCacheURL
    }

    // MARK: - HASHED FILE NAME
    /// Stable SHA-256 filename derived from the remote URL string.
    public func hashedFileName(for url: URL) -> String {
        let ext = url.pathExtension.isEmpty ? "mp4" : url.pathExtension
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        let hashString = digest.map { String(format: "%02x", $0) }.joined()
        return "\(hashString).\(ext)"
    }

    // MARK: - LOCAL FILE URL
    /// Generates the full local file URL for a remote video in the given subdirectory.
    public func localFileURL(
        for url: URL,
        subdirectory: VideoOpenForEnum,
        storageLocation: StorageLocation = .cache
    ) -> URL {
        let fileName = hashedFileName(for: url)
        let dir = directory(for: subdirectory.rawValue, storageLocation: storageLocation)
        return dir.appendingPathComponent(fileName)
    }

    // MARK: - DOWNLOAD KEY
    /// Dedup key for in-flight downloads — one task per URL + subdirectory + storage.
    private func downloadKey(
        for url: URL,
        subdirectory: VideoOpenForEnum,
        storageLocation: StorageLocation
    ) -> String {
        "\(subdirectory.rawValue)-\(storageLocation)-\(url.absoluteString)"
    }

    // MARK: - IS VIDEO CACHED
    /// Checks whether the video file already exists on disk for the given remote URL.
    public func isVideoCached(
        for url: URL,
        subdirectory: VideoOpenForEnum,
        storageLocation: StorageLocation = .cache
    ) -> Bool {
        let path = localFileURL(
            for: url,
            subdirectory: subdirectory,
            storageLocation: storageLocation
        ).path
        return fileManager.fileExists(atPath: path)
    }

    // MARK: - DOWNLOAD AND CACHE VIDEO
    /// Downloads file to a temporary location, then moves it into the cache directory.
    /// Concurrent callers for the same URL share a single in-flight `Task`.
    public func downloadAndCacheVideo(
        from url: URL,
        subdirectory: VideoOpenForEnum,
        storageLocation: StorageLocation = .cache
    ) async throws -> URL {
        let key = downloadKey(for: url, subdirectory: subdirectory, storageLocation: storageLocation)

        if let existingTask = inFlightDownloads[key] {
            return try await existingTask.value
        }

        let destinationURL = localFileURL(
            for: url,
            subdirectory: subdirectory,
            storageLocation: storageLocation
        )

        if fileManager.fileExists(atPath: destinationURL.path) {
            return destinationURL
        }

        let task = Task<URL, Error> {
            do {
                let (tempURL, _) = try await URLSession.shared.download(from: url)

                if fileManager.fileExists(atPath: destinationURL.path) {
                    try fileManager.removeItem(at: destinationURL)
                }

                try fileManager.moveItem(at: tempURL, to: destinationURL)
                return destinationURL
            } catch let error as MediaCacheError {
                throw error
            } catch {
                throw MediaCacheError.downloadFailed(error.localizedDescription)
            }
        }

        inFlightDownloads[key] = task

        do {
            let result = try await task.value
            inFlightDownloads.removeValue(forKey: key)
            return result
        } catch {
            inFlightDownloads.removeValue(forKey: key)
            throw error
        }
    }

    // MARK: - CLEAR ALL CACHED VIDEOS
    /// Clears all cached videos from both cache & documents directory.
    public func clearAllCachedVideos() {
        let cacheDirectory = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VideoCache", isDirectory: true)
        let documentsDirectory = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VideoCache", isDirectory: true)

        for directory in [cacheDirectory, documentsDirectory] {
            if fileManager.fileExists(atPath: directory.path) {
                try? fileManager.removeItem(at: directory)
            }
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    // MARK: - DELETE VIDEOS
    /// Clears the videos from a specific subdirectory.
    public func deleteVideos(
        in subdirectory: String,
        storageLocation: StorageLocation = .cache
    ) {
        let directory = directory(for: subdirectory, storageLocation: storageLocation)

        guard let files = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        ) else { return }

        for file in files {
            try? fileManager.removeItem(at: file)
        }
    }

    // MARK: - AVAILABLE DISK SPACE
    /// Returns available disk space in bytes for the caches volume.
    public func availableDiskSpaceInBytes() -> Int64 {
        let cacheDir = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        do {
            let values = try cacheDir.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            return values.volumeAvailableCapacityForImportantUsage ?? 0
        } catch {
            return 0
        }
    }

    // MARK: - CAN STORE VIDEO
    /// Checks if free space is sufficient for caching a video of the given estimated size.
    public func canStoreVideo(ofSize estimatedSize: Int64, minimumBuffer: Int64 = 50 * 1024 * 1024) -> Bool {
        let freeSpace = availableDiskSpaceInBytes()
        return freeSpace > (estimatedSize + minimumBuffer)
    }
}
