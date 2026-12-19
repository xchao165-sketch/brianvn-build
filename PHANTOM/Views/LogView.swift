//
//  LogView.swift
//

import SwiftUI

struct LogView: View {
    @EnvironmentObject private var model: AppModel
    @State private var errorsOnly = false

    private var shown: [LogLine] {
        let all = model.log.lines
        if !errorsOnly { return all }
        return all.filter { $0.kind == .err || $0.kind == .warn }
    }

    var body: some View {
        VStack(spacing: 10) {
            header
            controls
            logBody
            actions
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Nhật ký")
                    .font(ptText(24, .heavy))
                    .foregroundColor(PT.text)
                Text("\(model.log.lines.count) dòng")
                    .font(ptMono(10.5, .medium))
                    .foregroundColor(PT.faint)
            }
            Spacer()
            PTBadge(text: errorsOnly ? "chỉ lỗi" : "tất cả",
                    color: errorsOnly ? PT.danger : PT.accent2)
        }
        .padding(.top, 2)
    }

    private var controls: some View {
        HStack(spacing: 10) {
            Toggle(isOn: $errorsOnly) {
                Text("Chỉ cảnh báo / lỗi")
                    .font(ptText(12, .medium))
                    .foregroundColor(PT.dim)
            }
            .toggleStyle(SwitchToggleStyle(tint: PT.danger))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 12).fill(PT.surface))
    }

    private var logBody: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: true) {
                LazyVStack(alignment: .leading, spacing: 3) {
                    if shown.isEmpty {
                        Text("Chưa có dòng nào")
                            .font(ptText(12, .medium))
                            .foregroundColor(PT.faint)
                            .padding(.top, 18)
                    }
                    ForEach(shown) { line in
                        lineView(line).id(line.id)
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(10)
            }
            .background(RoundedRectangle(cornerRadius: 16).fill(PT.surface))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(PT.stroke, lineWidth: 1))
            .onChange(of: model.log.lines.count) { _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
    }

    private func lineView(_ line: LogLine) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(line.kind.tag)
                .font(ptMono(10, .bold))
                .foregroundColor(color(line.kind))
                .frame(width: 10, alignment: .center)
            Text(line.text)
                .font(ptMono(10.5, .regular))
                .foregroundColor(line.kind == .raw ? PT.faint : PT.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func color(_ kind: LogKind) -> Color {
        switch kind {
        case .info: return PT.faint
        case .ok: return PT.ok
        case .warn: return PT.warn
        case .err: return PT.danger
        case .raw: return PT.faint
        }
    }

    private var actions: some View {
        HStack(spacing: 9) {
            PTButton(title: "Xuất nhật ký", systemImage: "square.and.arrow.up", style: .ghost) {
                model.exportLog()
            }
            PTButton(title: "Xoá", systemImage: "trash", style: .ghost) {
                model.log.clear()
            }
            .frame(width: 96)
        }
    }
}
