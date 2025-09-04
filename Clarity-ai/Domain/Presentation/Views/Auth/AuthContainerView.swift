//
//  AuthContainerView.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 13/09/25.
//

import SwiftUI

struct AuthContainerView: View {
    @StateObject private var viewModel = AuthViewModel()
    
    var body: some View {
        Group {
            if viewModel.isAuthenticated {
                MainTabView()
                    .environmentObject(viewModel)  
            } else {
                if viewModel.showLoginView {
                    LoginView(viewModel: viewModel)
                } else {
                    RegisterView(viewModel: viewModel)
                }
            }
        } 
        .animation(.easeInOut(duration: 0.5), value: viewModel.showLoginView)
        .animation(.easeInOut(duration: 0.5), value: viewModel.isAuthenticated)
    } 
}

#Preview {
    AuthContainerView() 
}

