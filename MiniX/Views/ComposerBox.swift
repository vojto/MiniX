import SwiftUI

/*
 * The small rounded text box used for both replies and new posts, so both look the same.
 * Shows a caption ("Replying as @vojto"), a 280-character counter and the send button.
 * ⌘↩ sends. The button stays disabled while the text is empty, too long, or being sent.
 */

struct ComposerBox: View {
    @Binding var text: String
    let placeholder: String
    let caption: String
    let buttonTitle: String
    var isSending = false
    let onSend: () -> Void

    static let characterLimit = 280

    private var remaining: Int { Self.characterLimit - text.count }
    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var isSendDisabled: Bool { isEmpty || remaining < 0 || isSending }

    private var counterColor: Color {
        if remaining < 0 { return .red }
        if remaining <= 20 { return .orange }
        return .secondary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextEditor(text: $text)
                .font(.body)
                .scrollContentBackground(.hidden)
                .frame(height: 64)
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                }
            HStack(spacing: 14) {
                Text("\(caption) · ⌘↩ to send")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if isSending {
                    ProgressView().controlSize(.small)
                }
                Text("\(remaining)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(counterColor)
                    .monospacedDigit()
                Button(buttonTitle, action: onSend)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(isSendDisabled)
            }
        }
        .padding(12)
        .background(.background, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator))
        .padding(16)
    }
}

#Preview {
    ComposerBox(text: .constant(""), placeholder: "Reply to @alicechen", caption: "Replying as @vojto", buttonTitle: "Reply", onSend: {})
        .frame(width: 600)
}
