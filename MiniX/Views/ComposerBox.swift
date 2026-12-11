import SwiftUI

/*
 * The small rounded text box used for both replies and new posts, so both look and act the same.
 * Shows a caption ("Replying as @vojto"), a 280-character counter and the send button.
 * ⌘↩ sends. While sending, the button is disabled and a spinner shows. On success the text
 * clears and onSent runs; if X refuses, the text stays and the error is shown.
 */

struct ComposerBox: View {
    @Binding var text: String
    let placeholder: String
    let caption: String
    let buttonTitle: String
    let onSend: (String) async throws -> Void
    var onSent: () -> Void = {}

    @State private var isSending = false
    @State private var errorMessage: String?

    static let characterLimit = 280

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var remaining: Int { Self.characterLimit - text.count }
    private var isSendDisabled: Bool { trimmed.isEmpty || remaining < 0 || isSending }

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
                Button(buttonTitle, action: send)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(isSendDisabled)
            }
        }
        .padding(12)
        .background(.background, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator))
        .padding(16)
        .alert("Couldn't send", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func send() {
        let message = trimmed
        isSending = true
        Task {
            do {
                try await onSend(message)
                text = ""
                onSent()
            } catch {
                Log.error("ui", "\(buttonTitle) failed: \(error.localizedDescription)")
                errorMessage = error.localizedDescription
            }
            isSending = false
        }
    }
}

#Preview {
    ComposerBox(text: .constant(""), placeholder: "Reply to @alicechen", caption: "Replying as @vojto", buttonTitle: "Reply", onSend: { _ in })
        .frame(width: 600)
}
