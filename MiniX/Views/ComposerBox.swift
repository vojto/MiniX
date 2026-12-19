import SwiftUI
import UniformTypeIdentifiers

/*
 * The small rounded text box used for both replies and new posts, so both look and act the same.
 * Shows a caption ("Replying as @vojto"), a 280-character counter and the send button.
 * ⌘↩ sends. While sending, the button is disabled and a spinner shows. On success the text
 * and images clear and onSent runs; if X refuses, everything stays and the error is shown.
 *
 * Images (up to 4): drag them onto the box, or paste with ⌘V while typing. They show as
 * thumbnails above the caption. They're not part of the saved draft.
 */

struct ComposerBox: View {
    @Binding var text: String
    let placeholder: String
    let caption: String
    let buttonTitle: String
    let onSend: (String, [PostImage]) async throws -> Void
    var onSent: () -> Void = {}

    @State private var images: [PostImage] = []
    @State private var isSending = false
    @State private var isDropTargeted = false
    @State private var problem: Problem?
    @State private var pasteMonitor: Any?
    @FocusState private var isEditorFocused: Bool

    private struct Problem {
        let title: String
        let message: String
    }

    static let characterLimit = 280

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var remaining: Int { Self.characterLimit - text.count }
    private var isSendDisabled: Bool { (trimmed.isEmpty && images.isEmpty) || remaining < 0 || isSending }

    private var counterColor: Color {
        if remaining < 0 { return .red }
        if remaining <= 20 { return .orange }
        return .secondary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextEditor(text: $text)
                .focused($isEditorFocused)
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
            if !images.isEmpty {
                AttachedImagesRow(images: images, onRemove: removeImage)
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
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(isDropTargeted ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator), lineWidth: isDropTargeted ? 2 : 1))
        .onDrop(of: [.image, .fileURL], isTargeted: $isDropTargeted) { providers in
            providers.forEach(loadDropped)
            return true
        }
        .padding(16)
        .onAppear(perform: startWatchingPaste)
        .onDisappear(perform: close)
        .alert(problem?.title ?? "", isPresented: .constant(problem != nil)) {
            Button("OK") { problem = nil }
        } message: {
            Text(problem?.message ?? "")
        }
    }

    // MARK: Images

    /// Adds an image from dropped or pasted bytes. Turning it into an upload-ready file can
    /// take a moment for big photos, so it happens off the main thread.
    private func attach(_ data: Data, from source: String) {
        Task {
            do {
                let image = try await Task.detached { try PostImage(data: data) }.value
                guard images.count < PostImage.maxCount else {
                    problem = Problem(title: "Too many images", message: "X allows up to \(PostImage.maxCount) images in one post.")
                    return
                }
                images.append(image)
                Log.info("ui", "Attached an image (\(source)), \(image.data.count / 1024) KB, \(images.count) attached")
            } catch {
                Log.error("ui", "Couldn't attach an image (\(source), \(data.count / 1024) KB): \(error.localizedDescription)")
                problem = Problem(title: "Couldn't add the image", message: error.localizedDescription)
            }
        }
    }

    /// Image data from a browser or Photos, or an image file from Finder.
    private func loadDropped(_ provider: NSItemProvider) {
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            _ = provider.loadDataRepresentation(for: .image) { data, _ in
                if let data { Task { @MainActor in attach(data, from: "drop") } }
            }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            _ = provider.loadDataRepresentation(for: .fileURL) { data, _ in
                guard let data, let url = URL(dataRepresentation: data, relativeTo: nil),
                      let contents = try? Data(contentsOf: url) else {
                    Log.error("ui", "Couldn't read a dropped file")
                    return
                }
                Task { @MainActor in attach(contents, from: "file drop") }
            }
        }
    }

    /// The text box only pastes text, so ⌘V with an image on the clipboard is caught here first.
    /// The image gets attached; any real text on the clipboard still goes on to the text box.
    private func startWatchingPaste() {
        #if os(macOS)
        pasteMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard isEditorFocused,
                  event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
                  event.charactersIgnoringModifiers == "v",
                  let data = ImagePaste.imageData() else { return event }
            attach(data, from: "paste")
            return ImagePaste.hasText() ? event : nil
        }
        #endif
    }

    private func removeImage(_ id: PostImage.ID) {
        images.removeAll { $0.id == id }
        Log.info("ui", "Removed an attached image, \(images.count) left")
    }

    /// Images aren't saved with the draft, so leaving the composer (another thread, New Post,
    /// closing the window) drops them. Logged so a post that went out without them can be explained.
    private func close() {
        if !images.isEmpty {
            Log.info("ui", "Composer closed, dropped \(images.count) unsent image(s)")
        }
        stopWatchingPaste()
    }

    private func stopWatchingPaste() {
        #if os(macOS)
        if let pasteMonitor { NSEvent.removeMonitor(pasteMonitor) }
        pasteMonitor = nil
        #endif
    }

    private func send() {
        let message = trimmed
        let attached = images
        isSending = true
        Task {
            do {
                try await onSend(message, attached)
                text = ""
                images = []
                onSent()
            } catch {
                Log.error("ui", "\(buttonTitle) failed: \(error.localizedDescription)")
                problem = Problem(title: "Couldn't send", message: error.localizedDescription)
            }
            isSending = false
        }
    }
}

#Preview {
    ComposerBox(text: .constant(""), placeholder: "Reply to @alicechen", caption: "Replying as @vojto", buttonTitle: "Reply", onSend: { _, _ in })
        .frame(width: 600)
}
