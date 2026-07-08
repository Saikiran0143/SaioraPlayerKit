//
//  VideoPlaybackSession.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import AVFoundation
import SwiftUI

// MARK: - VIDEO PLAYBACK SESSION

/// One logical video slot: a single `AVPlayer`, load state, and playback policy.
/// Does **not** decide which session is active — the coordinator does.
/// `playIfEligible()` only runs when visible **and** `coordinator.isActiveSession(id)`.
@MainActor
public final class VideoPlaybackSession: ObservableObject, VideoPlayerObserverProtocol {

    public let id: String
    public let source: VideoSource
    public let policy: VideoPlaybackPolicy
    public var thumbnailURL: String?

    @Published public private(set) var currentState: VideoPlayerState = .idle
    /// Increments on every `updateState` call so observers fire even when the
    /// state value is unchanged (e.g. `.finished` at the end of each loop cycle).
    @Published public private(set) var stateEventId: UInt = 0
    @Published public private(set) var resolvedURL: URL?

    public let player = AVPlayer()
    public var observerBag: [Any] = []

    private weak var coordinator: VideoPlaybackCoordinator?
    private var playerItem: AVPlayerItem?
    private var isLoaded = false
    private var isViewVisible = false
    private var lastPosition = CMTime.zero
    private var wasPlayingBeforePause = false
    private var wasPlayingBeforeBackground = false
    private var speakerOverride: Bool?
    private var loadTask: Task<Void, Never>?

    public init(
        id: String,
        source: VideoSource,
        policy: VideoPlaybackPolicy,
        coordinator: VideoPlaybackCoordinator
    ) {
        self.id = id
        self.source = source
        self.policy = policy
        self.coordinator = coordinator
    }

    deinit {
        loadTask?.cancel()
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                cleanupPlayerResources()
            }
        }
    }

    // MARK: - HANDLE VIEW APPEAR
    /// View mounted — required for `playIfEligible()` to pass its guard.
    public func handleViewAppear() {
        isViewVisible = true
    }

    // MARK: - HANDLE VIEW DISAPPEAR
    /// View unmounted. Pauses and optionally tears down per `VideoPlaybackPolicy`.
    public func handleViewDisappear() {
        isViewVisible = false

        if policy.pauseOnViewDisappear {
            pause(savePosition: true)
        }

        if policy.teardownOnViewDisappear {
            teardown()
            coordinator?.removeSession(id: id)
        }
    }

    // MARK: - LOAD IF NEEDED
    /// Resolves `source` → URL, attaches `AVPlayerItem`, runs once per session lifetime.
    /// Sets `currentState` to `.loading` until `setupPlayer` finishes wiring KVO.
    public func loadIfNeeded() async {
        guard !isLoaded else { return }

        updateState(.loading)

        switch await VideoSourceResolver.resolve(source) {
        case .success(let resolved):
            resolvedURL = resolved.url
            /// Restore a previously persisted position (survives teardown / tab switches).
            let resumeAt = resumeStartTime()
            setupPlayer(resolved.url, isLocal: resolved.isLocal, startAt: resumeAt)
            isLoaded = true
        case .failure(let error):
            updateState(.error(error.localizedDescription))
        }
    }

    // MARK: - RESUME START TIME
    /// Resolve the time a freshly-loaded player should start at.
    /// Looping sessions always restart from the top; non-looping sessions resume
    /// from the last persisted position (if any).
    private func resumeStartTime() -> CMTime {
        guard !policy.loop,
              let seconds = coordinator?.savedPosition(for: id),
              seconds > 0 else {
            return .zero
        }
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        lastPosition = time
        return time
    }

    // MARK: - PLAY IF ELIGIBLE
    /// Calls `player.play()` only when: view visible, session is coordinator's active id,
    /// and not `.finished`. Does **not** load the URL — item must already exist.
    public func playIfEligible() {
        guard isViewVisible else { return }
        guard coordinator?.isActiveSession(id) ?? false else { return }
        guard currentState != .finished else { return }

        configureAudioSession()
        applySpeakerState()
        player.play()
    }

    // MARK: - REPLAY FROM BEGINNING
    /// Seeks to the start and plays again — used when the user returns to a carousel page
    /// whose video already reached `.finished` (non-looping header videos).
    public func replayFromBeginning() {
        // Coordinator may activate before SwiftUI `onAppear`; allow replay when active.
        guard isViewVisible || coordinator?.isActiveSession(id) == true else { return }
        guard coordinator?.isActiveSession(id) ?? false else { return }

        coordinator?.clearSavedPosition(for: id)
        lastPosition = .zero
        wasPlayingBeforePause = true
        wasPlayingBeforeBackground = false

        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.updateState(.buffering)
                self.configureAudioSession()
                self.applySpeakerState()
                self.player.play()
            }
        }
    }

    // MARK: - PAUSE
    /// Stops playback. Optionally saves `lastPosition` and `wasPlayingBeforePause`
    /// so `resumeIfNeeded()` can continue after swipe-away or background.
    public func pause(savePosition: Bool) {
        if savePosition {
            /// `currentTime()` returns an invalid CMTime when no item is loaded
            /// (e.g. during rapid appear/disappear in a paging feed). Only keep a
            /// real, seekable timestamp — otherwise we'd crash on the next seek.
            let now = player.currentTime()
            if now.isNumeric {
                lastPosition = now
                persistPosition()
            }
            wasPlayingBeforePause = player.rate > 0 || currentState == .playing
        }
        player.pause()

        if currentState == .playing {
            updateState(.paused)
        }
    }

    // MARK: - RESUME IF NEEDED
    /// Called after load or re-appear. Seeks to `lastPosition` (non-looping) then
    /// `playIfEligible()`. Skips if `autoplay` is false and user had paused.
    public func resumeIfNeeded() {
        guard isViewVisible else { return }
        guard policy.resumeOnViewAppear else { return }
        guard wasPlayingBeforePause || policy.autoplay else { return }
        guard currentState != .finished else { return }

        if lastPosition.isNumeric, lastPosition > .zero, !policy.loop {
            player.seek(to: lastPosition, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
                Task { @MainActor in /// actor hopping, because closure is not main actor-isolated
                    guard let self else { return }
                    self.playIfEligible()
                }
            }
        } else {
            playIfEligible()
        }
    }

    // MARK: - PAUSE FOR APP BACKGROUND
    /// App entered background — records playing state, pauses if policy allows.
    public func pauseForAppBackground() {
        guard policy.pauseOnAppBackground else { return }
        wasPlayingBeforeBackground = player.rate > 0 || currentState == .playing
        pause(savePosition: true)
    }

    // MARK: - RESUME FOR APP FOREGROUND
    /// App returned to foreground — resumes only if we were playing before background
    /// and this session is still the active one.
    public func resumeForAppForeground() {
        guard policy.resumeOnAppForeground else { return }
        guard isViewVisible, coordinator?.isActiveSession(id) == true else { return }
        guard wasPlayingBeforeBackground else { return }
        resumeIfNeeded()
    }

    // MARK: - UPDATE SPEAKER
    /// User toggled speaker in UI — overrides `policy.muted` until changed again.
    public func updateSpeaker(isOn: Bool) {
        speakerOverride = isOn
        applySpeakerState()
    }

    // MARK: - TEARDOWN
    /// Releases `AVPlayerItem`, clears observers, resets to `.idle`. Position is
    /// persisted first so a later re-created session can resume (non-looping).
    public func teardown() {
        VideoPlayerLogger.log("[VideoPlaybackSession] teardown \(id)")

        loadTask?.cancel()
        loadTask = nil

        // Capture the latest position before releasing the item so a re-created
        // session can resume from here. Skip if there's no seekable time yet.
        let now = player.currentTime()
        if currentState != .finished, now.isNumeric {
            lastPosition = now
            persistPosition()
        }

        cleanupPlayerResources()
        playerItem = nil
        isLoaded = false
        lastPosition = .zero
        wasPlayingBeforePause = false
        wasPlayingBeforeBackground = false
        resolvedURL = nil
        updateState(.idle)
    }

    // MARK: - SETUP PLAYER
    /// Creates `AVPlayerItem`, hooks KVO for playing/buffering, then tries first play.
    /// This is where first-time playback actually starts (after `loadIfNeeded`).
    private func setupPlayer(_ url: URL, isLocal: Bool, startAt: CMTime = .zero) {
        removeAllObservers()

        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset, automaticallyLoadedAssetKeys: ["playable"])
        player.replaceCurrentItem(with: item)
        playerItem = item

        item.preferredForwardBufferDuration = isLocal ? 0 : 2.0
        item.canUseNetworkResourcesForLiveStreamingWhilePaused = !isLocal
        player.automaticallyWaitsToMinimizeStalling = !isLocal

        observeTimeControlStatus()
        observeEnd()

        updateState(.loading)

        if startAt.isNumeric, startAt > .zero {
            player.seek(to: startAt, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
                Task { @MainActor in
                    self?.playIfEligible()
                }
            }
        } else {
            playIfEligible()
        }
    }

    // MARK: - OBSERVE TIME CONTROL STATUS
    /// Maps `AVPlayer.timeControlStatus` → `VideoPlayerState` (.playing / .paused / .buffering).
    private func observeTimeControlStatus() {
        appendObserver(
            player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
                Task { @MainActor in
                    guard let self else { return }

                    switch player.timeControlStatus {
                    case .playing:
                        self.updateState(.playing)
                    case .paused:
                        if self.currentState != .finished {
                            self.updateState(.paused)
                        }
                    case .waitingToPlayAtSpecifiedRate:
                        self.updateState(.buffering)
                    @unknown default:
                        break
                    }
                }
            }
        )
    }

    // MARK: - OBSERVE END
    /// Fires at end of item. Non-looping → `.finished`. Looping → seek to zero and replay.
    private func observeEnd() {
        guard let item = playerItem else { return }

        appendObserver(
            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: item,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }

                    self.wasPlayingBeforePause = false
                    self.lastPosition = .zero
                    self.coordinator?.clearSavedPosition(for: self.id)

                    // Always surface `.finished` on every cycle end so `onStateChange` fires.
                    self.updateState(.finished)

                    guard self.policy.loop else { return }

                    self.player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
                        Task { @MainActor in
                            self?.restartAfterLoop()
                        }
                    }
                }
            }
        )
    }

    // MARK: - RESTART AFTER LOOP
    /// Second play() after loop seek — does not go through `playIfEligible` guards.
    private func restartAfterLoop() {
        updateState(.buffering)
        configureAudioSession()
        applySpeakerState()
        player.play()
    }

    // MARK: - CONFIGURE AUDIO SESSION
    /// Sets AVAudioSession category before unmuted playback.
    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        let wantsSound = !(speakerOverride ?? policy.muted)
        let category: AVAudioSession.Category = wantsSound ? .playback : .ambient
        try? session.setCategory(category, mode: .moviePlayback)
        try? session.setActive(true)
    }

    // MARK: - APPLY SPEAKER STATE
    /// Applies mute/unmute on the `AVPlayer` from policy or speaker override.
    private func applySpeakerState() {
        let isOn = speakerOverride ?? !policy.muted
        player.isMuted = !isOn
    }

    // MARK: - PERSIST POSITION
    /// Writes `lastPosition` to coordinator so it survives session teardown.
    private func persistPosition() {
        coordinator?.savePosition(lastPosition.seconds, for: id)
    }

    // MARK: - UPDATE STATE
    /// Publishes state to SwiftUI. `stateEventId` bumps even when value repeats (loop end).
    private func updateState(_ state: VideoPlayerState) {
        currentState = state
        stateEventId &+= 1
    }

    // MARK: - CLEANUP PLAYER RESOURCES
    /// Invalidates observers and detaches the current item without resetting published state.
    private func cleanupPlayerResources() {
        removeAllObservers()
        player.pause()
        player.replaceCurrentItem(with: nil)
    }
}
