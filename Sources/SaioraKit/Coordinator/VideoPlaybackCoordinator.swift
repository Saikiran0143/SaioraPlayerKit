//
//  VideoPlaybackCoordinator.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import SwiftUI
import UIKit

// MARK: - VIDEO PLAYBACK COORDINATOR

/// Central registry for all in-app video playback.
/// Owns every `VideoPlaybackSession` by `sessionId`. Only **one** session is
/// `activeSessionId` at a time — that is the only session allowed to call `play()`.
/// **Two ways to start playback:**
/// - `viewDidAppear` — standard SwiftUI screens (solo, challenge, …)
/// - `activateSession` — feed reels where many cells can `onAppear` at once
/// **Feed preload:** `preloadSession` loads/buffers without setting active.
@MainActor
public final class VideoPlaybackCoordinator: ObservableObject {

    public static let shared = VideoPlaybackCoordinator()

    private var sessions: [String: VideoPlaybackSession] = [:]
    private var visibleSessionIds = Set<String>()
    private var activeSessionId: String?
    private var lifecycleObservers: [Any] = []

    /// Last known playback position (in seconds) keyed by sessionId.
    /// Survives session teardown so a re-created session can resume where it left off.
    private var savedPositions: [String: Double] = [:]

    private init() {
        observeAppLifecycle()
    }

    // MARK: - SESSION REGISTRY
    /// Returns an existing session or creates and caches a new one for `id`.
    public func session(
        for id: String,
        source: VideoSource,
        policy: VideoPlaybackPolicy
    ) -> VideoPlaybackSession {
        if let existing = sessions[id] {
            return existing
        }

        let session = VideoPlaybackSession(
            id: id,
            source: source,
            policy: policy,
            coordinator: self
        )
        sessions[id] = session
        return session
    }

    /// Drops a session from the registry (after teardown). If it was active,
    /// promotes another visible session and tries to resume it.
    public func removeSession(id: String) {
        sessions.removeValue(forKey: id)
        visibleSessionIds.remove(id)

        if activeSessionId == id {
            activeSessionId = visibleSessionIds.first
            if let nextId = activeSessionId {
                sessions[nextId]?.resumeIfNeeded()
            }
        }
    }

    /// Tears down and forgets every session. Call on logout so a fresh login
    /// doesn't inherit stale, paused sessions (e.g. a challenge video that
    /// won't replay because its old session is still cached here).
    public func removeAllSessions() {
        sessions.values.forEach { $0.teardown() }
        sessions.removeAll()
        visibleSessionIds.removeAll()
        savedPositions.removeAll()
        activeSessionId = nil
    }

    /// Whether `id` is the single session currently allowed to play audio.
    public func isActiveSession(_ id: String) -> Bool {
        activeSessionId == id
    }

    /// Pauses the current active session without selecting a replacement — e.g. feed
    /// swiped from a video reel onto a game reel.
    public func deactivateCurrentSession() {
        guard let id = activeSessionId, let session = sessions[id] else { return }
        session.pause(savePosition: true)
        activeSessionId = nil
    }

    /// Feed / paging entry point. Makes `id` the sole active session.
    /// Order inside the `Task` (intentional):
    /// 1. `loadIfNeeded()` — resolve URL, attach `AVPlayerItem` (no-op if already loaded)
    /// 2. `resumeIfNeeded()` — restore position after swipe-back / pause
    /// 3. `playIfEligible()` — `player.play()` only if visible + active
    /// No-op if the session is not registered yet (ViewModel init creates it first).
    public func activateSession(id: String, replayFromBeginning: Bool = false) {
        guard let session = sessions[id] else { return }
        visibleSessionIds.insert(id)
        session.handleViewAppear()

        if let previousId = activeSessionId, previousId != id {
            sessions[previousId]?.pause(savePosition: true)
        }
        activeSessionId = id

        Task { @MainActor in
            await session.loadIfNeeded()
            if replayFromBeginning {
                session.replayFromBeginning()
            } else {
                session.resumeIfNeeded()
                session.playIfEligible()
            }
        }
    }

    /// Warm a session's buffer without making it active — feed reel preload window.
    public func preloadSession(
        sessionId: String,
        source: VideoSource,
        policy: VideoPlaybackPolicy
    ) {
        let session = self.session(for: sessionId, source: source, policy: policy)
        Task { @MainActor in
            await session.loadIfNeeded()
        }
    }

    // MARK: - SAVE POSITION
    /// Persist a session's playback position so it survives teardown / re-creation.
    public func savePosition(_ seconds: Double, for id: String) {
        guard seconds.isFinite, seconds > 0 else {
            savedPositions.removeValue(forKey: id)
            return
        }
        savedPositions[id] = seconds
    }

    // MARK: - SAVED POSITION
    /// Last persisted position for a session, if any.
    public func savedPosition(for id: String) -> Double? {
        savedPositions[id]
    }

    /// Forget a persisted position (e.g. after a video finishes a non-looping play).
    public func clearSavedPosition(for id: String) {
        savedPositions.removeValue(forKey: id)
    }

    // MARK: - VIEW DID APPEAR
    /// Standard SwiftUI path — called from `VideoPlayerViewModel.onAppear()`.
    ///
    /// Synchronous phase:
    /// - Mark visible, call `setActive` → `playIfEligible()` (harmless no-op if no item yet)
    ///
    /// Async `Task` phase:
    /// - `loadIfNeeded()` — first real load; sets `.loading`, then `setupPlayer`
    /// - `resumeIfNeeded()` — continue after pause or honor `autoplay` policy
    ///
    /// First-time playback actually starts inside `setupPlayer` → `playIfEligible()`,
    /// not from the early `setActive` call.
    public func viewDidAppear(sessionId: String) {
        guard let session = sessions[sessionId] else { return }

        session.handleViewAppear()
        visibleSessionIds.insert(sessionId)
        setActive(sessionId)

        Task { @MainActor in
            await session.loadIfNeeded()
            session.resumeIfNeeded()
        }
    }

    // MARK: - VIEW DID DISAPPEAR
    /// SwiftUI view left the screen. Pauses per policy; may tear down the session.
    /// If this was the active session, picks another visible id as active.
    public func viewDidDisappear(sessionId: String) {
        guard let session = sessions[sessionId] else { return }

        visibleSessionIds.remove(sessionId)
        session.handleViewDisappear()

        /// The view that was **allowed to play** just left — hand off to another
        /// still-visible session (carousels / pagers where several players mount at once).
        /// Feed reels usually skip this path: swipe calls `activateSession` on the
        /// new cell directly. This is a safety net when disappear fires first.
        if activeSessionId == sessionId {
            activeSessionId = visibleSessionIds.first
            if let nextId = activeSessionId {
                sessions[nextId]?.resumeIfNeeded()
            }
        }
    }

    // MARK: - SCENE PHASE
    /// Optional global scene-phase handler — same pause/resume rules as app lifecycle.
    public func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background, .inactive:
            sessions.values.forEach { $0.pauseForAppBackground() }
        case .active:
            if let activeSessionId, let session = sessions[activeSessionId] {
                session.resumeForAppForeground()
            }
        @unknown default:
            break
        }
    }

    // MARK: - SET ACTIVE
    /// Switches `activeSessionId`, pauses the previous session, calls `playIfEligible()`
    /// on the new one. Safe to call before load — `play()` on an empty AVPlayer is a no-op.
    private func setActive(_ sessionId: String) {
        guard activeSessionId != sessionId else {
            sessions[sessionId]?.playIfEligible()
            return
        }

        if let previousId = activeSessionId {
            sessions[previousId]?.pause(savePosition: true)
        }

        activeSessionId = sessionId
        sessions[sessionId]?.playIfEligible()
    }

    // MARK: - OBSERVE APP LIFECYCLE
    /// UIKit fallback when SwiftUI `scenePhase` is unavailable — same pause/resume rules.
    private func observeAppLifecycle() {
        let background = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.sessions.values.forEach { $0.pauseForAppBackground() }
            }
        }

        let foreground = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, let activeSessionId = self.activeSessionId else { return }
                self.sessions[activeSessionId]?.resumeForAppForeground()
            }
        }

        lifecycleObservers = [background, foreground]
    }
}
