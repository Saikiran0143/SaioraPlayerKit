//
//  VideoPlayerConfiguration.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - VIDEO PLAYER CONFIGURATION

/// Legacy-style configuration object that maps to `VideoSource` and `VideoPlaybackPolicy`.
public struct VideoPlayerConfiguration: Sendable {
    public var actualVideoURL: String
    public var thumbnailURL: String?
    public var videoOpenFor: VideoOpenForEnum
    public var videoDownloadStorageLocation: StorageLocation
    public var isCacheVideo: Bool
    public var isVideoInLoop: Bool
    public var showPlaybackControls: Bool
    public var playSound: Bool
    public var isPictureInPictureSupported: Bool

    public init(
        actualVideoURL: String,
        thumbnailURL: String? = nil,
        videoOpenFor: VideoOpenForEnum = .custom,
        videoDownloadStorageLocation: StorageLocation = .documents,
        isCacheVideo: Bool = false,
        isVideoInLoop: Bool = true,
        showPlaybackControls: Bool = false,
        playSound: Bool = true,
        isPictureInPictureSupported: Bool = false
    ) {
        self.actualVideoURL = actualVideoURL
        self.thumbnailURL = thumbnailURL
        self.videoOpenFor = videoOpenFor
        self.videoDownloadStorageLocation = videoDownloadStorageLocation
        self.isCacheVideo = isCacheVideo
        self.isVideoInLoop = isVideoInLoop
        self.showPlaybackControls = showPlaybackControls
        self.playSound = playSound
        self.isPictureInPictureSupported = isPictureInPictureSupported
    }
}

public extension VideoPlayerConfiguration {

    // MARK: - VIDEO SOURCE

    /// Maps configuration flags to a `VideoSource` (stream or cacheable).
    var videoSource: VideoSource {
        if isCacheVideo {
            return .cacheable(
                url: actualVideoURL,
                subDir: videoOpenFor,
                storage: videoDownloadStorageLocation
            )
        }
        return .stream(url: actualVideoURL)
    }

    // MARK: - PLAYBACK POLICY

    /// Maps configuration flags to a default `VideoPlaybackPolicy`.
    var playbackPolicy: VideoPlaybackPolicy {
        VideoPlaybackPolicy(
            autoplay: true,
            loop: isVideoInLoop,
            muted: !playSound,
            showPlaybackControls: showPlaybackControls,
            isPictureInPictureSupported: isPictureInPictureSupported,
            pauseOnViewDisappear: true,
            resumeOnViewAppear: true,
            pauseOnAppBackground: true,
            resumeOnAppForeground: true,
            teardownOnViewDisappear: false
        )
    }
}
