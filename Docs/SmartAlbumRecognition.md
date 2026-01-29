# Smart Album Recognition - Implementation Guide

> Technical documentation for the photo recognition and smart album categorization system.

---

## Overview

The Smart Album Recognition system uses Apple's Vision framework to automatically classify photos into categories and "things" (individual tags). Results are stored in SwiftData for persistence and displayed in the "智能" tab.

### Architecture

```
SmartAlbum/
├── Models/
│   ├── PhotoTag.swift              # SwiftData model for recognition results
│   └── RecognitionCategory.swift   # Category enum + keyword mapping
├── Services/
│   └── PhotoRecognitionService.swift  # Vision framework integration
├── ViewModels/
│   ├── CategoryAlbumViewModel.swift   # 8 major categories
│   └── ThingsAlbumViewModel.swift     # Individual tags as albums
└── Views/
    ├── SmartAlbumView.swift           # Main view with scanning UI
    └── SmartAlbumCategoryPicker.swift # Category tab picker
```

---

## Data Models

### PhotoTag (SwiftData)

```swift
@Model
final class PhotoTag {
    @Attribute(.unique) var photoId: String  // PHAsset.localIdentifier
    var tags: [TagEntry]                      // Vision labels with confidence
    var categories: [String]                  // Assigned category IDs
    var recognizedAt: Date
}

struct TagEntry: Codable {
    let name: String       // Vision label (e.g., "food_cake")
    let confidence: Float  // 0.0 ~ 1.0
}
```

### RecognitionCategory

```swift
enum RecognitionCategory: String, CaseIterable {
    case landscape, pet, animal, building, food, people, text, other
    
    var displayName: String { ... }  // Localized name
    var icon: String { ... }          // SF Symbol
    var priority: Int { ... }         // Sorting order
}
```

**Priority Order**: pet > people > animal > food > text > building > landscape > other

---

## PhotoRecognitionService

### Public Interface

```swift
@Observable
final class PhotoRecognitionService {
    // State
    private(set) var isScanning: Bool
    private(set) var progress: Double       // 0.0 ~ 1.0
    private(set) var processedCount: Int
    private(set) var totalCount: Int
    private(set) var pendingCount: Int
    
    // Callback for UI refresh (fires every 100 photos)
    var onRefreshNeeded: (() -> Void)?
    
    // Methods
    func checkPendingPhotos(modelContext:) async -> Int
    func startRecognition(modelContext:) async
    func cancelRecognition()
}
```

### Recognition Flow

```
1. Check pending photos (not yet recognized)
   └── Compare PHAsset IDs vs PhotoTag records in SwiftData

2. Load 256x256 thumbnail for each photo
   └── PHImageManager with .fastFormat delivery

3. Two-stage Vision recognition:
   Stage 1: VNRecognizeAnimalsRequest
   ├── Detects cats/dogs with 50% threshold
   └── If detected → Skip Stage 2, return pet result
   
   Stage 2: VNClassifyImageRequest
   ├── Returns 350+ possible labels
   └── Filter >= 5% confidence, take Top 5

4. Map tags to categories using keyword lists
   └── See CLASSIFICATION_LOGIC.md for complete lists

5. Save to SwiftData (batch every 50 records)

6. Trigger UI refresh every 100 photos
   └── Calls onRefreshNeeded callback
```

### Concurrency Pattern

```swift
// Max 5 concurrent recognition tasks
await withTaskGroup(of: (String, [TagEntry]?).self) { group in
    // Start initial batch of 5
    while activeCount < maxConcurrent, let photo = iterator.next() {
        group.addTask { await self.recognizePhoto(photo) }
        activeCount += 1
    }
    
    // Process results and add new tasks
    for await (photoId, tags) in group {
        // Save result, update progress
        // Add next photo to group
    }
}
```

### Configuration

| Parameter | Value | Purpose |
|-----------|-------|---------|
| `maxConcurrent` | 5 | Concurrent Vision tasks |
| `batchSize` | 50 | SwiftData batch save interval |
| `refreshInterval` | 100 | UI refresh interval (photos) |
| Thumbnail size | 256x256 | Vision processing size |

---

## ViewModels

### CategoryAlbumViewModel

Manages the 8 major categories for the "类别" tab.

```swift
@Observable
final class CategoryAlbumViewModel {
    private(set) var albums: [CategoryAlbum]       // Non-empty categories
    private(set) var coverImages: [String: UIImage]
    
    func loadAlbums(modelContext:)
    func getPhotoIds(for category:) -> [String]
}

struct CategoryAlbum: Identifiable {
    let id: String                 // Category rawValue
    let category: RecognitionCategory
    let photoCount: Int
    let photoIds: [String]
    
    var displayName: String
    var icon: String
    var coverPhotoId: String?
}
```

**Behavior**:
- Only shows categories with photos (non-empty)
- Sorted by category priority
- Loads cover images asynchronously (first photo in each category)

### ThingsAlbumViewModel

Manages individual Vision tags for the "事物" tab.

```swift
@Observable
final class ThingsAlbumViewModel {
    private(set) var albums: [ThingAlbum]          // All unique tags
    private(set) var coverImages: [String: UIImage]
    
    func loadAlbums(modelContext:)
    func getPhotoIds(for tagName:) -> [String]
    func loadMoreCoverImages(startingAt:) async    // Lazy loading
}

struct ThingAlbum: Identifiable {
    let id: String         // Tag name
    let tagName: String
    let photoCount: Int
    let photoIds: [String]
}
```

**Behavior**:
- Shows ALL unique Vision tags as albums
- Sorted by photo count (descending)
- Lazy loads cover images (first 20, then on scroll)

---

## SmartAlbumView

### UI States

| State | Display |
|-------|---------|
| First time (no scans) | Scan prompt view with "开始扫描" button |
| During scanning | Progress banner at top + album grid below |
| After scanning | Album grid with albums |
| New photos detected | Rescan banner at top |

### Scanning Progress Banner

During recognition, a compact progress banner appears at the top of the album grid:

```swift
private var scanningProgressBanner: some View {
    VStack(spacing: 8) {
        HStack {
            Image(systemName: "sparkles")
                .symbolEffect(.pulse, options: .repeating)
            
            VStack(alignment: .leading) {
                Text("正在识别照片...")
                Text("\(processedCount) / \(totalCount)")
            }
            
            Spacer()
            
            Text("\(Int(progress * 100))%")
            Button("取消") { cancelRecognition() }
        }
        
        ProgressView(value: progress)
    }
}
```

**Key Features**:
- Albums display simultaneously with scanning (not blocked)
- Progress shows count, percentage, and progress bar
- Refresh every 100 photos via `onRefreshNeeded` callback
- Cancel button to stop scanning

### Refresh Callback Setup

```swift
.onAppear {
    recognitionService.onRefreshNeeded = { [self] in
        reloadAlbums()
    }
}
```

---

## PHImageManager Continuation Pattern

When using `PHImageManager.requestImage` with Swift concurrency, the completion handler can be called multiple times (degraded image first, then high-quality). This causes a fatal error with continuations.

### The Problem

```swift
// WRONG - Can crash with "continuation resumed more than once"
return await withCheckedContinuation { continuation in
    imageManager.requestImage(...) { image, _ in
        continuation.resume(returning: image)  // May be called twice!
    }
}
```

### The Solution

Track whether the continuation has been resumed and only accept the final (non-degraded) image:

```swift
// CORRECT - Safe continuation pattern
return await withCheckedContinuation { continuation in
    var hasResumed = false
    imageManager.requestImage(...) { image, info in
        let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
        guard !hasResumed, !isDegraded else { return }
        hasResumed = true
        continuation.resume(returning: image)
    }
}
```

**Files using this pattern**:
- `CategoryAlbumViewModel.swift` - `loadThumbnail(for:)`
- `ThingsAlbumViewModel.swift` - `loadThumbnail(for:)`
- `PhotoDetailViewModel.swift` - `loadThumbnail(for:size:)`
- `LocalAlbumService.swift` - `loadThumbnail(for:)`
- `PhotoLibraryService.swift` - `loadThumbnail(for:targetSize:)`

---

## SwiftData Integration

### App Setup

```swift
// EasySwiftUIApp.swift
@main
struct EasySwiftUIApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: PhotoTag.self)
    }
}
```

### View Access

```swift
struct SmartAlbumView: View {
    @Environment(\.modelContext) private var modelContext
    
    func startScanning() async {
        await recognitionService.startRecognition(modelContext: modelContext)
    }
}
```

### Batch Saving

```swift
private func saveBatch(_ records: [PhotoTag], modelContext: ModelContext) {
    for record in records {
        modelContext.insert(record)
    }
    
    do {
        try modelContext.save()
    } catch {
        print("Failed to save batch: \(error)")
    }
}
```

---

## Performance Considerations

### Memory

- Use 256x256 thumbnails for Vision (not full-size images)
- Batch database writes every 50 records
- Lazy load cover images in ThingsAlbumViewModel

### Speed

- Max 5 concurrent Vision tasks (balance CPU/memory)
- Use `.fastFormat` delivery mode for thumbnails
- Incremental scanning (only process new photos)

### UI Responsiveness

- Show albums during scanning (not blocked)
- Refresh every 100 photos
- All UI updates on MainActor

---

## Future Improvements

1. **Places Tab**: Use `CLGeocoder` to reverse-geocode photo locations
2. **Types Tab**: Leverage `PHAssetCollectionSubtype` for system smart albums
3. **Search**: Full-text search across tags and categories
4. **Album Detail View**: Show photos for a specific category/tag
5. **Localization**: Translate category names and UI strings

---

*See also: [CLASSIFICATION_LOGIC.md](CLASSIFICATION_LOGIC.md) for complete keyword lists and recognition thresholds.*
