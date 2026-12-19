//
//  StatusView.swift
//

import SwiftUI

struct StatusView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        PTScreen(title: "Trạng thái", subtitle: "Đường truy cập container & tình trạng game") {
            deviceCard
            gameCard
            accessCard
            actionCard
            if let banner = model.banner {
                bannerCard(banner)
            }
        }
    }

    // MARK: - device

    private var deviceCard: some View {
        PTCard {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    PTSectionTitle(text: "Thiết bị")
                    Spacer()
                    if ExploitPolicy.isVendorSupported(model.device) {
                        PTBadge(text: "3105 khả dụng", color: PT.ok)
                    } else {
                        PTBadge(text: "3105 ngoài phạm vi", color: PT.warn)
                    }
                }
                PTDivider()
                PTKeyValueGrid(items: [
                    ("Model", model.device.machine, PT.text),
                    ("SoC", model.device.socFamily, PT.text),
                    ("iOS", model.device.os, PT.text),
                    ("Build", model.device.build, PT.dim)
                ])
                if !ExploitPolicy.isVendorSupported(model.device) {
                    Text(ExploitPolicy.reason(model.device))
                        .font(ptText(11.5, .medium))
                        .foregroundColor(PT.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - games

    private var gameCard: some View {
        PTCard {
            VStack(alignment: .leading, spacing: 10) {
                PTSectionTitle(text: "Game", trailing: "chọn một")
                PTDivider()
                ForEach(GameTarget.all) { target in
                    gameRow(target)
                    if target.id != GameTarget.all.last?.id {
                        Rectangle().fill(PT.stroke).frame(height: 1)
                    }
                }
            }
        }
    }

    private func gameRow(_ target: GameTarget) -> some View {
        let app = model.installed[target.id]
        let selected = model.selectedBundleID == target.id
        return Button(action: { model.select(bundleID: target.id) }) {
            HStack(spacing: 11) {
                Text(target.badge)
                    .font(ptMono(10, .black))
                    .foregroundColor(selected ? PT.bg : target.tint)
                    .frame(width: 30, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(selected ? target.tint : target.tint.opacity(0.14))
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(target.name)
                        .font(ptText(14, .semibold))
                        .foregroundColor(PT.text)
                    Text(app?.installed == true ? app?.versionLabel ?? "" : "chưa cài")
                        .font(ptMono(10.5, .regular))
                        .foregroundColor(app?.installed == true ? PT.dim : PT.faint)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(PT.accent2)
                        .font(.system(size: 15))
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - access

    private var accessCard: some View {
        PTCard {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    PTSectionTitle(text: "Truy cập")
                    Spacer()
                    if let access = model.access {
                        PTBadge(text: access.ok ? "đang mở" : "đóng",
                                color: access.ok ? PT.ok : PT.danger)
                    } else {
                        PTBadge(text: "chưa thử", color: PT.faint)
                    }
                }
                PTDivider()
                if let access = model.access, access.ok {
                    PTRow(label: "Backend", value: access.backend.title, mono: true, tint: PT.accent2)
                    PTRow(label: "Cách mở", value: access.source, mono: true, tint: PT.dim)
                    if let root = model.containerRoot {
                        PTRow(label: "Container", value: root, mono: true, tint: PT.text, wrap: true)
                    }
                    if let hit = model.assetIndexer {
                        PTRow(label: "Bảng xương", value: (hit.path as NSString).lastPathComponent,
                              mono: true, tint: PT.text)
                        PTRow(label: "Kích thước",
                              value: ByteCountFormatter.string(fromByteCount: Int64(hit.size), countStyle: .file),
                              mono: true, tint: PT.dim)
                        PTRow(label: "Vùng", value: hit.area, mono: true, tint: PT.dim)
                    }
                    PTRow(label: "Patch", value: model.patchStateLabel,
                          mono: true, tint: model.appliedPatchID == nil ? PT.dim : PT.warn)
                } else if let access = model.access {
                    Text(access.note)
                        .font(ptText(12, .medium))
                        .foregroundColor(PT.danger)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Chưa kích hoạt. Bấm nút bên dưới để chạy chuỗi backend.")
                        .font(ptText(12, .medium))
                        .foregroundColor(PT.dim)
                }
            }
        }
    }

    // MARK: - actions

    private var actionCard: some View {
        VStack(spacing: 9) {
            PTButton(title: model.isBusy ? (model.busyLabel ?? "Đang chạy…") : "Kích hoạt truy cập",
                     systemImage: "bolt.fill",
                     style: .primary,
                     enabled: !model.isBusy) {
                model.activateAccess()
            }
            HStack(spacing: 9) {
                PTButton(title: "Làm mới", systemImage: "arrow.clockwise", style: .ghost) {
                    model.refreshDevice()
                    model.refreshInstalled()
                }
                PTButton(title: "Đặt lại", systemImage: "xmark", style: .ghost) {
                    model.resetAccess()
                }
            }
        }
    }

    private func bannerCard(_ text: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: "info.circle.fill")
                .foregroundColor(PT.accent2)
                .font(.system(size: 13))
            Text(text)
                .font(ptText(12, .medium))
                .foregroundColor(PT.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(PT.accent2.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(PT.accent2.opacity(0.22), lineWidth: 1)
        )
    }
}
