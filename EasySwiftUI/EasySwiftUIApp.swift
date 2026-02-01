//
//  EasySwiftUIApp.swift
//  EasySwiftUI
//
//  Created by Zander Wang on 2026/1/28.
//

import SwiftData
import SwiftUI

@main
struct EasySwiftUIApp: App {
    let modelContainer: ModelContainer
    
    init() {
        do {
            let schema = Schema([
                PhotoTag.self,
                LocationData.self,
                PhotoLocationIndex.self
            ])
            let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            modelContainer = try ModelContainer(for: schema, configurations: [modelConfiguration])
            
            // Debug: Print storage location
            let url = modelConfiguration.url
            print("[SwiftData] 🗄️ Store location: \(url.path)")
            
            // Debug: Check existing data count
            let context = ModelContext(modelContainer)
            let photoTagCount = (try? context.fetchCount(FetchDescriptor<PhotoTag>())) ?? 0
            let locationIndexCount = (try? context.fetchCount(FetchDescriptor<PhotoLocationIndex>())) ?? 0
            let locationDataCount = (try? context.fetchCount(FetchDescriptor<LocationData>())) ?? 0
            
            print("[SwiftData] 📊 启动时数据统计:")
            print("  - PhotoTag: \(photoTagCount) 条")
            print("  - PhotoLocationIndex: \(locationIndexCount) 条")
            print("  - LocationData: \(locationDataCount) 条")
            
        } catch {
            fatalError("Could not initialize ModelContainer: \(error)")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(modelContainer)
    }
}
