//
//  Clarity_aiApp.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 04/09/25.
//

import SwiftUI

@main
struct Clarity_aiApp: App {
    var body: some Scene {
        WindowGroup {
            AuthContainerView()
                .onOpenURL { url in
                    handlePaymentURL(url)
                }
        }
    }
    func handlePaymentURL(_ url: URL) {
        if url.scheme == "clarityai" && url.host == "payment" {
            let success = url.absoluteString.contains("/success")
            
            DispatchQueue.main.async {
                NotificationCenter.default.post(
                    name: NSNotification.Name("PaymentCompleted"),
                    object: success
                )
            }
        }
    }
}
