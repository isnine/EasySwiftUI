//
//  RecognitionCategory.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/29.
//

import Foundation

/// The 8 major categories for photo classification
enum RecognitionCategory: String, CaseIterable, Identifiable, Codable {
    case landscape
    case pet
    case animal
    case building
    case food
    case people
    case text
    case other
    
    var id: String { rawValue }
    
    /// Display name in English
    var displayName: String {
        switch self {
        case .landscape: return "Landscape"
        case .pet: return "Pets"
        case .animal: return "Animals"
        case .building: return "Buildings"
        case .food: return "Food"
        case .people: return "People"
        case .text: return "Text"
        case .other: return "Other"
        }
    }
    
    /// SF Symbol icon name
    var icon: String {
        switch self {
        case .landscape: return "mountain.2"
        case .pet: return "pawprint"
        case .animal: return "hare"
        case .building: return "building.2"
        case .food: return "fork.knife"
        case .people: return "person.2"
        case .text: return "doc.text"
        case .other: return "square.grid.2x2"
        }
    }
    
    /// Confidence threshold for this category
    var confidenceThreshold: Float {
        // Pet uses lower threshold because VNRecognizeAnimalsRequest is more reliable
        self == .pet ? 0.5 : 0.75
    }
}

// MARK: - Category Priority

extension RecognitionCategory {
    /// Priority order for category assignment when multiple categories match
    /// pet > people > animal > food > text > building > landscape > other
    var priority: Int {
        switch self {
        case .pet: return 8
        case .people: return 7
        case .animal: return 6
        case .food: return 5
        case .text: return 4
        case .building: return 3
        case .landscape: return 2
        case .other: return 1
        }
    }
}

// MARK: - Keyword Mapping

/// Maps Vision framework labels to categories using keyword matching
struct CategoryKeywords {
    
    /// Pet keywords (9 keywords)
    static let pet: Set<String> = [
        "cat", "feline", "kitten",
        "canine", "corgi", "dog", "hound", "husky", "retriever"
    ]
    
    /// People keywords (29 keywords)
    static let people: Set<String> = [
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
    
    /// Animal keywords (74 keywords)
    static let animal: Set<String> = [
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
    
    /// Food keywords (157 keywords)
    static let food: Set<String> = [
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
    
    /// Text keywords (26 keywords)
    static let text: Set<String> = [
        // Documents
        "book", "calendar", "certificate", "chalkboard", "chart", "diagram",
        "document", "envelope", "handwriting", "illustrations", "magazine",
        "map", "menu", "newspaper", "note", "page", "passport", "printed_page",
        "receipt", "sign", "sticky_note", "text", "ticket", "whiteboard", "writing",
        // Screenshots
        "screenshot"
    ]
    
    /// Building keywords (99 keywords)
    static let building: Set<String> = [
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
    
    /// Landscape keywords (82 keywords)
    static let landscape: Set<String> = [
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
    
    /// Map a Vision label to a category
    /// - Parameter identifier: The Vision framework label (e.g., "food_cake")
    /// - Returns: The matched category
    static func mapToCategory(_ identifier: String) -> RecognitionCategory {
        let key = identifier.lowercased().replacingOccurrences(of: " ", with: "_")
        
        // Check in priority order
        if pet.contains(key) { return .pet }
        if people.contains(key) { return .people }
        if animal.contains(key) { return .animal }
        if food.contains(key) { return .food }
        if text.contains(key) { return .text }
        if building.contains(key) { return .building }
        if landscape.contains(key) { return .landscape }
        return .other
    }
    
    /// Assign all matching categories for a set of tags
    /// - Parameter tags: Array of tag entries with confidence scores
    /// - Returns: Set of matching categories
    static func assignCategories(tags: [TagEntry]) -> Set<RecognitionCategory> {
        var matched = Set<RecognitionCategory>()
        
        for tag in tags {
            let category = mapToCategory(tag.name)
            let threshold = category.confidenceThreshold
            
            if tag.confidence >= threshold && category != .other {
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
    
    /// Find the best matching category when no category meets threshold
    private static func findBestCategory(from tags: [TagEntry], threshold: Float) -> RecognitionCategory {
        var scores: [RecognitionCategory: Float] = [:]
        
        for tag in tags where tag.confidence >= threshold {
            let category = mapToCategory(tag.name)
            scores[category, default: 0] += tag.confidence
        }
        
        return scores.max(by: { $0.value < $1.value })?.key ?? .other
    }
}
