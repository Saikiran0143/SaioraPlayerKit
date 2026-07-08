//
//  SaioraPlayerView.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import SwiftUI

// MARK: - SAIORA PLAYER VIEW

/// SwiftUI wrapper around `AVPlayerViewController` + loading thumbnail overlay.
///
/// On appear, either runs full playback (`onAppear`) or preload-only (`preloadOnly`)
/// depending on `autoActivateOnAppear` — feed preloaded cells pass `false`.
public struct SaioraPlayerView: View {

    private let onStateChange: ((VideoPlayerState) -> Void)?
    private let autoActivateOnAppear: Bool
    @StateObject private var viewModel: VideoPlayerViewModel
    @Binding private var isSpeakerOn: Bool

    public var body: some View {
        ZStack {
            VideoPlayerController(viewModel: viewModel)
                .edgesIgnoringSafeArea(.all)
                .overlay(thumbnailOverlay())
        }
        .background(Color.white)
        .onAppear {
            if autoActivateOnAppear {
                viewModel.onAppear()
            } else { /// made for Feed purpose
                viewModel.preloadOnly()
            }
        }
        .onDisappear {
            viewModel.onDisappear()
        }
        .onChange(of: viewModel.stateEventId) { _ in
            handleStateChange(viewModel.currentState)
        }
        .onChange(of: isSpeakerOn) { newValue in
            viewModel.updateSpeaker(isOn: newValue)
        }
    }

    // MARK: - LOADING OVERLAY -> BUFFERING

    /// Dimmed backdrop with spinner shown while the player is loading or buffering.
    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.15)
                .ignoresSafeArea()
            InstaSpinner()
        }
    }

    // MARK: - THUMBNAIL OVERLAY

    /// Shown while `.loading` (thumbnail image) or `.buffering` (spinner). Hidden when `.playing`.
    @ViewBuilder
    private func thumbnailOverlay() -> some View {
        if viewModel.currentState != .playing {
            if viewModel.currentState == .loading {
                if let thumbnailURL = viewModel.thumbnailURL,
                   let url = URL(string: thumbnailURL) {
                    ThumbnailImageView(url: url)
                } else {
                    loadingOverlay
                }
            } else if viewModel.currentState == .buffering {
                loadingOverlay
            }
        }
    }

    // MARK: - HANDLE PLAYER STATE CHANGE

    /// Forwards every state transition to the optional `onStateChange` callback.
    private func handleStateChange(_ state: VideoPlayerState) {
        onStateChange?(state)
    }
}

public extension SaioraPlayerView {

    // MARK: - PREFERRED ENTRY

    /// Preferred entry — pass session id, source, and policy directly.
    init(
        sessionId: String,
        source: VideoSource,
        policy: VideoPlaybackPolicy,
        thumbnailURL: String? = nil,
        isSpeakerOn: Binding<Bool> = .constant(true),
        autoActivateOnAppear: Bool = true,
        onStateChange: ((VideoPlayerState) -> Void)? = nil
    ) {
        self.onStateChange = onStateChange
        self.autoActivateOnAppear = autoActivateOnAppear
        self._viewModel = StateObject(
            wrappedValue: VideoPlayerViewModel(
                sessionId: sessionId,
                source: source,
                policy: policy,
                thumbnailURL: thumbnailURL
            )
        )
        self._isSpeakerOn = isSpeakerOn
    }

    // MARK: - CONFIGURATION ENTRY

    /// Convenience entry using `VideoPlayerConfiguration`.
    init(
        configuration: VideoPlayerConfiguration,
        sessionId: String? = nil,
        isSpeakerOn: Binding<Bool> = .constant(true),
        autoActivateOnAppear: Bool = true,
        onStateChange: ((VideoPlayerState) -> Void)? = nil
    ) {
        let id = sessionId ?? configuration.actualVideoURL
        self.init(
            sessionId: id,
            source: configuration.videoSource,
            policy: configuration.playbackPolicy,
            thumbnailURL: configuration.thumbnailURL,
            isSpeakerOn: isSpeakerOn,
            autoActivateOnAppear: autoActivateOnAppear,
            onStateChange: onStateChange
        )
    }
}
