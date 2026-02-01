# AGENTS.md - AI Coding Agent Instructions

Instructions for AI coding agents (Claude, Copilot, Cursor, etc.) working in EasySwiftUI.

## Project Overview

| Property | Value |
|----------|-------|
| Type | SwiftUI iOS/macOS/visionOS App |
| Swift Version | 5.0 with Swift 6 concurrency |
| Deployment | iOS 26.2+, macOS 26.2+, visionOS 26.2+ |
| Bundle ID | com.zanderwang.EasySwiftUI |

## MCP Target Device

When using XcodeBuildMCP tools, use the following device as the default target:
- **Device Name**: Zander iPhone 17
- **Platform**: iOS (physical device)

## Build Commands

```bash
# Build for iOS Simulator (recommended)
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 16' build

# Build for macOS
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -configuration Debug -destination 'platform=macOS' build

# Clean build
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI clean
```

## Test Commands

```bash
# Run all tests
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -destination 'platform=iOS Simulator,name=iPhone 16' test

# Run single test class
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:EasySwiftUITests/TestClassName test

# Run single test method
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:EasySwiftUITests/TestClassName/testMethodName test
```

## Project Structure

```
EasySwiftUI/
├── EasySwiftUIApp.swift       # App entry (@main)
├── ContentView.swift          # Root view
├── Features/                  # Feature modules (MVVM)
│   ├── PhotoLibrary/          # Photo grid, thumbnails, search
│   ├── PhotoDetail/           # Full-size viewer with zoom
│   ├── SmartAlbum/            # Smart album categorization
│   └── LocalAlbum/            # User albums
├── Components/                # Reusable UI components
├── Services/                  # Business logic
└── Extensions/                # Swift extensions
```

## Code Style

### File Header
```swift
//
//  FileName.swift
//  EasySwiftUI
//
//  Created by Author on YYYY/MM/DD.
//
```

### Imports & Naming
- One import per line, alphabetically sorted; system frameworks first
- Types: `PascalCase` | Properties/Functions: `camelCase` | Enum cases: `camelCase`

### SwiftUI View Structure
```swift
struct ExampleView: View {
    @Environment(\.dismiss) private var dismiss  // 1. Environment
    @State private var isLoading = false         // 2. State/Binding
    let title: String                            // 3. Properties
    
    var body: some View { ... }                  // 4. body
    
    // MARK: - Subviews
    @ViewBuilder
    private var contentView: some View { ... }
    
    // MARK: - Private Methods
    private func loadData() async { ... }
}

#Preview { ExampleView(title: "Test") }
```

### Observable Classes (ViewModels/Services)
```swift
@Observable
final class PhotoViewModel {
    private(set) var photos: [Photo] = []
    private(set) var isLoading = false
    
    func load() async {
        isLoading = true
        defer { isLoading = false }
        photos = await service.fetchAll()
    }
}
```

### Formatting
- **Indentation**: 4 spaces (no tabs)
- **Line length**: ~120 chars max
- **Braces**: Opening brace on same line
- **Modifiers**: Each on new line, chained vertically

### Error Handling
- Use `do-catch` for recoverable errors
- Log with `print("Failed to X: \(error)")`
- Guard early with descriptive returns

### Concurrency (Swift 6)
Project uses `SWIFT_APPROACHABLE_CONCURRENCY = YES` and `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`.

```swift
// Async with continuation pattern
func loadImage(for asset: PHAsset) async -> UIImage? {
    await withCheckedContinuation { continuation in
        imageManager.requestImage(...) { image, _ in
            continuation.resume(returning: image)
        }
    }
}

// MainActor UI updates
await MainActor.run { self.photos = newPhotos }
```

### iOS 26 Liquid Glass
```swift
Button("Action") { }
    .glassEffect(.regular.interactive(), in: .capsule)
```

## Do's and Don'ts

**Do:** Use `@Observable`, `async/await`, `#Preview` with `@Previewable`, SF Symbols, semantic colors

**Don't:** Force unwrap (`!`), use `ObservableObject`/`@Published`, hardcode colors, commit `xcuserdata/`

## Documentation Index

Detailed documentation is available in the `Docs/` folder:

| Document | Description |
|----------|-------------|
| [SmartAlbumRecognition.md](Docs/SmartAlbumRecognition.md) | Smart album implementation guide: Vision recognition, SwiftData storage, ViewModels, and UI patterns |
| [CLASSIFICATION_LOGIC.md](Docs/CLASSIFICATION_LOGIC.md) | Vision classification logic: two-stage recognition, 8 categories, keyword lists, confidence thresholds |
| [SmartUI.md](Docs/SmartUI.md) | Smart album UI design: grid layout, card components, Liquid Glass effects, phase implementation |
| [PhotoDetailView.md](Docs/PhotoDetailView.md) | Photo detail viewer: zoomable image, gestures, toolbar, navigation |
| [SelectionModeUI.md](Docs/SelectionModeUI.md) | Multi-selection mode: UI patterns, toolbar actions, state management |

## References
[SwiftUI](https://developer.apple.com/documentation/swiftui) | [HIG](https://developer.apple.com/design/human-interface-guidelines/) | [SF Symbols](https://developer.apple.com/sf-symbols/)
