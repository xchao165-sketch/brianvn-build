//
//  FilesView.swift
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct FilesView: View {
    @EnvironmentObject private var model: AppModel

    @State private var path: String = ""
    @State private var entries: [FileEntry] = []
    @State private var loadError: String?
    @State private var pendingDelete: FileEntry?
    @State private var showPicker = false
    @State private var info: String?

    private var browsingOwnContainer: Bool {
        model.containerRoot == nil
    }

    private var rootPath: String {
        if let root = model.containerRoot {
            return (root as NSString).appendingPathComponent("Documents")
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.path ?? "/"
    }

    var body: some View {
        PTScreen(title: "Tệp", subtitle: browsingOwnContainer
                 ? "Đang duyệt container của chính app (chưa mở được game)"
                 : "Duyệt container game") {
            pathCard
            if let loadError = loadError {
                errorCard(loadError)
            }
            listCard
            actionCard
        }
        .sheet(isPresented: $showPicker) {
            DocumentPicker { urls in
                showPicker = false
                handleImport(urls)
            }
        }
        .alert(item: $pendingDelete) { entry in
            Alert(title: Text("Xoá \(entry.name)?"),
                  message: Text("Thao tác không khôi phục được."),
                  primaryButton: .destructive(Text("Xoá")) { performDelete(entry) },
                  secondaryButton: .cancel(Text("Huỷ")))
        }
        .onAppear {
            if path.isEmpty { path = rootPath }
            reload()
        }
        .onChange(of: model.containerRoot) { _ in
            path = rootPath
            entries = []
            reload()
        }
    }

    // MARK: - path bar

    private var pathCard: some View {
        PTCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill")
                        .foregroundColor(PT.accent2)
                        .font(.system(size: 12))
                    Text(path)
                        .font(ptMono(11, .medium))
                        .foregroundColor(PT.text)
                        .lineLimit(2)
                        .truncationMode(.head)
                    Spacer(minLength: 0)
                }
                Text("\(entries.count) mục · trống \(FileBrowser.freeSpaceLabel(for: path))")
                    .font(ptMono(10, .medium))
                    .foregroundColor(PT.faint)
            }
        }
    }

    private func errorCard(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(PT.danger)
            Text(text)
                .font(ptText(11.5, .medium))
                .foregroundColor(PT.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(PT.danger.opacity(0.12)))
    }

    // MARK: - list

    private var listCard: some View {
        PTCard(padding: 0) {
            VStack(spacing: 0) {
                if entries.isEmpty {
                    Text("Thư mục rỗng")
                        .font(ptText(12, .medium))
                        .foregroundColor(PT.faint)
                        .padding(.vertical, 22)
                } else {
                    ForEach(entries) { entry in
                        row(entry)
                        if entry.id != entries.last?.id {
                            Rectangle().fill(PT.stroke).frame(height: 1).padding(.leading, 13)
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func row(_ entry: FileEntry) -> some View {
        Button(action: {
            if entry.isDir {
                path = entry.path
                reload()
            } else {
                info = "\(entry.name) · \(entry.sizeLabel) · \(entry.dateLabel)"
            }
        }) {
            HStack(spacing: 10) {
                Image(systemName: entry.isDir ? "folder" : "doc")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(entry.isDir ? PT.accent2 : PT.faint)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name)
                        .font(ptText(12.5, .medium))
                        .foregroundColor(PT.text)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(entry.isDir ? entry.dateLabel : "\(entry.sizeLabel) · \(entry.dateLabel)")
                        .font(ptMono(9.5, .regular))
                        .foregroundColor(PT.faint)
                }
                Spacer(minLength: 0)
                if entry.isDir {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(PT.faint)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .contextMenu {
            Button(action: { pendingDelete = entry }) {
                Label("Xoá", systemImage: "trash")
            }
        }
    }

    // MARK: - actions

    private var actionCard: some View {
        VStack(spacing: 9) {
            HStack(spacing: 9) {
                PTButton(title: "Nhập file", systemImage: "square.and.arrow.down", style: .primary) {
                    showPicker = true
                }
                PTButton(title: "Lên", systemImage: "arrow.up", style: .ghost) {
                    goUp()
                }
            }
            HStack(spacing: 9) {
                PTButton(title: "Về gốc", systemImage: "house", style: .ghost) {
                    path = rootPath
                    reload()
                }
                PTButton(title: "Tới bundle", systemImage: "target", style: .ghost) {
                    jumpToAssetIndexer()
                }
            }
            if let info = info {
                Text(info)
                    .font(ptMono(10.5, .medium))
                    .foregroundColor(PT.dim)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - ops

    private func reload() {
        do {
            entries = try FileBrowser.list(path)
            loadError = nil
        } catch {
            entries = []
            loadError = error.localizedDescription
        }
    }

    private func goUp() {
        let parent = (path as NSString).deletingLastPathComponent
        if parent.count > 1 {
            path = parent
            reload()
        }
    }

    private func jumpToAssetIndexer() {
        guard let hit = model.assetIndexer else {
            loadError = "chưa có assetindexer để nhảy tới"
            return
        }
        path = (hit.path as NSString).deletingLastPathComponent
        reload()
        info = (hit.path as NSString).lastPathComponent
    }

    private func performDelete(_ entry: FileEntry) {
        do {
            try FileBrowser.delete(entry.path)
            reload()
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func handleImport(_ urls: [URL]) {
        guard let url = urls.first else { return }
        do {
            let dest = try FileBrowser.importFile(from: url, into: path)
            info = "đã nhập → \((dest as NSString).lastPathComponent)"
            reload()
        } catch {
            loadError = error.localizedDescription
        }
    }
}

// MARK: - document picker

struct DocumentPicker: UIViewControllerRepresentable {
    var onPick: ([URL]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: ([URL]) -> Void
        init(onPick: @escaping ([URL]) -> Void) { self.onPick = onPick }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {}
    }
}
