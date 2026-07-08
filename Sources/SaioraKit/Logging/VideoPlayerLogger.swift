//
//  VideoPlayerLogger.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation
import os

// MARK: - VIDEO PLAYER LOGGER

/// Lightweight logging for the video player package. Disable via `isEnabled = false`.
public enum VideoPlayerLogger {
    private static let logger = Logger(subsystem: "com.saiorakit", category: "SaioraKit")

    public static var isEnabled = true

    // MARK: - LOG

    /// Writes a debug log line when logging is enabled.
    public static func log(_ message: String) {
        guard isEnabled else { return }
        logger.debug("\(message, privacy: .public)")
    }
}
