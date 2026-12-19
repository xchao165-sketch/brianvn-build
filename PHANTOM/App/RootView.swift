//
//  RootView.swift
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var tab: PTTab = .status

    enum PTTab: Int, CaseIterable {
        case status, patch, files, log, diag

        var title: String {
            switch self {
            case .status: return "Trạng thái"
            case .patch: return "Patch"
            case .files: return "Tệp"
            case .log: return "Nhật ký"
            case .diag: return "Chẩn đoán"
            }
        }

        var icon: String {
            switch self {
            case .status: return "dot.radiowaves.left.and.right"
            case .patch: return "square.stack.3d.up"
            case .files: return "folder"
            case .log: return "text.alignleft"
            case .diag: return "stethoscope"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            PT.backdrop

            VStack(spacing: 0) {
                topBar
                Divider().background(PT.stroke)
                content
            }
            .padding(.bottom, 58)

            tabBar
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    // MARK: - top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(PT.accentGradient)
                    .frame(width: 30, height: 30)
                Text("P")
                    .font(ptMono(15, .black))
                    .foregroundColor(PT.bg)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("PHANTOM")
                    .font(ptMono(13, .black))
                    .tracking(2.2)
                    .foregroundColor(PT.text)
                Text("AIM · v1.0")
                    .font(ptMono(8.5, .medium))
                    .tracking(1.4)
                    .foregroundColor(PT.faint)
            }
            Spacer()
            if let access = model.access, access.ok {
                PTBadge(text: access.backend.title, color: PT.ok)
            } else if model.isBusy {
                PTBadge(text: "đang chạy", color: PT.warn)
            } else {
                PTBadge(text: "chưa mở", color: PT.faint)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    // MARK: - content

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .status: StatusView()
        case .patch: PatchesView()
        case .files: FilesView()
        case .log: LogView()
        case .diag: DiagnosticsView()
        }
    }

    // MARK: - tab bar

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(PTTab.allCases, id: \.rawValue) { item in
                Button(action: { tab = item }) {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .semibold))
                        Text(item.title)
                            .font(ptText(9.5, .semibold))
                    }
                    .foregroundColor(tab == item ? PT.accent2 : PT.faint)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.bottom, 2)
        .background(
            PT.surface
                .overlay(Rectangle().fill(PT.stroke).frame(height: 1), alignment: .top)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}
