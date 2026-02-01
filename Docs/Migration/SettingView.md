# SettingView 设计文档

本文档描述如何在 EasySwiftUI 中实现设置页面，参考 easy 项目的实现。

---

## 1. 功能概述

设置页面是用户访问应用信息、反馈问题和支持开发者的入口。

### 功能点
- 应用介绍说明
- 邮件反馈入口
- App Store 评价入口
- 打赏/捐赠入口
- 版本信息显示

---

## 2. Easy 项目实现分析

### 2.1 文件位置
```
easy/Module/Setting/SettingView.swift
```

### 2.2 代码结构

```swift
struct SettingView: View {
    // 内部 Model 定义
    private struct Model: Identifiable {
        let id = UUID()
        let title: String
        let body: String
        let url: URL?
    }
    
    // 内部 ItemView 组件
    private struct ItemView: View { ... }
    
    // 数据源
    private let feedBackSection: [Model] = [...]
    private let otherSection: [Model] = [...]
    private let donateSection: [Model] = [...]
    
    var body: some View {
        Form {
            Section(header: Text("介绍")) { ... }
            Section(header: Text("反馈")) { ... }
            Section(header: Text("评价")) { ... }
            Section(header: Text("其他")) { ... }
        }
    }
}
```

### 2.3 关键功能

#### 打赏功能
```swift
if item.url?.absoluteString == "https://support_drinks" {
    StoreHelper.buy(productId: "name.wxz.easy.supportDrinks")
}
```

#### App Store 评价
```swift
if item.url?.absoluteString == "https://itunes.apple.com/app/id1390326774" {
    if let windowScene = UIApplication.shared.currentWindowScene {
        SKStoreReviewController.requestReview(in: windowScene)
    }
}
```

#### 打开外部链接
```swift
if let url = item.url {
    UIApplication.shared.open(url, options: [:], completionHandler: nil)
}
```

---

## 3. EasySwiftUI 实现方案

### 3.1 文件结构
```
Features/Setting/
├── Views/
│   └── SettingView.swift
└── ViewModels/
    └── SettingViewModel.swift (可选)
```

### 3.2 推荐实现

```swift
import SwiftUI
import StoreKit

struct SettingView: View {
    @Environment(\.requestReview) private var requestReview
    
    var body: some View {
        Form {
            introSection
            feedbackSection
            ratingSection
            otherSection
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    // MARK: - Sections
    
    private var introSection: some View {
        Section {
            Text("简忆相册目前是一个为爱发电的项目...")
                .font(.body)
                .foregroundStyle(.secondary)
        } header: {
            Text("介绍")
        }
    }
    
    private var feedbackSection: some View {
        Section {
            Link(destination: URL(string: "mailto:xiaozwan@outlook.com")!) {
                HStack {
                    Text("邮件反馈")
                    Spacer()
                    Text("xiaozwan@outlook.com")
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("反馈")
        }
    }
    
    private var ratingSection: some View {
        Section {
            Button {
                requestReview()
            } label: {
                Text("给个好评")
            }
        } header: {
            Text("评价")
        }
    }
    
    private var otherSection: some View {
        Section {
            Button {
                // TODO: 调用 StoreKit 2 购买
                purchaseDonation()
            } label: {
                HStack {
                    Text("感谢")
                    Spacer()
                    Text("请我喝杯咖啡")
                        .foregroundStyle(.secondary)
                }
            }
            
            HStack {
                Text("版本")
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
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return "\(version)(\(build))"
    }
    
    private func purchaseDonation() {
        // 使用 StoreKit 2 实现
        Task {
            // 参见 InAppPurchase.md
        }
    }
}
```

### 3.3 iOS 26 Liquid Glass 适配

```swift
// 使用 Liquid Glass 风格的列表
var body: some View {
    List {
        // sections...
    }
    .listStyle(.insetGrouped)
    .scrollContentBackground(.hidden)
    .background(.ultraThinMaterial)
}
```

---

## 4. 依赖项

| 依赖 | 说明 |
|------|------|
| StoreKit | App Store 评价 + 内购 |
| SwiftUI Form/List | UI 组件 |

---

## 5. 测试要点

- [ ] 邮件链接能正确打开邮件客户端
- [ ] App Store 评价弹窗正常显示
- [ ] 打赏购买流程正常
- [ ] 版本号正确显示

---

## 6. 参考文件

- `temp_easy_ref/SettingView.swift` - 原始实现
- `temp_easy_ref/StoreHelper.swift` - 内购逻辑
