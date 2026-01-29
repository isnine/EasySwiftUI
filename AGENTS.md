# AGENTS.md - AI Coding Agent Instructions

This file provides context for AI coding agents (Claude, Copilot, Cursor, etc.) working in the EasySwiftUI repository.

## Project Overview

**EasySwiftUI** is a SwiftUI application targeting iOS 26+, macOS 26+, and visionOS 26+. The project uses modern Swift concurrency features and the new Liquid Glass design language.

| Property | Value |
|----------|-------|
| Project Type | Xcode Project (.xcodeproj) |
| Swift Version | 5.0+ with Swift 6 concurrency features |
| Minimum Deployment | iOS 26.2, macOS 26.2, visionOS 26.2 |
| Bundle ID | com.zanderwang.EasySwiftUI |

---

## Build Commands

```bash
# Build for iOS Simulator (recommended for development)
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  build

# Build for macOS
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -configuration Debug -destination 'platform=macOS' build

# Build for Release
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI -configuration Release build

# Clean build folder
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI clean
```

---

## Test Commands

```bash
# Run all tests (when test target exists)
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  test

# Run a single test class
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:EasySwiftUITests/TestClassName \
  test

# Run a single test method
xcodebuild -project EasySwiftUI.xcodeproj -scheme EasySwiftUI \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:EasySwiftUITests/TestClassName/testMethodName \
  test
```

## Code Style Guidelines

### File Header

```swift
//
//  FileName.swift
//  EasySwiftUI
//
//  Created by Author on YYYY/MM/DD.
//
```

### Import Statements

- One import per line
- Sorted alphabetically
- System frameworks first, then third-party

```swift
import Photos
import SwiftUI
```

### Naming Conventions

| Type | Convention | Example |
|------|------------|---------|
| Types (struct, class, enum) | PascalCase | `PhotoLibraryView` |
| Properties & Variables | camelCase | `selectedPhoto` |
| Functions & Methods | camelCase | `fetchPhotos()` |
| Constants | camelCase | `let maxColumnCount = 6` |
| Enum Cases | camelCase | `case loading, loaded, error` |
| Protocols | PascalCase + "able/ing/Protocol" | `Loadable`, `PhotoProviding` |

### SwiftUI View Structure

Order: `@Environment` -> `@State` -> Properties -> `body` -> Subviews -> Methods. Use `#Preview` macro.

### Formatting

- **Indentation**: 4 spaces (no tabs)
- **Line Length**: ~120 characters max
- **Braces**: Opening brace on same line
- **Trailing Closures**: Always use when single closure parameter
- **Method Chaining**: Each modifier on new line

### Concurrency (Swift 6)

This project uses Swift 6 concurrency features:
- `SWIFT_APPROACHABLE_CONCURRENCY = YES`
- `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`

Use `@Observable` + `async/await`:
```swift
@Observable
final class PhotoViewModel {
    private(set) var photos: [Photo] = []
    func load() async { photos = await service.fetchAll() }
}
```

### iOS 26 Liquid Glass

Use the new `.glassEffect()` API:
```swift
Button("Action") { }
    .glassEffect(.regular.interactive(), in: .capsule)
```

---

## Project Structure

```
EasySwiftUI/
├── EasySwiftUIApp.swift      # App entry point (@main)
├── ContentView.swift          # Root content view
├── Features/                  # Feature modules
│   ├── PhotoLibrary/          # Photo library feature
│   │   ├── MainTabView.swift           # Main tab navigation
│   │   ├── PhotoLibraryContentView.swift
│   │   ├── PhotoLibraryService.swift   # Photo access service
│   │   ├── PhotoGridView.swift
│   │   ├── PhotoThumbnailView.swift
│   │   └── SearchView.swift
│   └── SmartAlbum/            # Smart album feature
│       ├── Models/
│       │   └── SmartAlbum.swift        # Album data model
│       └── Views/
│           ├── SmartAlbumView.swift    # Main grid view
│           └── SmartAlbumCard.swift    # Album card component
├── Components/                # Reusable UI components
├── Services/                  # Business logic & API
└── Extensions/                # Swift extensions
```

---

## Do's and Don'ts

### Do
- Use `@Observable` macro (not `ObservableObject`)
- Use `async/await` for asynchronous code
- Use `#Preview` macro for SwiftUI previews
- Use SF Symbols for icons
- Support Dynamic Type
- Test on multiple device sizes

### Don't
- Don't use force unwrapping (`!`) except in tests/previews
- Don't use `ObservableObject` (use `@Observable` instead)
- Don't hardcode colors (use semantic colors)
- Don't ignore accessibility
- Don't commit `xcuserdata/` or `.DS_Store`

---

## Resources

- [SwiftUI Documentation](https://developer.apple.com/documentation/swiftui)
- [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)
- [SF Symbols](https://developer.apple.com/sf-symbols/)

---

## Current Development Status

### Smart Album Feature (智能相册)

**Status**: Phase 1 Completed

#### Phase 1: Album Grid Layout (Completed)

Implemented a 2-column scrollable grid displaying smart albums with:
- Square cards with 16pt corner radius
- Cover image loaded from photo library (first photo)
- Title label (album type) at bottom-left
- Subtitle label (photo count) below title in smaller font
- Bottom gradient overlay for text readability

**Files Created**:
- `Features/SmartAlbum/Models/SmartAlbum.swift` - Data model with mock data
- `Features/SmartAlbum/Views/SmartAlbumCard.swift` - Album card component
- `Features/SmartAlbum/Views/SmartAlbumView.swift` - Main grid view

**Files Modified**:
- `Features/PhotoLibrary/MainTabView.swift` - Integrated SmartAlbumView

#### Upcoming Phases

| Phase | Description | Status |
|-------|-------------|--------|
| Phase 2 | Category picker (类别/事物/地点/类型) | Pending |
| Phase 3 | Liquid Glass effects | Pending |
| Phase 4 | Album detail view | Pending |
| Phase 5 | Real smart album data from Photos framework | Pending |

See `Docs/SmartUI.md` for detailed design specifications.
