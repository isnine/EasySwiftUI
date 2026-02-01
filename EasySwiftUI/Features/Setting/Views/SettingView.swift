//
//  SettingView.swift
//  EasySwiftUI
//
//  Created by Zander on 2026/02/01.
//

import SwiftUI
import StoreKit

struct SettingView: View {
    @Environment(\.requestReview) private var requestReview
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        Form {
            introSection
            feedbackSection
            ratingSection
            otherSection
        }
        .navigationTitle("设置")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
    
    // MARK: - Sections
    
    private var introSection: some View {
        Section {
            Text("简忆相册目前是一个为爱发电的项目，由独立开发者利用业余时间开发维护。如果你喜欢这个应用，欢迎给予支持和反馈，这将是我持续更新的最大动力。")
                .font(.body)
                .foregroundStyle(.secondary)
        } header: {
            Text("介绍")
        }
    }
    
    private var feedbackSection: some View {
        Section {
            Link(destination: URL(string: "mailto:xiaozwan@outlook.com?subject=简忆相册反馈")!) {
                HStack {
                    Label("邮件反馈", systemImage: "envelope")
                    Spacer()
                    Text("xiaozwan@outlook.com")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.primary)
        } header: {
            Text("反馈")
        }
    }
    
    private var ratingSection: some View {
        Section {
            Button {
                requestReview()
            } label: {
                Label("给个好评", systemImage: "star")
            }
        } header: {
            Text("评价")
        } footer: {
            Text("您的好评是对我最大的鼓励")
        }
    }
    
    private var otherSection: some View {
        Section {
            Button {
                purchaseDonation()
            } label: {
                HStack {
                    Label("打赏支持", systemImage: "heart")
                    Spacer()
                    Text("请我喝杯咖啡")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.primary)
            
            HStack {
                Label("版本", systemImage: "info.circle")
                Spacer()
                Text(versionString)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("其他")
        }
    }
    
    // MARK: - Helpers
    
    private var versionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
    
    private func purchaseDonation() {
        // TODO: 使用 StoreKit 2 实现内购
        // 在 Phase 2 的内购系统中实现
        Task {
            do {
                let products = try await Product.products(for: ["com.zanderwang.EasySwiftUI.supportDrinks"])
                if let product = products.first {
                    let result = try await product.purchase()
                    switch result {
                    case .success(let verification):
                        switch verification {
                        case .verified:
                            print("Purchase successful!")
                        case .unverified:
                            print("Purchase unverified")
                        }
                    case .userCancelled:
                        break
                    case .pending:
                        break
                    @unknown default:
                        break
                    }
                }
            } catch {
                print("Failed to purchase: \(error)")
            }
        }
    }
}

#Preview {
    NavigationStack {
        SettingView()
    }
}
