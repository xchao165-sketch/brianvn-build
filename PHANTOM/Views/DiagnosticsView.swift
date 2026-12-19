//
//  DiagnosticsView.swift
//

import SwiftUI

struct DiagnosticsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var expanded: Set<UUID> = []

    var body: some View {
        VStack(spacing: 10) {
            header
            controls
            ScrollView(showsIndicators: true) {
                LazyVStack(spacing: 8) {
                    if model.steps.isEmpty {
                        emptyCard
                    }
                    ForEach(model.steps) { step in
                        stepCard(step)
                    }
                }
                .padding(.bottom, 8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Chẩn đoán")
                    .font(ptText(24, .heavy))
                    .foregroundColor(PT.text)
                Text("chạy từng bước backend, in kết quả thô")
                    .font(ptText(11, .medium))
                    .foregroundColor(PT.faint)
            }
            Spacer()
            if model.diagnosticsRunning {
                PTBadge(text: "đang chạy", color: PT.warn)
            }
        }
        .padding(.top, 2)
    }

    private var controls: some View {
        VStack(spacing: 9) {
            PTButton(title: model.diagnosticsRunning ? "Đang chạy…" : "Chạy toàn bộ",
                     systemImage: "play.fill",
                     style: .primary,
                     enabled: !model.diagnosticsRunning) {
                model.runDiagnostics()
            }
            HStack(spacing: 9) {
                Toggle(isOn: $model.forceRunExploit) {
                    Text("Ép chạy exploit ngoài phạm vi")
                        .font(ptText(11.5, .medium))
                        .foregroundColor(PT.dim)
                }
                .toggleStyle(SwitchToggleStyle(tint: PT.warn))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 12).fill(PT.surface))

            if !model.steps.isEmpty {
                PTButton(title: "Xuất báo cáo chẩn đoán", systemImage: "square.and.arrow.up", style: .ghost) {
                    model.exportDiagnostics()
                }
            }
        }
    }

    private var emptyCard: some View {
        PTCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("Chưa chạy")
                    .font(ptText(13, .semibold))
                    .foregroundColor(PT.text)
                Text("Bấm \"Chạy toàn bộ\" để đi hết chuỗi: thiết bị → app đã cài → 3105 → hotd0g → container. Kết quả thô của vendor cũng được giữ lại.")
                    .font(ptText(11.5, .medium))
                    .foregroundColor(PT.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func stepCard(_ step: StepRecord) -> some View {
        let open = expanded.contains(step.id)
        return PTCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: {
                    if open { expanded.remove(step.id) } else { expanded.insert(step.id) }
                }) {
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: step.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(step.ok ? PT.ok : PT.danger)
                            .padding(.top, 1)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.title)
                                .font(ptMono(12, .semibold))
                                .foregroundColor(PT.text)
                                .multilineTextAlignment(.leading)
                            Text(step.detail)
                                .font(ptMono(10.5, .regular))
                                .foregroundColor(PT.dim)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        if !step.raw.isEmpty {
                            Image(systemName: open ? "chevron.up" : "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(PT.faint)
                                .padding(.top, 2)
                        }
                    }
                    .padding(12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())

                if open && !step.raw.isEmpty {
                    PTDivider()
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(step.raw)
                            .font(ptMono(9.5, .regular))
                            .foregroundColor(PT.faint)
                            .fixedSize(horizontal: true, vertical: true)
                            .padding(12)
                    }
                    .frame(maxHeight: 220)
                    .background(PT.surfaceHi)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
