//
//  ThumbnailImageView.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import SwiftUI

// MARK: - THUMBNAIL IMAGE VIEW

/// Async thumbnail placeholder shown while the video is in `.loading` state.
struct ThumbnailImageView: View {
    let url: URL

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            case .failure, .empty:
                loadingOverlay
            @unknown default:
                loadingOverlay
            }
        }
    }

    // MARK: - LOADING OVERLAY

    /// Fallback spinner while the thumbnail image is downloading.
    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.15)
                .ignoresSafeArea()
            InstaSpinner()
        }
    }
}
