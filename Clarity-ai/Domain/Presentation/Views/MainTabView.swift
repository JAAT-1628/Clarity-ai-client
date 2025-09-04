//
//  MainTabView.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 13/09/25.
//

import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0
    @EnvironmentObject private var vm: AuthViewModel
    @State private var searchText = ""
    
    var body: some View {
        Group {
            if vm.isAuthenticated {
                TabView(selection: $selectedTab) {
                    Tab("", image: "house", value: 0) {
                        HomeView(selectedTab: $selectedTab)
                    }
                    
                    Tab("", image: "chat", value: 1) {
                        ChatView()
                    }
                    
                    Tab("", image: "profile", value: 2) {
                       ProfileView()
                    }
                    
                    Tab("", systemImage: "magnifyingglass", value: 3, role: .search) {
                        NavigationStack {
                            SearchView(searchText: $searchText)
                        } 
                        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic), prompt: Text("Search analyses"))
                        .autocorrectionDisabled()
                    }
                }
                .tint(.orange)
            } else {
                LoginView(viewModel: vm)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: vm.isAuthenticated)
    }
}

#Preview {
    MainTabView()
        .environmentObject(AuthViewModel())
}

