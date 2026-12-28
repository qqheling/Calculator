import SwiftUI
import UIKit

// MARK: - 表单输入 / 结果行

/// 右对齐的数字输入行
struct NumberField: View {
    let title: String
    @Binding var text: String
    var unit: String? = nil
    var placeholder = "0"
    var keyboard: UIKeyboardType = .decimalPad

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            TextField(placeholder, text: $text)
                .keyboardType(keyboard)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(maxWidth: 200)
            if let unit {
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }
}

/// 结果行，长按可复制
struct ResultRow: View {
    let title: String
    let value: String
    var emphasized = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(emphasized ? .primary : .secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(emphasized ? .title3.weight(.semibold) : .body)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .contextMenu {
            Button {
                UIPasteboard.general.string = value
            } label: { Label("复制", systemImage: "doc.on.doc") }
        }
    }
}

// MARK: - 键盘

extension View {
    /// 数字键盘上方加一个「完成」按钮，并允许下滑收起键盘
    func keyboardDoneButton() -> some View {
        self
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { hideKeyboard() }
                }
            }
    }
}

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
