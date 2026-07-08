//
//  VideoPlayerState.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - VIDEO PLAYER STATE

/// Published playback state for a single video session.
public enum VideoPlayerState: Equatable, Sendable {
    case idle
    case loading
    case buffering
    case playing
    case paused
    case finished
    case error(String)

    // MARK: - IS ACTIVE

    /// `true` when the player is actively playing or waiting to play (buffering).
    public var isActive: Bool {
        switch self {
        case .playing, .buffering:
            return true
        default:
            return false
        }
    }
}
