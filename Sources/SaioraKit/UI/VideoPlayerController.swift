//
//  VideoPlayerController.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import AVKit
import SwiftUI

// MARK: - VIDEO PLAYER CONTROLLER

/// `UIViewControllerRepresentable` bridge that embeds `AVPlayerViewController` in SwiftUI.
public struct VideoPlayerController: UIViewControllerRepresentable {

    @ObservedObject var viewModel: VideoPlayerViewModel

    public init(viewModel: VideoPlayerViewModel) {
        self.viewModel = viewModel
    }

    // MARK: - MAKE UI VIEW CONTROLLER

    /// Creates the `AVPlayerViewController` and wires the session player + policy flags.
    public func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = viewModel.player
        controller.showsPlaybackControls = viewModel.showPlaybackControls
        controller.allowsPictureInPicturePlayback = viewModel.isPictureInPictureSupported
        controller.videoGravity = .resizeAspectFill
        return controller
    }

    // MARK: - UPDATE UI VIEW CONTROLLER

    /// Keeps the controller in sync when the session player or policy changes (e.g. after re-acquire).
    public func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        uiViewController.player = viewModel.player
        uiViewController.showsPlaybackControls = viewModel.showPlaybackControls
        uiViewController.allowsPictureInPicturePlayback = viewModel.isPictureInPictureSupported
    }
}
