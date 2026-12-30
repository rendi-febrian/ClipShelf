import Foundation

enum ShareRetention: String, CaseIterable, Identifiable {
    case oneDay = "1d"
    case sevenDays = "7d"
    case thirtyDays = "30d"
    case never

    var id: String { rawValue }

    var title: String {
        switch self {
        case .oneDay: return "1 hari"
        case .sevenDays: return "7 hari"
        case .thirtyDays: return "30 hari"
        case .never: return "Tanpa batas"
        }
    }

    var confirmationDuration: String {
        self == .never ? "tanpa kedaluwarsa" : "selama \(title)"
    }

    var successDescription: String {
        self == .never ? "Link ini tidak akan kedaluwarsa." : "Link ini berlaku selama \(title)."
    }
}

enum ClipShelfShareClient {
    static let host = "clip.akali.id"
    static let website = URL(string: "https://\(host)")!
    private static let endpoint = website.appending(path: "api/v1/shares")
    private static let maxImageBytes = 4_000_000

    static func createLink(for text: String, retention: ShareRetention, itemID: UUID) async throws -> SharedLink {
        try await createLink(
            with: CreateShareRequest(text: text, imageBase64: nil, expiresIn: retention.rawValue),
            isImage: false, itemID: itemID
        )
    }

    static func createLink(for imageData: Data, retention: ShareRetention, itemID: UUID) async throws -> SharedLink {
        guard imageData.count <= maxImageBytes else { throw ShareError.imageTooLarge }
        return try await createLink(
            with: CreateShareRequest(
                text: nil,
                imageBase64: imageData.base64EncodedString(),
                expiresIn: retention.rawValue
            ),
            isImage: true, itemID: itemID
        )
    }

    private static func createLink(with payload: CreateShareRequest, isImage: Bool, itemID: UUID) async throws -> SharedLink {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("1", forHTTPHeaderField: "X-ClipShelf-Manage")
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ShareError.unavailable
        }

        guard let response = response as? HTTPURLResponse else {
            throw ShareError.invalidResponse
        }
        guard response.statusCode == 201 else {
            if response.statusCode == 413 {
                throw isImage ? ShareError.imageTooLarge : ShareError.textTooLarge
            }
            if response.statusCode == 429 {
                throw ShareError.rateLimited
            }
            throw ShareError.requestRejected(response.statusCode)
        }

        guard let share = try? JSONDecoder().decode(CreateShareResponse.self, from: data),
              SharedLink.publicID(share.url) == share.id, SharedLink.valid(share.revoke_token),
              share.revoke_token != share.id, let created = try date(share.created_at) else { throw ShareError.invalidResponse }
        let expiry = try date(share.expires_at)
        guard (payload.expiresIn == "never") == (expiry == nil) else { throw ShareError.invalidResponse }
        return SharedLink(id: share.id, itemID: itemID, createdAt: created,
                          expiresAt: expiry, token: share.revoke_token)
    }

    private static let session = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)

    private static func date(_ string: String?) throws -> Date? {
        guard let string else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let value = formatter.date(from: string) ?? ISO8601DateFormatter().date(from: string) else {
            throw ShareError.invalidResponse
        }
        return value
    }

    static func expiry(id: String) async throws -> Date? {
        guard SharedLink.valid(id) else { throw ShareError.invalidResponse }
        let request = URLRequest(url: endpoint.appending(path: id), timeoutInterval: 12)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ShareError.invalidResponse }
        if http.statusCode == 404 { throw ShareError.inactive }
        guard http.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let expiry = json["expires_at"] else { throw ShareError.invalidResponse }
        if expiry is NSNull { return nil }
        guard let string = expiry as? String else { throw ShareError.invalidResponse }
        return try date(string)
    }

    static func revoke(_ link: SharedLink) async throws {
        guard let token = link.token, SharedLink.valid(token), SharedLink.valid(link.id) else {
            throw ShareError.invalidResponse
        }
        var request = URLRequest(url: endpoint.appending(path: link.id), timeoutInterval: 15)
        request.httpMethod = "DELETE"
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        let (_, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode
        if status == 204 { return }
        // The server deliberately does not distinguish invalid proof from a missing share.
        if status == 404 {
            do { _ = try await expiry(id: link.id) }
            catch ShareError.inactive { return }
        }
        throw ShareError.unavailable
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

private struct CreateShareRequest: Encodable {
    let text: String?
    let imageBase64: String?
    let expiresIn: String

    enum CodingKeys: String, CodingKey {
        case text
        case imageBase64 = "image_base64"
        case expiresIn = "expires_in"
    }
}

private struct CreateShareResponse: Decodable {
    let id: String
    let url: String
    let created_at: String
    let expires_at: String?
    let revoke_token: String
}

private enum ShareError: LocalizedError {
    case inactive
    case unavailable
    case invalidResponse
    case textTooLarge
    case imageTooLarge
    case rateLimited
    case requestRejected(Int)

    var errorDescription: String? {
        switch self {
        case .inactive: return "Link sudah kedaluwarsa atau berhenti dibagikan."
        case .unavailable:
            return "Tidak bisa terhubung ke layanan ClipShelf Share. Coba lagi nanti."
        case .invalidResponse:
            return "Layanan ClipShelf Share mengirim jawaban yang tidak dikenali."
        case .textTooLarge:
            return "Teks terlalu besar untuk dibagikan sebagai link."
        case .imageTooLarge:
            return "Gambar terlalu besar untuk dibagikan sebagai link."
        case .rateLimited:
            return "Terlalu banyak link dibuat dari jaringan ini. Coba lagi nanti."
        case .requestRejected(let statusCode):
            return "Layanan ClipShelf Share menolak permintaan (\(statusCode)). Coba lagi nanti."
        }
    }
}
