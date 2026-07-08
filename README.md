# SaioraKit

A thread-safe, coordinator-driven SwiftUI video player for iOS built on `AVPlayer`. Manages a single active playback session across feeds, carousels, and full-screen players.

## Requirements

- iOS 16+
- Swift 5.9+

## Installation

Add the package in Xcode:

**File → Add Package Dependencies →** local path or Git URL

```swift
dependencies: [
    .package(url: "https://gitlab.com/SaikiranFrnd/interact-videoplayer-spm.git", from: "1.0.0")
]
```

```swift
import SaioraKit
```

## Quick start

```swift
import SwiftUI
import SaioraKit

struct FeedCell: View {
  @State private var isSpeakerOn = true

  var body: some View {
    SaioraPlayerView(
      sessionId: "feed-\(videoURL)",
      source: .stream(url: videoURL),
      policy: .feedReel,
      thumbnailURL: thumbnailURL,
      isSpeakerOn: $isSpeakerOn,
      autoActivateOnAppear: false
    ) { state in
      print("Player state:", state)
    }
  }
}
```

Activate a feed cell when it becomes visible:

```swift
VideoPlaybackCoordinator.shared.activateSession(id: "feed-\(videoURL)")
```

## Architecture

| Component | Role |
|-----------|------|
| `VideoPlaybackCoordinator` | Registry of sessions; only one active player at a time |
| `VideoPlaybackSession` | One `AVPlayer`, load state, KVO observers |
| `VideoPlayerViewModel` | SwiftUI bridge; re-acquires sessions after teardown |
| `VideoDownloader` | Actor-isolated disk cache with deduplicated downloads |
| `VideoSourceResolver` | Resolves stream / cache / bundle sources to URLs |

## Video sources

```swift
// Remote stream
.stream(url: "https://cdn.example.com/video.mp4")

// Download & cache (actor-safe, deduplicated)
.cacheable(url: "https://cdn.example.com/solo.mp4", subDir: .solo, storage: .documents)

// Bundle resource
.bundle(name: "intro", ext: "mp4")
```

## Playback policies

Presets: `.soloIntro`, `.soloBackground`, `.findOpponent`, `.feedReel`

```swift
VideoPlaybackPolicy(
  loop: true,
  muted: false,
  pauseOnViewDisappear: true,
  teardownOnViewDisappear: false
)
```

## Feed pattern

1. Mount cells with `autoActivateOnAppear: false` (preload only).
2. On page change, call `VideoPlaybackCoordinator.shared.activateSession(id:)`.
3. On logout, call `VideoPlaybackCoordinator.shared.removeAllSessions()`.

## Thread safety

- `VideoPlaybackCoordinator`, `VideoPlaybackSession`, and `VideoPlayerViewModel` are `@MainActor`.
- `VideoDownloader` is an `actor` — all cache I/O is serialized.
- KVO and notification callbacks hop to the main actor via `Task { @MainActor in ... }`.
- Seek callbacks validate `CMTime.isNumeric` before persisting positions (avoids invalid seek crashes).
- In-flight downloads are deduplicated per URL/subdirectory.

## Cache management

```swift
await VideoCacheManager.clearAllVideoCache()
await VideoCacheManager.clearVideosForSubDirectory(.solo)
```

## App-specific sessions

Define your own session enum in the host app (replacing the original `AppVideoSession`):

```swift
enum AppVideoSession {
  case feed(url: String)

  var sessionId: String { "feed-\(url)" }
  var source: VideoSource { .stream(url: url) }
  var policy: VideoPlaybackPolicy { .feedReel }

  func player(thumbnailURL: String? = nil) -> SaioraPlayerView {
    SaioraPlayerView(
      sessionId: sessionId,
      source: source,
      policy: policy,
      thumbnailURL: thumbnailURL
    )
  }
}
```

## License

MIT
