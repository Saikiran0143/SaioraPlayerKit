//
//  StorageLocation.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import Foundation

// MARK: - STORAGE LOCATION

/// On-disk storage bucket used when caching downloadable videos.
public enum StorageLocation: Sendable, Hashable {
    case cache
    case documents
}
