# iOS Photo Classification System - Technical Knowledge Base

> A comprehensive guide for implementing automatic photo classification using Apple's Vision framework.

---

## System Overview

This document describes a photo classification system that automatically categorizes photos into 8 major categories using Apple's on-device machine learning capabilities. The system is designed for iOS 18+ and requires no external ML models or network requests.

### Core Capabilities

- **On-device processing** - All recognition happens locally using Apple's Vision framework
- **Two-stage recognition** - Specialized pet detection + general classification
- **8 major categories** - Photos are organized into human-friendly groups
- **Fine-grained labels** - Access to 350+ Apple Vision labels for detailed filtering
- **Persistent caching** - Results stored in SQLite for instant app restarts

---

## Recognition Strategy

### Two-Stage Approach

The system uses a two-stage recognition approach for optimal accuracy:

```
Stage 1: VNRecognizeAnimalsRequest (Pet Detection)
    ├── Detects: Cats and Dogs only
    ├── Confidence threshold: 50%
    ├── If detected → Skip Stage 2, return pet result
    └── If not detected → Continue to Stage 2

Stage 2: VNClassifyImageRequest (General Classification)
    ├── Returns: 350+ possible labels
    ├── Storage threshold: 5% (save Top 5 labels)
    ├── Display threshold: 75%
    └── Maps labels → 8 major categories
```

### Why Two Stages?

`VNRecognizeAnimalsRequest` is specifically trained for cat/dog detection and provides superior accuracy compared to the general classifier. By checking it first, we ensure pets are correctly identified even when general classification might return ambiguous results.

---

## The 8 Major Categories

| Category | ID | Description | Examples |
|----------|-----|-------------|----------|
| Landscape | `landscape` | Natural scenery, outdoor environments | Mountains, beaches, forests, cityscapes |
| Pet | `pet` | Domestic cats and dogs | Cat photos, dog photos |
| Animal | `animal` | All animals except cats/dogs | Birds, fish, wildlife, insects |
| Building | `building` | Architecture and interior spaces | Houses, restaurants, rooms, bridges |
| Food | `food` | Food, drinks, ingredients | Meals, fruits, coffee, desserts |
| People | `people` | Human subjects | Portraits, selfies, group photos |
| Text | `text` | Documents and screenshots | Books, receipts, app screenshots |
| Other | `other` | Unclassified content | Abstract, objects, unclear images |

### Category Priority

When a photo matches multiple categories, use this priority order:
```
pet > people > animal > food > text > building > landscape > other
```

This ensures that a photo of a person eating food is categorized as "people" rather than "food".

---

## Confidence Thresholds

| Threshold | Value | Purpose |
|-----------|-------|---------|
| Pet Detection | 0.50 (50%) | Lower threshold because specialized API is more reliable |
| General Display | 0.75 (75%) | Higher threshold to reduce false positives |
| Database Storage | 0.05 (5%) | Store more labels for future flexibility |

---

## Implementation Guide

### Step 1: Load Photo Thumbnail

Always use thumbnails (256x256) for recognition to optimize performance:

```swift
import Photos
import Vision

func loadThumbnail(for asset: PHAsset) async -> CIImage? {
    await withCheckedContinuation { continuation in
        let options = PHImageRequestOptions()
        options.isSynchronous = false
        options.resizeMode = .fast
        options.deliveryMode = .fastFormat
        options.isNetworkAccessAllowed = true
        
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 256, height: 256),
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            guard let uiImage = image,
                  let ciImage = CIImage(image: uiImage)
            else {
                continuation.resume(returning: nil)
                return
            }
            continuation.resume(returning: ciImage)
        }
    }
}
```

### Step 2: Pet Detection

```swift
func detectPet(_ ciImage: CIImage) async -> (label: String, confidence: Float)? {
    await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNRecognizeAnimalsRequest()
            let handler = VNImageRequestHandler(ciImage: ciImage, orientation: .up)
            
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: nil)
                return
            }
            
            guard let results = request.results,
                  let firstAnimal = results.first,
                  let label = firstAnimal.labels.first,
                  label.confidence >= 0.5  // 50% threshold
            else {
                continuation.resume(returning: nil)
                return
            }
            
            // Apple returns "Cat" or "Dog" - convert to lowercase
            let tagName = label.identifier.lowercased()
            continuation.resume(returning: (tagName, label.confidence))
        }
    }
}
```

### Step 3: General Classification

```swift
func classifyImage(_ ciImage: CIImage) async -> [(label: String, confidence: Float)]? {
    await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(ciImage: ciImage, orientation: .up)
            
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: nil)
                return
            }
            
            guard let results = request.results else {
                continuation.resume(returning: nil)
                return
            }
            
            // Filter >= 5% confidence, take Top 5
            let filtered = results
                .filter { $0.confidence >= 0.05 }
                .prefix(5)
                .map { ($0.identifier, $0.confidence) }
            
            continuation.resume(returning: filtered.isEmpty ? nil : Array(filtered))
        }
    }
}
```

### Step 4: Full Recognition Flow

```swift
func recognizePhoto(_ asset: PHAsset) async -> [(String, Float)]? {
    guard let ciImage = await loadThumbnail(for: asset) else {
        return nil
    }
    
    // Stage 1: Try pet detection first
    if let petResult = await detectPet(ciImage) {
        return [petResult]
    }
    
    // Stage 2: General classification
    return await classifyImage(ciImage)
}
```

---

## Category Mapping

### Keyword-Based Mapping Algorithm

Map Apple Vision labels to the 8 major categories using keyword matching:

```swift
enum Category: String, CaseIterable {
    case landscape, pet, animal, building, food, people, text, other
}

func mapToCategory(_ identifier: String) -> Category {
    let key = identifier.lowercased().replacingOccurrences(of: " ", with: "_")
    
    // Check in priority order
    if petKeywords.contains(key) { return .pet }
    if peopleKeywords.contains(key) { return .people }
    if animalKeywords.contains(key) { return .animal }
    if foodKeywords.contains(key) { return .food }
    if textKeywords.contains(key) { return .text }
    if buildingKeywords.contains(key) { return .building }
    if landscapeKeywords.contains(key) { return .landscape }
    return .other
}
```

### Multi-Category Assignment

A photo can belong to multiple categories. Collect all matching categories:

```swift
func assignCategories(tags: [(String, Float)]) -> Set<Category> {
    var matched = Set<Category>()
    
    for (label, confidence) in tags {
        let category = mapToCategory(label)
        
        // Pet uses lower threshold
        let threshold: Float = category == .pet ? 0.5 : 0.75
        
        if confidence >= threshold && category != .other {
            matched.insert(category)
        }
    }
    
    // Fallback: if nothing matched, find best category
    if matched.isEmpty {
        let best = findBestCategory(from: tags, threshold: 0.75)
        matched.insert(best)
    }
    
    return matched
}

func findBestCategory(from tags: [(String, Float)], threshold: Float) -> Category {
    var scores: [Category: Float] = [:]
    
    for (label, confidence) in tags where confidence >= threshold {
        let category = mapToCategory(label)
        scores[category, default: 0] += confidence
    }
    
    return scores.max(by: { $0.value < $1.value })?.key ?? .other
}
```

---

## Complete Keyword Lists

### Pet Keywords (9 keywords)
```swift
let petKeywords: Set<String> = [
    "cat", "feline", "kitten",
    "canine", "corgi", "dog", "hound", "husky", "retriever"
]
```

### People Keywords (29 keywords)
```swift
let peopleKeywords: Set<String> = [
    // Direct human references
    "adult", "baby", "bride", "bridesmaid", "child", "crowd", "face", 
    "family", "groom", "people", "person", "portrait", "selfie", "teen",
    // Human roles
    "acrobat", "ballet_dancer", "clown", "deejay", "entertainer",
    "jockey_horse", "santa_claus", "singer",
    // Human activities (where human is the subject)
    "concert", "conference", "parade", "performance", "wedding", 
    "graduation", "ceremony", "party", "celebration"
]
```

### Animal Keywords (74 keywords)
```swift
let animalKeywords: Set<String> = [
    // Small pets (not cat/dog)
    "bunny", "hamster", "rabbit",
    // Wild mammals
    "animal", "bear", "camel", "cetacean", "deer", "elephant", "fox",
    "giraffe", "gorilla", "hippopotamus", "horse", "kangaroo", "koala", 
    "leopard", "lion", "mammal", "monkey", "panda", "rhinoceros", "tiger", 
    "ungulates", "whale", "wolf", "zebra",
    // Farm animals
    "cow", "donkey", "goat", "pig", "sheep",
    // Birds
    "bird", "cockatoo", "crow", "dove", "duck", "eagle", "flamingo", 
    "goose", "gull", "hawk", "heron", "hummingbird", "owl", "parrot", 
    "peacock", "pelican", "penguin", "pigeon", "raptor", "rooster", 
    "sparrow", "swan", "toucan",
    // Reptiles/Amphibians
    "frog", "lizard", "snake", "tortoise", "turtle",
    // Insects
    "arachnid", "arthropods", "bee", "butterfly", "dragonfly", "insect", "ladybug",
    // Marine life
    "conch", "dolphin", "fish", "goldfish", "jellyfish", "octopus", 
    "seahorse", "shark", "starfish",
    // Other
    "rodent"
]
```

### Food Keywords (157 keywords)
```swift
let foodKeywords: Set<String> = [
    // Fruits
    "apple", "apricot", "avocado", "banana", "berry", "blackberry", 
    "blueberry", "cantaloupe", "cherry", "citrus_fruit", "coconut", 
    "cranberry", "durian", "fig", "fruit", "grape", "grapefruit", "guava",
    "honeydew", "kiwi", "lemon", "lime", "lychee", "mango", "mangosteen", 
    "melon", "nectarine", "oranges", "papaya", "passionfruit", "peach", 
    "pear", "persimmon", "pineapple", "plum", "pomegranate", "rambutan", 
    "raspberry", "starfruit", "strawberry", "watermelon",
    // Vegetables
    "artichoke", "asparagus", "bean", "beet", "bell_pepper", "broccoli", 
    "cabbage", "carrot", "cauliflower", "celery", "corn", "cucumber",
    "eggplant", "garlic", "grain", "green_beans", "kale", "leek", "lettuce", 
    "mushroom", "onion", "pea", "potato", "pumpkin", "radish", "spinach", 
    "tomato", "vegetable", "zucchini",
    // Main dishes
    "bacon", "bagel", "baked_goods", "beef", "bread", "burrito", "butter", 
    "cake", "casserole", "cereal", "cheese", "cheesecake", "cookie", "crepe", 
    "croissant", "curry", "dessert", "donut", "dumpling", "egg", "food",
    "fried_chicken", "fries", "grilled_chicken", "hamburger", "hotdog", 
    "kebab", "meat", "meatball", "muffin", "naan", "nachos", "omelet", 
    "paella", "pancake", "pasta", "pastry", "pie", "pizza", "popcorn",
    "pretzel", "pudding", "quesadilla", "ramen", "rice", "risotto", "salad", 
    "sandwich", "satay", "sausage", "scrambled_eggs", "seafood", "shellfish", 
    "shellfish_prepared", "soup", "souvlaki", "spaghetti", "steak", "sushi", 
    "taco", "tapas", "tempura", "toast", "tortilla", "waffle", "wonton", 
    "yogurt", "yolk",
    // Desserts
    "birthday_cake", "brownie", "candy", "chocolate", "cupcake", 
    "frozen_dessert", "gingerbread", "ice_cream", "lollipop", "marshmallow",
    // Drinks
    "beer", "bubble_tea", "cocktail", "coffee", "drink", "espresso", "juice",
    "lemonade", "milkshake", "smoothie", "soda", "tea_drink", "wine", "wine_bottle",
    // Condiments
    "condiment", "seasonings"
]
```

### Text Keywords (26 keywords)
```swift
let textKeywords: Set<String> = [
    // Documents
    "book", "calendar", "certificate", "chalkboard", "chart", "diagram", 
    "document", "envelope", "handwriting", "illustrations", "magazine", 
    "map", "menu", "newspaper", "note", "page", "passport", "printed_page", 
    "receipt", "sign", "sticky_note", "text", "ticket", "whiteboard", "writing",
    // Screenshots
    "screenshot"
]
```

### Building Keywords (99 keywords)
```swift
let buildingKeywords: Set<String> = [
    // Residential
    "apartment", "barn", "cabin", "domicile", "farm", "house", 
    "house_single", "houseboat", "igloo",
    // Commercial/Public
    "airport", "amusement_park", "aquarium", "arena", "auditorium", "bar",
    "belltower", "bleachers", "bridge", "building", "casino", "castle", 
    "cathedral", "church", "clock_tower", "colosseum", "dam", "dome", 
    "factory", "fortress", "fountain", "gazebo", "health_club", "hospital", 
    "hotel", "library", "lighthouse", "mall", "monastery", "monument", 
    "mosque", "museum", "nightclub", "obelisk", "observatory", "office", 
    "pagoda", "palace", "parking_lot", "pergola", "pier", "playground", 
    "pool", "pyramid", "restaurant", "rink", "ruins", "skyscraper", 
    "stadium", "station", "storefront", "synagogue", "temple", "theater", 
    "tower", "train_station", "tunnel", "warehouse", "windmill",
    // Interior spaces
    "bathroom", "bedroom", "cellar", "classroom", "closet", "cubicle", 
    "deck", "dining_room", "elevator", "escalator", "fireplace", 
    "interior_room", "interior_shop", "kitchen", "living_room", "lobby", "shower",
    // Structural elements
    "arch", "balcony", "door", "fence", "portal", "podium", "roof", 
    "stained_glass", "stairs", "structure", "window"
]
```

### Landscape Keywords (82 keywords)
```swift
let landscapeKeywords: Set<String> = [
    // Sky/Weather
    "aurora", "blue_sky", "blizzard", "celestial_body", "cloud", "cloudy",
    "daytime", "fireworks", "haze", "moon", "night_sky", "rainbow", "sky", 
    "star", "storm", "sun", "sunset_sunrise",
    // Water bodies
    "beach", "coast", "coral_reef", "glacier", "iceberg", "island", "lake", 
    "ocean", "river", "sand", "sand_dune", "sea", "shore", "water", 
    "water_body", "waterfall", "wave", "wetland",
    // Terrain
    "canyon", "cave", "cliff", "desert", "dune", "field", "hill", "land",
    "meadow", "mountain", "peak", "prairie", "rocks", "valley", "volcano",
    // Vegetation
    "blossom", "cactus", "flower", "foliage", "forest", "garden", "grass", 
    "jungle", "maple_tree", "palm_tree", "park", "plant", "rainforest", 
    "rose", "shrub", "tree", "vegetation", "vineyard", "wilderness", "woods",
    // Roads/Paths
    "alley", "path", "railroad", "road", "sidewalk", "street",
    // Other outdoor
    "outdoor", "snow", "underwater",
    // Urban landscape
    "cityscape"
]
```

---

## Database Schema for Caching

### Tags Table Structure

```sql
CREATE TABLE photo_tags (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    photo_id TEXT NOT NULL,           -- Unique photo identifier
    tag_name TEXT NOT NULL,           -- Vision label (e.g., "food_cake")
    confidence REAL NOT NULL,         -- 0.0 to 1.0
    rank INTEGER NOT NULL             -- 1-5 (sorted by confidence)
);

CREATE INDEX idx_photo_id ON photo_tags(photo_id);
```

### Batch Insert Pattern

For performance, batch database writes every 50 photos:

```swift
var pendingRecords: [(photoId: String, tags: [(String, Float)])] = []
let batchSize = 50

func saveTagsForPhoto(_ photoId: String, tags: [(String, Float)]) {
    pendingRecords.append((photoId, tags))
    
    if pendingRecords.count >= batchSize {
        flushToDatabase()
    }
}

func flushToDatabase() {
    // Batch insert in a transaction
    database.transaction {
        for record in pendingRecords {
            for (rank, tag) in record.tags.prefix(5).enumerated() {
                // INSERT INTO photo_tags ...
            }
        }
    }
    pendingRecords.removeAll()
}
```

---

## System Type Albums

Separate from Vision classification, iOS provides smart album types:

| PHAssetCollectionSubtype | Display Name |
|--------------------------|--------------|
| `.smartAlbumScreenshots` | Screenshots |
| `.smartAlbumFavorites` | Favorites |
| `.smartAlbumLivePhotos` | Live Photos |
| `.smartAlbumPanoramas` | Panoramas |
| `.smartAlbumBursts` | Bursts |
| `.smartAlbumSelfPortraits` | Selfies |
| `.smartAlbumVideos` | Videos |
| `.smartAlbumRAW` | RAW |
| `.smartAlbumTimelapses` | Time-lapse |
| `.smartAlbumSlomoVideos` | Slo-mo |
| `.smartAlbumAnimated` | Animated |
| `.smartAlbumCinematic` | Cinematic |
| `.smartAlbumSpatial` | Spatial (iOS 18+) |

### Query System Albums

```swift
func getPhotosInSmartAlbum(_ subtype: PHAssetCollectionSubtype) -> Set<String> {
    var identifiers = Set<String>()
    
    let collections = PHAssetCollection.fetchAssetCollections(
        with: .smartAlbum, 
        subtype: subtype, 
        options: nil
    )
    
    collections.enumerateObjects { collection, _, _ in
        let assets = PHAsset.fetchAssets(in: collection, options: nil)
        assets.enumerateObjects { asset, _, _ in
            identifiers.insert(asset.localIdentifier)
        }
    }
    
    return identifiers
}
```

---

## Performance Optimization

### Recommended Settings

| Parameter | Value | Reason |
|-----------|-------|--------|
| Thumbnail size | 256x256 | Optimal for Vision accuracy vs. speed |
| Max concurrent | 5 | Balance between speed and memory |
| Batch DB writes | 50 records | Reduce I/O overhead |
| Delivery mode | `.fastFormat` | Faster thumbnail loading |

### Concurrent Processing Pattern

```swift
func recognizeAllPhotos(_ photos: [PHAsset]) async {
    let maxConcurrent = 5
    
    await withTaskGroup(of: (String, [(String, Float)]?).self) { group in
        var iterator = photos.makeIterator()
        var activeCount = 0
        
        // Initial batch
        while activeCount < maxConcurrent, let photo = iterator.next() {
            group.addTask {
                let tags = await self.recognizePhoto(photo)
                return (photo.localIdentifier, tags)
            }
            activeCount += 1
        }
        
        // Process results and add new tasks
        for await (photoId, tags) in group {
            if let tags = tags {
                saveTagsForPhoto(photoId, tags: tags)
            }
            
            if let photo = iterator.next() {
                group.addTask {
                    let tags = await self.recognizePhoto(photo)
                    return (photo.localIdentifier, tags)
                }
            }
        }
    }
    
    flushToDatabase()
}
```

---

## Versioning & Cache Invalidation

When category mapping rules change, invalidate the cache:

```swift
let currentModelVersion = 1  // Increment when rules change

func checkAndResetCacheIfNeeded() {
    let savedVersion = UserDefaults.standard.integer(forKey: "modelVersion")
    
    if savedVersion != currentModelVersion {
        // Clear all cached tags
        database.execute("DELETE FROM photo_tags")
        UserDefaults.standard.set(currentModelVersion, forKey: "modelVersion")
    }
}
```

---

## Quick Reference

### Recognition Flow
```
1. Load 256x256 thumbnail (PHImageManager)
2. Try VNRecognizeAnimalsRequest (threshold: 50%)
   → If cat/dog detected, return ["cat"/"dog"]
3. Fall back to VNClassifyImageRequest
   → Filter >= 5%, take Top 5
4. Map labels to categories using keyword lists
5. Save to database (batch every 50)
```

### Data Access Pattern
```swift
// Per-photo labels (stored)
photo.tags = [("food_cake", 0.85), ("dessert", 0.72), ...]

// Derived categories (computed)
photo.categories = [.food]  // From keyword mapping

// System types (from PHAssetCollection)
photo.systemTypes = ["Screenshots", "Favorites"]
```

### Category Assignment Rules
1. A photo can belong to **multiple** categories
2. Use 75% threshold for most categories
3. Use 50% threshold for pets (specialized API)
4. If no category matches above threshold, use `findBestCategory()`
5. Skip `.other` when collecting matches (add as fallback only)

---

*Version: 1.0 | iOS 18+ | Vision Framework*
