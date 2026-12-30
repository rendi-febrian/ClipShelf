import AppKit
import Combine

@MainActor
final class ShareFlow: NSObject, ObservableObject, NSPopoverDelegate {
    enum Phase {
        case idle
        case confirming(ClipboardItem, ShareRetention)
        case uploading(UUID)
        case ready(SharedLink, copied: Bool)
        case checking(UUID)
        case detail(SharedLink)
        case confirmStop(SharedLink)
        case stopping
        case stopped
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var links: [SharedLink] = []
    private let pasteboard: NSPasteboard
    private let library: ShareLibrary
    private var storageAvailable = true

    init(pasteboard: NSPasteboard = .general, library: ShareLibrary = .local) {
        self.pasteboard = pasteboard
        self.library = library
        super.init()
        do {
            let saved = try library.load()
            links = saved.filter(\.active)
            if saved.count != links.count { try library.save(links) }
        } catch {
            storageAvailable = false
            phase = .failed("Daftar link tidak bisa dibaca. Periksa izin folder ClipShelf lalu buka ulang aplikasi.")
        }
    }

    var uploadingID: UUID? {
        if case .uploading(let id) = phase { return id }
        return nil
    }

    var busy: Bool {
        if case .stopping = phase { return true }
        return uploadingID != nil
    }

    func link(for item: ClipboardItem) -> SharedLink? {
        let publicID = SharedLink.publicID(item.text)
        return links.first { $0.itemID == item.id || $0.id == publicID }
    }

    func request(_ item: ClipboardItem, retention: ShareRetention) {
        guard !busy, item.text != nil || item.imageData != nil else { return }
        guard storageAvailable else {
            phase = .failed("Penyimpanan link belum tersedia. Periksa folder ClipShelf dan buka ulang aplikasi.")
            return
        }
        if let existing = link(for: item), existing.active {
            phase = .detail(existing)
        } else {
            phase = .confirming(item, retention)
        }
    }

    func popoverWillClose(_ notification: Notification) {
        if case .ready(_, copied: false) = phase { return }
        dismiss()
    }

    func dismiss() {
        guard !busy else { return }
        phase = .idle
    }

    private func copy(_ url: URL) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(url.absoluteString, forType: .string)
    }

    func copyLink(_ link: SharedLink) {
        guard !busy else { return }
        guard link.active else { phase = .detail(link); return }
        phase = .ready(link, copied: copy(link.url))
    }

    func detail(_ link: SharedLink) {
        guard !busy else { return }
        phase = .detail(link)
    }

    func lookup(_ item: ClipboardItem, copyAfter: Bool) {
        guard !busy, let id = SharedLink.publicID(item.text) else { return }
        let requestID = UUID()
        phase = .checking(requestID)
        let count = pasteboard.changeCount
        Task {
            do {
                let expiry = try await ClipShelfShareClient.expiry(id: id)
                guard case .checking(requestID) = phase else { return }
                let link = SharedLink(id: id, itemID: item.id, createdAt: item.copiedAt,
                                      expiresAt: expiry, token: nil)
                phase = copyAfter ? .ready(link, copied: count == pasteboard.changeCount && copy(link.url)) : .detail(link)
            } catch {
                guard case .checking(requestID) = phase else { return }
                phase = .failed(error.localizedDescription)
            }
        }
    }

    func askToStop() {
        guard case let .detail(link) = phase, link.token != nil else { return }
        phase = .confirmStop(link)
    }

    func stop() {
        guard case let .confirmStop(link) = phase else { return }
        phase = .stopping
        Task {
            do {
                try await ClipShelfShareClient.revoke(link)
            } catch {
                phase = .failed("Belum bisa memastikan link berhenti. Buka Detail dan coba lagi.")
                return
            }
            links.removeAll { $0.id == link.id }
            do {
                try library.save(links)
                phase = .stopped
            } catch {
                phase = .failed("Link berhenti di server. Daftar lokal belum bisa diperbarui.")
            }
        }
    }

    func confirm() {
        guard case let .confirming(item, retention) = phase else { return }
        let originalChangeCount = pasteboard.changeCount
        phase = .uploading(item.id)
        Task {
            do {
                // Check disk access before uploading anything.
                try library.save(links)
                let link: SharedLink
                if let text = item.text {
                    link = try await ClipShelfShareClient.createLink(for: text, retention: retention, itemID: item.id)
                } else if let image = item.imageData {
                    link = try await ClipShelfShareClient.createLink(for: image, retention: retention, itemID: item.id)
                } else {
                    phase = .idle
                    return
                }
                links.removeAll { !$0.active }
                links.insert(link, at: 0)
                do {
                    try library.save(links)
                } catch {
                    phase = .failed("Link aktif tapi kunci belum tersimpan. Buka Detail dan hentikan berbagi sebelum keluar.")
                    return
                }
                let copied = pasteboard.changeCount == originalChangeCount && copy(link.url)
                phase = .ready(link, copied: copied)
            } catch {
                phase = .failed((error as? LocalizedError)?.errorDescription ?? "Terjadi kesalahan. Coba lagi nanti.")
            }
        }
    }
}
