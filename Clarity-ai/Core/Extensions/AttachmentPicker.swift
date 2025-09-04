//
//  AttachmentPicker.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 13/10/25.
//


import SwiftUI
import PhotosUI

struct AttachmentPicker: View {
    @Binding var selectedAttachments: [URL]
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var showDocumentPicker = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    PhotosPicker(
                        selection: $selectedItems,
                        maxSelectionCount: 5 - selectedAttachments.count,
                        matching: .any(of: [.images, .videos])
                    ) {
                        AttachmentOptionCard(
                            icon: "photo.on.rectangle.angled",
                            title: "Photos & Videos",
                            subtitle: "Choose from gallery",
                            color: .blue
                        )
                    }
                    .onChange(of: selectedItems) { _, newItems in
                        Task {
                            await loadPhotos(newItems)
                        }
                    }
                    
                    Button {
                        showDocumentPicker = true
                    } label: {
                        AttachmentOptionCard(
                            icon: "doc.fill",
                            title: "Documents",
                            subtitle: "PDF, Word, etc.",
                            color: .orange
                        )
                    }
                    
                    Button {
                        // TODO: Implement camera
                    } label: {
                        AttachmentOptionCard(
                            icon: "camera.fill",
                            title: "Camera",
                            subtitle: "Take a photo",
                            color: .purple
                        )
                    }
                }
                .padding(16)
            }
            .navigationTitle("Add Attachment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .fileImporter(
                isPresented: $showDocumentPicker,
                allowedContentTypes: [.pdf, .plainText, .image],
                allowsMultipleSelection: true
            ) { result in
                handleDocumentSelection(result)
            }
        }
    }
    
    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self) {
                let tempURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)
                    .appendingPathExtension("jpg")
                try? data.write(to: tempURL)
                selectedAttachments.append(tempURL)
            }
        }
    }
    
    private func handleDocumentSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            selectedAttachments.append(contentsOf: urls.prefix(5 - selectedAttachments.count))
        case .failure(let error):
            print("Error selecting documents: \(error)")
        }
    }
}

struct AttachmentOptionCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.2))
                    .frame(width: 60, height: 60)
                
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
