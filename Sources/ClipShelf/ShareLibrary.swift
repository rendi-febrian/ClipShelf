import Foundation

struct SharedLink: Codable, Identifiable, Equatable {
    let id: String
    let itemID: UUID
    let createdAt: Date
    let expiresAt: Date?
    let token: String?

    var url: URL { URL(string: "https://clip.akali.id/clip/share/" + id)! }
    var active: Bool { expiresAt.map { $0 > Date() } ?? true }
    var duration: String {
        guard let expiresAt else { return "Tanpa kedaluwarsa" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = "d MMM yyyy, HH:mm:ss z"
        return (active ? "Publik sampai " : "Berakhir ") + formatter.string(from: expiresAt)
    }

    static func valid(_ value: String) -> Bool {
        value.utf8.count == 32 && value.range(of: "^[a-zA-Z0-9_-]{32}$", options: .regularExpression) != nil
    }

    // Only exact ClipShelf URLs are recognized. No network request until Detail.
    static func publicID(_ value: String?) -> String? {
        guard let value else { return nil }
        for host in ["clip.akali.id", "clipshelf.ild.my.id"] {
            let prefix = "https://\(host)/clip/share/"
            if value.hasPrefix(prefix) {
                let suffix = String(value.dropFirst(prefix.count))
                if valid(suffix) { return suffix }
            }
        }
        return nil
    }
}

// Keep the capability separate from clipboard history so its 80-item limit
// cannot silently remove the only way to stop an active share.
struct ShareLibrary {
    let file: URL
    static let local = ShareLibrary(file: URL.applicationSupportDirectory
        .appending(path: "ClipShelf/shares.json"))

    func load() throws -> [SharedLink] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        let links = try JSONDecoder().decode([SharedLink].self, from: Data(contentsOf: file))
        guard links.allSatisfy({ SharedLink.valid($0.id) && $0.token.map(SharedLink.valid) == true }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return links
    }

    func save(_ links: [SharedLink]) throws {
        let dir = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let temp = dir.appending(path: UUID().uuidString)
        let data = try JSONEncoder().encode(links)
        guard FileManager.default.createFile(atPath: temp.path, contents: nil,
                                              attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        defer { try? FileManager.default.removeItem(at: temp) }
        try data.write(to: temp)
        guard rename(temp.path, file.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
    }
}
