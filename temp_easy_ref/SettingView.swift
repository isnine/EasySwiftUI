//
//  SettingView.swift
//  easy
//
//  Created by Zander Wang on 2021/1/3.
//  Copyright © 2021 Zander Wang. All rights reserved.
//

import StoreKit
import SwiftUI

struct SettingView: View {
    private struct ItemView: View {
        let item: SettingView.Model

        var body: some View {
            HStack {
                Text(item.title)
                Spacer()
                Text(item.body).foregroundColor(.gray)
            }.onTapGesture {
#if DEBUG
                if item.title == NSLocalizedString("help", comment: "Help button") {
                    DataBase.shared.reset()
                    logger.info("Reset")
                    return
                }
#endif
                if item.url?.absoluteString == "https://support_drinks" {
                    StoreHelper.buy(productId: "name.wxz.easy.supportDrinks")
                } else if item.url?.absoluteString == "https://itunes.apple.com/app/id1390326774" {
                    if let windowScene = UIApplication.shared.currentWindowScene {
                        SKStoreReviewController.requestReview(in: windowScene)
                    }
                } else if let url = item.url {
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
            }
        }
    }

    private struct Model: Identifiable {
        let id = UUID()
        let title: String
        let body: String
        let url: URL?
    }

    private let feedBackSection: [Model] = [
        Model(title: "Mail", body: "xiaozwan@outlook.com", url: URL(string: "mailto:xiaozwan@outlook.com")),
    ]

    private let otherSection: [Model] = [
        Model(
            title: NSLocalizedString("thanks", comment: "Donation section title"),
            body: NSLocalizedString("support_drinks", comment: "Support drinks button text"),
            url: URL(string: "https://support_drinks")
        ),
        Model(title: "Version", body: "\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "")(\(Bundle.main.infoDictionary?["CFBundleVersion"] ?? ""))", url: URL(string: "https://shimo.im/docs/7e4krzkhMeUenbRf")),
    ]

    private let donateSection: [Model] = [
        Model(
            title: NSLocalizedString("good_evaluate", comment: "Rate app button"),
            body: "",
            url: URL(string: "https://itunes.apple.com/app/id1390326774")
        ),
    ]

    var body: some View {
        Form {
            Section(header: Text(NSLocalizedString("Introduce", comment: "Feedback section header"))) {
                Text("简忆相册目前是一个为爱发电的项目，希望能为大家带来简洁且高效的相册体验。\n如果你有任何想法或者反馈bug，欢迎通过邮件反馈给我。\n如果您喜欢这个app，欢迎给我好评，您的好评对我非常重要。\n十分感谢")
                    .multilineTextAlignment(.leading)
                    .padding()
            }
            Section(header: Text(NSLocalizedString("反馈", comment: "Feedback section header"))) {
                ForEach(feedBackSection) { item in
                    ItemView(item: item)
                }
            }
            Section(header: Text(NSLocalizedString("评价", comment: "Donation section header"))) {
                ForEach(donateSection) { item in
                    ItemView(item: item)
                }
            }
            Section(header: Text(NSLocalizedString("其他", comment: "Other section header"))) {
                ForEach(otherSection) { item in
                    ItemView(item: item)
                }
            }
        }
    }
}

struct SettingView_Previews: PreviewProvider {
    static var previews: some View {
        SettingView()
    }
}

extension UIApplication {
    var currentWindowScene: UIWindowScene? {
        return connectedScenes.first as? UIWindowScene
    }
}
