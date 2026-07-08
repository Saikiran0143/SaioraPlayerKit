//
//  SaioraKitTests.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import XCTest
@testable import SaioraKit

final class VideoSourceTests: XCTestCase {

    func testStreamSessionKey() {
        let source = VideoSource.stream(url: "https://example.com/video.mp4")
        XCTAssertEqual(source.sessionKeyComponent, "stream-https://example.com/video.mp4")
    }

    func testCacheableSessionKey() {
        let source = VideoSource.cacheable(
            url: "https://example.com/video.mp4",
            subDir: .solo,
            storage: .documents
        )
        XCTAssertTrue(source.sessionKeyComponent.contains("cache-solo"))
    }

    func testBundleSessionKey() {
        let source = VideoSource.bundle(name: "intro", ext: "mp4")
        XCTAssertEqual(source.sessionKeyComponent, "bundle-main-intro.mp4")
    }
}

final class VideoPlaybackPolicyTests: XCTestCase {

    func testSoloIntroPolicy() {
        let policy = VideoPlaybackPolicy.soloIntro
        XCTAssertFalse(policy.loop)
        XCTAssertFalse(policy.muted)
        XCTAssertTrue(policy.teardownOnViewDisappear)
    }

    func testFeedReelPolicy() {
        let policy = VideoPlaybackPolicy.feedReel
        XCTAssertTrue(policy.loop)
        XCTAssertFalse(policy.muted)
        XCTAssertFalse(policy.teardownOnViewDisappear)
    }
}

final class VideoPlayerConfigurationTests: XCTestCase {

    func testConfigurationMapsToStreamSource() {
        let config = VideoPlayerConfiguration(
            actualVideoURL: "https://example.com/feed.mp4",
            isCacheVideo: false
        )
        XCTAssertEqual(config.videoSource, .stream(url: "https://example.com/feed.mp4"))
    }

    func testConfigurationMapsToCacheableSource() {
        let config = VideoPlayerConfiguration(
            actualVideoURL: "https://example.com/solo.mp4",
            videoOpenFor: .solo,
            isCacheVideo: true
        )
        XCTAssertEqual(
            config.videoSource,
            .cacheable(url: "https://example.com/solo.mp4", subDir: .solo, storage: .documents)
        )
    }
}

final class VideoPlayerStateTests: XCTestCase {

    func testActiveStates() {
        XCTAssertTrue(VideoPlayerState.playing.isActive)
        XCTAssertTrue(VideoPlayerState.buffering.isActive)
        XCTAssertFalse(VideoPlayerState.paused.isActive)
        XCTAssertFalse(VideoPlayerState.idle.isActive)
    }
}

final class VideoDownloaderTests: XCTestCase {

    func testHashedFileNameIsStable() async {
        let url = URL(string: "https://example.com/video.mp4")!
        let downloader = VideoDownloader.shared
        let first = await downloader.hashedFileName(for: url)
        let second = await downloader.hashedFileName(for: url)
        XCTAssertEqual(first, second)
        XCTAssertTrue(first.hasSuffix(".mp4"))
    }

    func testLocalFileURLUsesSubdirectory() async {
        let url = URL(string: "https://example.com/video.mp4")!
        let localURL = await VideoDownloader.shared.localFileURL(
            for: url,
            subdirectory: .solo,
            storageLocation: .cache
        )
        XCTAssertTrue(localURL.path.contains("VideoCache/solo"))
    }
}
