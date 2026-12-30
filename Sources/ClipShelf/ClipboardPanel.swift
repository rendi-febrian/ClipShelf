import AppKit
import SwiftUI

struct ClipboardPanel: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var shortcutManager: GlobalShortcutManager
    @ObservedObject var share: ShareFlow
    let onSelect: (ClipboardItem) -> Void

    @Environment(\.colorScheme) private var scheme

    private var dark: Bool { scheme == .dark }
    private var ink: Color { dark ? .white : Color(white: 0.09) }
    private var paper: Color { dark ? Color(white: 0.105) : Color(red: 0.98, green: 0.976, blue: 0.953) }
    private var blue: Color {
        dark ? Color(red: 0.60, green: 0.74, blue: 1) : Color(red: 0.145, green: 0.294, blue: 0.98)
    }
    private var surface: Color { dark ? Color(white: 0.16) : .white }

    @State private var searchText = ""
    @FocusState private var searchFocused: Bool
    @AppStorage("clipshelf.shareRetention") private var shareRetentionRawValue = ShareRetention.sevenDays.rawValue

    private var shareRetention: ShareRetention {
        ShareRetention(rawValue: shareRetentionRawValue) ?? .sevenDays
    }

    private var visibleItems: [ClipboardItem] {
        store.filteredItems(matching: searchText)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            searchField
            Divider().padding(.vertical, 10)
            shareBanner
            if let notice = store.notice {
                Text(notice)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(9)
                    .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
                    .padding(.bottom, 8)
            }

            if visibleItems.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(visibleItems) { item in
                            itemRow(item)
                        }
                    }
                    .padding(.bottom, 4)
                }
                .scrollIndicators(.automatic)
            }

            Divider().padding(.vertical, 10)
            footer
        }
        .padding(14)
        .frame(width: 370, height: 510)
        .background(paper)
        .tint(blue)
        .onAppear { searchFocused = true }
    }

    // Keep all share actions inside the transient panel. A native sheet can
    // outlive its parent when a click outside dismisses the popover.
    @ViewBuilder
    private var shareBanner: some View {
        switch share.phase {
        case .idle, .uploading:
            EmptyView()
        case let .confirming(item, retention):
            let kind = item.isImage ? "Gambar" : "Teks"
            shareCard("Bagikan \(kind.lowercased())?", icon: "square.and.arrow.up",
                      message: "Siapa pun yang punya link bisa melihat \(kind.lowercased()) di \(ClipShelfShareClient.host) \(retention.confirmationDuration). Jangan bagikan data sensitif.") {
                Button("Batal", action: share.dismiss)
                Button("Buat & salin link", action: share.confirm)
                    .buttonStyle(PanelButtonStyle(fill: blue, foreground: paper, border: blue))
            }
        case let .ready(url, retention, copied):
            shareCard(copied ? "Link sudah disalin" : "Link siap disalin",
                      icon: copied ? "checkmark.circle.fill" : "link",
                      message: copied ? retention.successDescription : "Clipboard sudah berubah atau tidak bisa ditulis. Salin link secara manual.",
                      url: url) {
                Button("Tutup", action: share.dismiss)
                Button(action: share.copyLink) {
                    Label(copied ? "Salin lagi" : "Salin link", systemImage: "doc.on.doc")
                }
                .buttonStyle(PanelButtonStyle(fill: blue, foreground: paper, border: blue))
            }
        case .failed(let message):
            shareCard("Gagal membuat link", icon: "exclamationmark.circle", message: message) {
                Button("Tutup", action: share.dismiss)
            }
        }
    }

    private var secondaryButton: PanelButtonStyle {
        PanelButtonStyle(fill: surface, foreground: ink, border: ink.opacity(0.2))
    }

    private func shareCard<Actions: View>(_ title: String, icon: String, message: String,
                                          url: URL? = nil, @ViewBuilder actions: () -> Actions) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(blue)
            if let url {
                Text(verbatim: url.absoluteString)
                    .font(.system(size: 11, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(url.absoluteString)
            }
            Text(message)
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                actions()
            }
            .buttonStyle(secondaryButton)
            .padding(.top, 2)
        }
        .padding(11)
        .background(blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(blue.opacity(0.4)))
        .padding(.bottom, 10)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.on.clipboard.fill")
                .font(.system(size: 18, weight: .bold))
                .frame(width: 34, height: 34)
                .foregroundStyle(Color(white: 0.09))
                .background(Color(red: 1, green: 0.855, blue: 0.33), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.black, lineWidth: 1.5))
                .compositingGroup()
                .shadow(color: .black, radius: 0, x: 2, y: 2)
                .rotationEffect(.degrees(-5))
            VStack(alignment: .leading, spacing: 2) {
                Text("Clip\(Text("Shelf").foregroundColor(blue))").foregroundColor(ink)
                    .font(.system(size: 21, weight: .heavy))
                    .tracking(-0.8)
                Text("Disimpan lokal di Mac ini")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(shortcutManager.shortcut.displayValue)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(blue)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 7))
        }
        .padding(.bottom, 12)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Cari clipboard…", text: $searchText)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .font(.system(size: 13))
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(surface, in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(searchFocused ? blue : ink.opacity(0.55), lineWidth: 1.5))
    }

    private var emptyState: some View {
        VStack(spacing: 9) {
            Image(systemName: searchText.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                .font(.system(size: 25))
                .foregroundStyle(.tertiary)
            Text(searchText.isEmpty ? "Belum ada riwayat" : "Tidak ada hasil")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
            if searchText.isEmpty {
                Text("Salin teks atau gambar, lalu buka lagi dengan \(shortcutManager.shortcut.displayValue).")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 60)
    }

    private func itemRow(_ item: ClipboardItem) -> some View {
        HStack(spacing: 8) {
            Button {
                share.dismiss()
                onSelect(item)
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    if let imageData = item.imageData, let image = NSImage(data: imageData) {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    } else {
                        Image(systemName: "text.alignleft")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(blue)
                            .frame(width: 28, height: 28)
                            .background(blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 7))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.preview)
                            .font(.system(size: 12))
                            .foregroundStyle(.primary)
                            .lineLimit(item.isImage ? 1 : 3)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 5) {
                            Text(item.sourceApp)
                            Text("·")
                            Text(item.copiedAt.formatted(date: .omitted, time: .shortened))
                            if item.isImage {
                                Text("· Gambar")
                            }
                        }
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    }
                    Image(systemName: "return")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 3)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Pilih dan tempel item ini")

            if item.text != nil || item.imageData != nil {
                Button {
                    share.request(item, retention: shareRetention)
                } label: {
                    if share.uploadingID == item.id {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 30, height: 30)
                    } else {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(blue)
                            .frame(width: 30, height: 30)
                            .background(blue.opacity(0.09), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
                .buttonStyle(.plain)
                .disabled(share.uploadingID != nil)
                .help(item.isImage ? "Bagikan gambar sebagai link" : "Bagikan teks sebagai link")
                .accessibilityLabel(item.isImage ? "Bagikan gambar sebagai link" : "Bagikan teks sebagai link")
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(surface, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ink.opacity(0.27), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Button(action: store.togglePause) {
                Label(store.isPaused ? "Lanjutkan" : "Jeda", systemImage: store.isPaused ? "play.fill" : "pause.fill")
            }
            .frame(width: 101)

            SettingsLink {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
            }
            .frame(width: 34)
            .help("Pengaturan")
            .accessibilityLabel("Pengaturan")

            Spacer(minLength: 0)

            Button {
                share.dismiss()
                store.clearHistory()
            } label: {
                Label("Hapus", systemImage: "trash")
            }
            .frame(width: 83)
            .disabled(store.items.isEmpty)
            .help("Hapus seluruh riwayat")

            Button {
                NSApp.terminate(nil)
            } label: {
                Label("Keluar", systemImage: "power")
            }
            .frame(width: 83)
            .help("Keluar dari ClipShelf")
        }
        .buttonStyle(secondaryButton)
    }
}

private struct PanelButtonStyle: ButtonStyle {
    let fill: Color
    let foreground: Color
    let border: Color
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 32)
            .foregroundStyle(foreground)
            .background(fill, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(border))
            .contentShape(RoundedRectangle(cornerRadius: 8))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }
}
