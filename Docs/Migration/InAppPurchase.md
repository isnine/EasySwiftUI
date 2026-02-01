# 内购系统设计文档

本文档描述如何在 EasySwiftUI 中实现内购功能，参考 easy 项目的实现。

---

## 1. 功能概述

内购系统用于实现打赏/捐赠功能，让用户支持开发者。

### 功能点
- 产品加载
- 购买流程
- 交易验证
- 错误处理

---

## 2. Easy 项目实现分析

### 2.1 文件位置
```
easy/Util/StoreHelper.swift
```

### 2.2 实现代码

```swift
import StoreKit

public enum StoreError: Error {
    case failedVerification
}

class StoreHelper {
    // 购买产品
    static func buy(productId: String) {
        NoticeHelper.showNotice("正在加载中", "感谢您的支持", theme: .success)
        
        Task {
            if let product = try await Product.products(for: [productId]).first {
                try await purchase(product)
            }
        }
    }
    
    // 错误处理
    static func handleError(_ error: SKError) {
        switch error.code {
        case .unknown:
            NoticeHelper.showError("Unknown error")
        case .clientInvalid:
            NoticeHelper.showError("Not allowed to make the payment")
        case .paymentCancelled:
            break  // 用户取消，不显示错误
        case .paymentInvalid:
            NoticeHelper.showError("The purchase identifier was invalid")
        case .paymentNotAllowed:
            NoticeHelper.showError("The device is not allowed to make the payment")
        case .storeProductNotAvailable:
            NoticeHelper.showError("The product is not available")
        // ... 其他错误
        default:
            NoticeHelper.showError(error.localizedDescription)
        }
    }
}

// 购买逻辑
private func purchase(_ product: Product) async throws -> Transaction? {
    let result = try await product.purchase()
    
    switch result {
    case .success(let verification):
        // 验证交易
        let transaction = try checkVerified(verification)
        
        // 显示感谢信息
        NoticeHelper.showNotice("感谢 \(product.displayName)", "app将会变得更好")
        
        // 完成交易
        await transaction.finish()
        return transaction
        
    default:
        return nil
    }
}

// 验证交易
private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
    switch result {
    case .unverified:
        throw StoreError.failedVerification
    case .verified(let safe):
        return safe
    }
}
```

---

## 3. EasySwiftUI 实现方案

### 3.1 文件结构
```
Features/Store/
├── Services/
│   └── StoreService.swift
├── ViewModels/
│   └── StoreViewModel.swift
└── Views/
    └── DonationView.swift (可选)
```

### 3.2 产品配置

创建 `Products.storekit` 文件用于本地测试:

```json
{
  "identifier": "com.zanderwang.EasySwiftUI.Products",
  "products": [
    {
      "displayPrice": "6.00",
      "familyShareable": false,
      "internalID": "support_coffee",
      "localizations": [
        {
          "description": "请我喝杯咖啡",
          "displayName": "咖啡",
          "locale": "zh_CN"
        },
        {
          "description": "Buy me a coffee",
          "displayName": "Coffee",
          "locale": "en_US"
        }
      ],
      "productID": "com.zanderwang.EasySwiftUI.supportCoffee",
      "referenceName": "Support Coffee",
      "type": "Consumable"
    },
    {
      "displayPrice": "18.00",
      "familyShareable": false,
      "internalID": "support_meal",
      "localizations": [
        {
          "description": "请我吃顿饭",
          "displayName": "午餐",
          "locale": "zh_CN"
        },
        {
          "description": "Buy me a meal",
          "displayName": "Meal",
          "locale": "en_US"
        }
      ],
      "productID": "com.zanderwang.EasySwiftUI.supportMeal",
      "referenceName": "Support Meal",
      "type": "Consumable"
    }
  ],
  "settings": {
    "_applicationInternalID": "123456789",
    "_developerTeamID": "XXXXXXXXXX"
  },
  "version": {
    "major": 3,
    "minor": 0
  }
}
```

### 3.3 StoreService

```swift
// Features/Store/Services/StoreService.swift
import StoreKit

@Observable
final class StoreService {
    private(set) var products: [Product] = []
    private(set) var purchasedProductIDs: Set<String> = []
    private(set) var isLoading = false
    
    static let productIDs = [
        "com.zanderwang.EasySwiftUI.supportCoffee",
        "com.zanderwang.EasySwiftUI.supportMeal"
    ]
    
    private var updateListenerTask: Task<Void, Error>?
    
    init() {
        // 监听交易更新
        updateListenerTask = listenForTransactions()
    }
    
    deinit {
        updateListenerTask?.cancel()
    }
    
    // MARK: - Load Products
    
    func loadProducts() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            products = try await Product.products(for: Self.productIDs)
                .sorted { $0.price < $1.price }
        } catch {
            print("Failed to load products: \(error)")
        }
    }
    
    // MARK: - Purchase
    
    func purchase(_ product: Product) async throws -> Transaction? {
        let result = try await product.purchase()
        
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await transaction.finish()
            return transaction
            
        case .userCancelled:
            return nil
            
        case .pending:
            return nil
            
        @unknown default:
            return nil
        }
    }
    
    // MARK: - Verification
    
    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let safe):
            return safe
        }
    }
    
    // MARK: - Transaction Listener
    
    private func listenForTransactions() -> Task<Void, Error> {
        Task.detached {
            for await result in Transaction.updates {
                do {
                    let transaction = try self.checkVerified(result)
                    await transaction.finish()
                } catch {
                    print("Transaction failed verification: \(error)")
                }
            }
        }
    }
}
```

### 3.4 StoreViewModel

```swift
// Features/Store/ViewModels/StoreViewModel.swift
import StoreKit

@Observable
final class StoreViewModel {
    private let storeService = StoreService()
    
    var products: [Product] { storeService.products }
    var isLoading: Bool { storeService.isLoading }
    
    private(set) var purchaseState: PurchaseState = .idle
    
    enum PurchaseState {
        case idle
        case purchasing
        case success(Product)
        case failed(Error)
    }
    
    func loadProducts() async {
        await storeService.loadProducts()
    }
    
    func purchase(_ product: Product) async {
        purchaseState = .purchasing
        
        do {
            if let _ = try await storeService.purchase(product) {
                purchaseState = .success(product)
            } else {
                purchaseState = .idle
            }
        } catch {
            purchaseState = .failed(error)
        }
    }
}
```

### 3.5 DonationView

```swift
// Features/Store/Views/DonationView.swift
import SwiftUI
import StoreKit

struct DonationView: View {
    @State private var viewModel = StoreViewModel()
    @State private var showThankYou = false
    
    var body: some View {
        List {
            Section {
                Text("如果您喜欢这个应用，可以请我喝杯咖啡来支持开发。您的支持是我持续改进的动力！")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            Section("选择金额") {
                if viewModel.isLoading {
                    ProgressView()
                } else {
                    ForEach(viewModel.products) { product in
                        ProductButton(product: product) {
                            Task {
                                await viewModel.purchase(product)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("支持开发者")
        .task {
            await viewModel.loadProducts()
        }
        .onChange(of: viewModel.purchaseState) { _, newState in
            if case .success = newState {
                showThankYou = true
            }
        }
        .alert("感谢您的支持！", isPresented: $showThankYou) {
            Button("好的") {}
        } message: {
            Text("您的支持是我持续改进的动力 ❤️")
        }
    }
}

struct ProductButton: View {
    let product: Product
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading) {
                    Text(product.displayName)
                        .font(.headline)
                    Text(product.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                Text(product.displayPrice)
                    .font(.headline)
                    .foregroundStyle(.blue)
            }
        }
        .buttonStyle(.plain)
    }
}
```

### 3.6 在 SettingView 中集成

```swift
// 在 SettingView 中添加捐赠入口
Section("支持") {
    NavigationLink {
        DonationView()
    } label: {
        HStack {
            Text("支持开发者")
            Spacer()
            Text("请我喝咖啡")
                .foregroundStyle(.secondary)
        }
    }
}
```

---

## 4. 测试配置

### 4.1 StoreKit 测试

1. 创建 `Products.storekit` 文件
2. 在 Scheme 中选择该文件作为 StoreKit Configuration
3. 运行时使用沙盒环境测试

### 4.2 沙盒测试账户

1. App Store Connect → 用户和访问 → 沙盒
2. 创建测试账户
3. 在设备上登录沙盒账户测试

---

## 5. 注意事项

### 5.1 交易处理
- 始终验证交易
- 及时调用 `transaction.finish()`
- 监听 `Transaction.updates` 处理未完成交易

### 5.2 错误处理
- 用户取消不应显示错误
- 网络错误应重试
- 验证失败需要特殊处理

### 5.3 App Store Connect 配置
- 产品 ID 必须唯一
- 消耗型产品用于打赏
- 需要提交审核

---

## 6. 参考文件

- `temp_easy_ref/StoreHelper.swift`
- Apple StoreKit 2 文档
