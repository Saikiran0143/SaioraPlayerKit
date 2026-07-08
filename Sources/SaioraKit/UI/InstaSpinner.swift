//
//  InstaSpinner.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import SwiftUI

// MARK: - INSTA SPINNER

/// Lightweight circular loading indicator used during buffering and thumbnail fetch.
public struct InstaSpinner: View {
    @State private var isSpinning = false

    public var size: CGFloat
    public var lineWidth: CGFloat

    public init(size: CGFloat = 32, lineWidth: CGFloat = 2.5) {
        self.size = size
        self.lineWidth = lineWidth
    }

    public var body: some View {
        Circle()
            .trim(from: 0, to: 0.7)
            .stroke(
                AngularGradient(
                    gradient: Gradient(colors: [.white.opacity(0.1), .white]),
                    center: .center
                ),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
            .frame(width: size, height: size)
            .rotationEffect(.degrees(isSpinning ? 360 : 0))
            .animation(
                .linear(duration: 0.9).repeatForever(autoreverses: false),
                value: isSpinning
            )
            .onAppear { isSpinning = true }
    }
}
