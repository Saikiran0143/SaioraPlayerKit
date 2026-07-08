//
//  VideoPlayerViewModel.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import AVKit
import Combine
import SwiftUI

@MainActor
public final class VideoPlayerViewModel: ObservableObject {

    @Published public private(set) var currentState: VideoPlayerState = .idle
    @Published public private(set) var stateEventId: UInt = 0
    @Published public private(set) var thumbnailURL: String?

    public let sessionId: String
    private let source: VideoSource
    private let policy: VideoPlaybackPolicy
    private var session: VideoPlaybackSession
    private var cancellables = Set<AnyCancellable>()

    public var player: AVPlayer { session.player }
    public var showPlaybackControls: Bool { session.policy.showPlaybackControls }
    public var isPictureInPictureSupported: Bool { session.policy.isPictureInPictureSupported }

    // MARK: - INIT
    public init(
        sessionId: String,
        source: VideoSource,
        policy: VideoPlaybackPolicy,
        thumbnailURL: String? = nil
    ) {
        self.sessionId = sessionId
        self.source = source
        self.policy = policy
        self.thumbnailURL = thumbnailURL
        self.session = VideoPlaybackCoordinator.shared.session(
            for: sessionId,
            source: source,
            policy: policy
        )
        self.session.thumbnailURL = thumbnailURL
        bindSession()
    }

    /// Builds a view model from a legacy-style `VideoPlayerConfiguration`.
    public convenience init(configuration: VideoPlayerConfiguration, sessionId: String? = nil) {
        let id = sessionId ?? configuration.actualVideoURL
        self.init(
            sessionId: id,
            source: configuration.videoSource,
            policy: configuration.playbackPolicy,
            thumbnailURL: configuration.thumbnailURL
        )
    }

    // MARK: - ON APPEAR

    /// Standard appear — full lifecycle: become active, load, resume, play.
    /// Used when `SaioraPlayerView.autoActivateOnAppear == true`.
    public func onAppear() {
        /// A session may have been torn down (e.g. teardownOnViewDisappear) and removed
        /// from the coordinator while this view was off-screen — for instance on a tab
        /// switch. Re-acquire it so we never stay pinned to a dead AVPlayer (blank screen).
        reacquireSessionIfNeeded()
        VideoPlaybackCoordinator.shared.viewDidAppear(sessionId: sessionId)
    }

    // MARK: - PRELOAD ONLY

    /// Feed preload appear — load/buffer only; does not claim active playback.
    /// Used when `SaioraPlayerView.autoActivateOnAppear == false`.
    public func preloadOnly() {
        reacquireSessionIfNeeded()
        VideoPlaybackCoordinator.shared.preloadSession(
            sessionId: sessionId,
            source: source,
            policy: policy
        )
    }

    // MARK: - ON DISAPPEAR

    /// Disappear — pause/teardown per policy via coordinator.
    public func onDisappear() {
        VideoPlaybackCoordinator.shared.viewDidDisappear(sessionId: sessionId)
    }

    // MARK: - UPDATE SPEAKER

    /// Forwards speaker toggle from the view binding to the session.
    public func updateSpeaker(isOn: Bool) {
        session.updateSpeaker(isOn: isOn)
    }

    // MARK: - REACQUIRE SESSION IF NEEDED

    /// Ensures `session` points at the coordinator's current live instance, re-creating
    /// it if it was removed. Rebinds state and swaps the AVPlayer shown by the view.
    private func reacquireSessionIfNeeded() {
        let current = VideoPlaybackCoordinator.shared.session(
            for: sessionId,
            source: source,
            policy: policy
        )
        guard current !== session else { return }

        cancellables.removeAll()
        session = current
        session.thumbnailURL = thumbnailURL
        bindSession()
        /// Force the AVPlayerViewController to pick up the new player instance.
        objectWillChange.send()
    }

    // MARK: - BIND SESSION

    /// Subscribes ViewModel `@Published` fields to the underlying session.
    private func bindSession() {
        currentState = session.currentState
        stateEventId = session.stateEventId

        session.$currentState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self else { return }
                self.currentState = state
            }
            .store(in: &cancellables)

        session.$stateEventId
            .receive(on: DispatchQueue.main)
            .sink { [weak self] eventId in
                guard let self else { return }
                self.stateEventId = eventId
            }
            .store(in: &cancellables)
    }
}
