import Combine
import AppKit

@MainActor
final class ShareFlow: NSObject, ObservableObject, NSPopoverDelegate {
    enum Phase {
        case idle
        case confirming(ClipboardItem, ShareRetention)
        case uploading(UUID)
        case ready(URL, ShareRetention, copied: Bool)
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle

    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
        super.init()
    }

    var uploadingID: UUID? {
        if case .uploading(let id) = phase { return id }
        return nil
    }

    func request(_ item: ClipboardItem, retention: ShareRetention) {
        guard uploadingID == nil, item.text != nil || item.imageData != nil else { return }
        phase = .confirming(item, retention)
    }

    func popoverWillClose(_ notification: Notification) {
        // Keep the manual fallback if the user copied something else during upload.
        if case .ready(_, _, copied: false) = phase { return }
        dismiss()
    }

    func dismiss() {
        // An upload already confirmed by the user may finish while the panel is closed.
        guard uploadingID == nil else { return }
        phase = .idle
    }

    private func copy(_ url: URL) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(url.absoluteString, forType: .string)
    }

    func copyLink() {
        guard case let .ready(url, retention, _) = phase else { return }
        phase = .ready(url, retention, copied: copy(url))
    }

    func confirm() {
        guard case let .confirming(item, retention) = phase else { return }
        let originalChangeCount = pasteboard.changeCount
        phase = .uploading(item.id)
        Task {
            do {
                let url: URL
                if let text = item.text {
                    url = try await ClipShelfShareClient.createLink(for: text, retention: retention)
                } else if let image = item.imageData {
                    url = try await ClipShelfShareClient.createLink(for: image, retention: retention)
                } else {
                    phase = .idle
                    return
                }
                let copied = pasteboard.changeCount == originalChangeCount && copy(url)
                phase = .ready(url, retention, copied: copied)
            } catch {
                phase = .failed((error as? LocalizedError)?.errorDescription ?? "Terjadi kesalahan. Coba lagi nanti.")
            }
        }
    }
}
