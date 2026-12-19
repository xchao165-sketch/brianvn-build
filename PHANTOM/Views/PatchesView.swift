//
//  PatchesView.swift
//

import SwiftUI

struct PatchesView: View {
    @EnvironmentObject private var model: AppModel

    private var supported: Bool { model.selectedBundleID == "com.garena.ffvn" }

    var body: some View {
        PTScreen(title: "Patch", subtitle: "Bảng xương nhân vật — ghi tại chỗ, luôn có bản sao lưu") {
            stateCard

            if supported {
                ForEach(PatchDef.all) { patch in
                    patchCard(patch)
                }
                restoreCard
            } else {
                emptyCard
            }
        }
    }

    // MARK: - state

    private var stateCard: some View {
        PTCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    PTSectionTitle(text: "Đang áp")
                    Spacer()
                    PTBadge(text: model.patchStateLabel,
                            color: model.appliedPatchID == nil ? PT.faint : PT.warn)
                }
                PTDivider()
                if let hit = model.assetIndexer {
                    PTRow(label: "File", value: (hit.path as NSString).lastPathComponent,
                          mono: true, tint: PT.text, wrap: true)
                    PTRow(label: "Game", value: model.selectedTarget.name, mono: true, tint: PT.dim)
                } else {
                    Text("Chưa resolve được file game — vào tab Trạng thái bật truy cập trước.")
                        .font(ptText(12, .medium))
                        .foregroundColor(PT.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - patch card

    private func patchCard(_ patch: PatchDef) -> some View {
        let applied = model.appliedPatchID == patch.id
        return PTCard(padding: 0) {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(applied ? PT.warn : riskColor(patch.risk))
                    .frame(width: 3)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(patch.title)
                            .font(ptMono(15, .bold))
                            .tracking(1.2)
                            .foregroundColor(PT.text)
                        PTBadge(text: patch.risk.rawValue,
                                color: riskColor(patch.risk), filled: false)
                        Spacer()
                        if applied {
                            PTBadge(text: "đang áp", color: PT.warn, filled: true)
                        }
                    }
                    Text(patch.note)
                        .font(ptText(12, .medium))
                        .foregroundColor(PT.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 12) {
                        Text("\(patch.sizeLabel)")
                            .font(ptMono(10.5, .medium))
                            .foregroundColor(PT.faint)
                        Text("sha \(patch.shortSha)…")
                            .font(ptMono(10.5, .medium))
                            .foregroundColor(PT.faint)
                        Spacer()
                        PTButton(title: applied ? "Áp lại" : "Áp",
                                 systemImage: "arrow.down.doc",
                                 style: .ghost,
                                 enabled: !model.isBusy && model.assetIndexer != nil) {
                            model.apply(patch: patch)
                        }
                        .frame(width: 96)
                    }
                }
                .padding(13)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func riskColor(_ risk: PatchDef.RiskLevel) -> Color {
        switch risk {
        case .control: return PT.accent2
        case .medium: return PT.accent
        case .high: return PT.danger
        }
    }

    // MARK: - restore

    private var restoreCard: some View {
        VStack(spacing: 9) {
            PTButton(title: "Khôi phục bản gốc",
                     systemImage: "arrow.uturn.backward",
                     style: .danger,
                     enabled: !model.isBusy && model.appliedPatchID != nil) {
                model.restore()
            }
            Text("Bản gốc được sao lưu một lần trước khi ghi đè và không bị thay đổi về sau.")
                .font(ptText(11, .medium))
                .foregroundColor(PT.faint)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - empty

    private var emptyCard: some View {
        PTCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Thiếu dữ liệu cho bản này")
                    .font(ptText(14, .semibold))
                    .foregroundColor(PT.warn)
                Text("Bộ patch hiện chỉ có cho Free Fire VN. Không nhét bundle của bản khác vào — phải lấy assetindexer.* của \(model.selectedTarget.name) rồi tạo patch riêng.")
                    .font(ptText(12, .medium))
                    .foregroundColor(PT.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
