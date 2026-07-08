//
//  VideoPlayerObserverProtocol.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - VIDEO PLAYER OBSERVER PROTOCOL

@MainActor
public protocol VideoPlayerObserverProtocol: AnyObject {
    var observerBag: [Any] { get set }
}

public extension VideoPlayerObserverProtocol {

    // MARK: - APPEND OBSERVER

    /// Stores a KVO token or `NotificationCenter` observer for later invalidation.
    func appendObserver(_ observer: Any) {
        observerBag.append(observer)
    }

    // MARK: - REMOVE ALL OBSERVERS

    /// Invalidates every KVO observation and removes every notification observer in the bag.
    func removeAllObservers() {
        observerBag
            .compactMap { $0 }
            .forEach { observer in
                if let kvo = observer as? NSKeyValueObservation {
                    kvo.invalidate()
                } else if let observer = observer as? NSObjectProtocol {
                    NotificationCenter.default.removeObserver(observer)
                }
            }
        observerBag.removeAll()
        VideoPlayerLogger.log("[VideoPlayerObserverProtocol] removedAllObservers")
    }
}
