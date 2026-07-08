//
//  VideoPlaybackPolicy.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - VIDEO PLAYBACK POLICY

/// Describes how a single video session should behave for autoplay, looping, lifecycle, and UI.
public struct VideoPlaybackPolicy: Equatable, Sendable {
    public var autoplay: Bool
    public var loop: Bool
    public var muted: Bool
    public var showPlaybackControls: Bool
    public var isPictureInPictureSupported: Bool
    public var pauseOnViewDisappear: Bool
    public var resumeOnViewAppear: Bool
    public var pauseOnAppBackground: Bool
    public var resumeOnAppForeground: Bool
    public var teardownOnViewDisappear: Bool

    public init(
        autoplay: Bool = true,
        loop: Bool = true,
        muted: Bool = false,
        showPlaybackControls: Bool = false,
        isPictureInPictureSupported: Bool = false,
        pauseOnViewDisappear: Bool = true,
        resumeOnViewAppear: Bool = true,
        pauseOnAppBackground: Bool = true,
        resumeOnAppForeground: Bool = true,
        teardownOnViewDisappear: Bool = false
    ) {
        self.autoplay = autoplay
        self.loop = loop
        self.muted = muted
        self.showPlaybackControls = showPlaybackControls
        self.isPictureInPictureSupported = isPictureInPictureSupported
        self.pauseOnViewDisappear = pauseOnViewDisappear
        self.resumeOnViewAppear = resumeOnViewAppear
        self.pauseOnAppBackground = pauseOnAppBackground
        self.resumeOnAppForeground = resumeOnAppForeground
        self.teardownOnViewDisappear = teardownOnViewDisappear
    }
}

public extension VideoPlaybackPolicy {

    // MARK: - SOLO INTRO
    /// Solo intro — play once, sound on, tear down when view leaves.
    static var soloIntro: VideoPlaybackPolicy {
        VideoPlaybackPolicy(
            loop: false,
            muted: false,
            teardownOnViewDisappear: true
        )
    }

    // MARK: - SOLO BACKGROUND
    /// Solo background — loop muted while the tag screen is visible.
    static var soloBackground: VideoPlaybackPolicy {
        VideoPlaybackPolicy(
            loop: true,
            muted: true,
            teardownOnViewDisappear: false
        )
    }

    // MARK: - FIND OPPONENT
    /// Find-opponent sheet — loop with sound, release when sheet closes.
    static var findOpponent: VideoPlaybackPolicy {
        VideoPlaybackPolicy(
            loop: true,
            muted: false,
            teardownOnViewDisappear: true
        )
    }

    // MARK: - FEED REEL
    /// Feed reel — loop while visible; pause on swipe away, resume when scrolled back (no teardown).
    static var feedReel: VideoPlaybackPolicy {
        VideoPlaybackPolicy(
            loop: true,
            muted: false,
            teardownOnViewDisappear: false
        )
    }
}
