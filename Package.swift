// swift-tools-version: 5.9
//
//  Package.swift
//  SaioraKit
//
//  Created by Sai Kiran on 08/07/26.
//

import PackageDescription

let package = Package(
    name: "SaioraKit",
    platforms: [
        .iOS(.v16),
    ],
    products: [
        .library(
            name: "SaioraKit",
            targets: ["SaioraKit"]
        ),
    ],
    targets: [
        .target(
            name: "SaioraKit"
        ),
        .testTarget(
            name: "SaioraKitTests",
            dependencies: ["SaioraKit"]
        ),
    ]
)
