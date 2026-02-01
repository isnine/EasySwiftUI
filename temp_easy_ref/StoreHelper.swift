//
//  StoreHelper.swift
//  HutHelper
//
//  Created by Zander Wang on 2018/12/18.
//  Copyright © 2018 Zander Wang. All rights reserved.
//

import Foundation
import StoreKit
import SwiftMessages

public enum StoreError: Error {
    case failedVerification
}

class StoreHelper {
    static func buy(productId: String) {
        NoticeHelper.showNotice(
            NSLocalizedString("正在加载中", comment: "Loading message"),
            NSLocalizedString("感谢您的支持", comment: "Support thanks message"),
            theme: .success,
            duration: .seconds(seconds: 3)
        )
        Task {
            if let product = try await Product.products(for: [productId]).first {
                try await purchase(product)
            }
        }
    }

    static func handleError(_ error: SKError) {
        switch error.code {
        case .unknown:
            NoticeHelper.showError("Unknown error. Please contact support")
        case .clientInvalid:
            NoticeHelper.showError("Not allowed to make the payment")
        case .paymentCancelled:
            break
        case .paymentInvalid:
            NoticeHelper.showError("The purchase identifier was invalid")
        case .paymentNotAllowed:
            NoticeHelper.showError("The device is not allowed to make the payment")
        case .storeProductNotAvailable:
            NoticeHelper.showError("The product is not available in the current storefront")
        case .cloudServicePermissionDenied:
            NoticeHelper.showError("Access to cloud service information is not allowed")
        case .cloudServiceNetworkConnectionFailed:
            NoticeHelper.showError("Could not connect to the network")
        case .cloudServiceRevoked:
            NoticeHelper.showError("User has revoked permission to use this cloud service")
        default:
            NoticeHelper.showError((error as NSError).localizedDescription)
        }
    }
}

private func purchase(_ product: Product) async throws -> Transaction? {
    let result = try await product.purchase()

    switch result {
    case .success(let verification):
        let transaction = try checkVerified(verification)

        DispatchQueue.ensureInMainThread {
            NoticeHelper.showNotice(
                NSLocalizedString("感谢", comment: "Thanks message") + product.displayName,
                NSLocalizedString("app将会变得更好", comment: "App improvement message"),
                theme: .success,
                duration: .seconds(seconds: 3)
            )
        }

        await transaction.finish()
        return transaction

    default:
        SwiftMessages.hideAll()
        return nil
    }
}

private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
    switch result {
    case .unverified:
        throw StoreError.failedVerification
    case .verified(let safe):
        return safe
    }
}
