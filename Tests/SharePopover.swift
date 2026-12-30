// Standalone macOS regression test. No clipboard history, network or global shortcuts.
import AppKit
import SwiftUI

struct ClipboardItem: Identifiable {
    let id = UUID()
    var text: String? = "Example"
    var imageData: Data?
    var isImage: Bool { imageData != nil }
    var preview: String { text ?? "Image" }
    let copiedAt = Date()
    let sourceApp = "Example"
}

final class ClipboardStore: ObservableObject {
    let items = [ClipboardItem()]
    let notice: String? = nil
    let isPaused = false
    func filteredItems(matching: String) -> [ClipboardItem] { items }
    func togglePause() {}
    func clearHistory() {}
}

enum ShareRetention: String {
    case sevenDays
    var confirmationDuration: String { "selama 7 hari" }
    var successDescription: String { "Link ini berlaku selama 7 hari." }
}

@MainActor
enum ClipShelfShareClient {
    static let host = "clip.akali.id"
    static var uploads = 0
    static func createLink(for text: String, retention: ShareRetention) async throws -> URL {
        uploads += 1
        try await Task.sleep(nanoseconds: 50_000_000)
        return URL(string: "https://clip.akali.id/clip/share/test")!
    }
    static func createLink(for image: Data, retention: ShareRetention) async throws -> URL {
        uploads += 1
        throw URLError(.notConnectedToInternet)
    }
}

@main
@MainActor
struct SharePopoverTest {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let store = ClipboardStore()
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let flow = ShareFlow(pasteboard: pasteboard)
        let expected = "https://clip.akali.id/clip/share/test"
        let panel = ClipboardPanel(store: store, shortcutManager: GlobalShortcutManager(),
                                   share: flow, onSelect: { _ in })
        let popover = NSPopover()
        popover.contentViewController = NSHostingController(rootView: panel)
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = flow
        let window = NSWindow(contentRect: NSRect(x: 100, y: 300, width: 240, height: 120),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.title = "ClipShelf test"
        let outside = NSWindow(contentRect: NSRect(x: 100, y: 140, width: 200, height: 100),
                               styleMask: [.titled], backing: .buffered, defer: false)
        outside.orderFront(nil)
        app.activate()
        window.makeKeyAndOrderFront(nil)
        let anchor = window.contentView!
        func pump(_ interval: TimeInterval = 0.12) {
            let until = Date(timeIntervalSinceNow: interval)
            while let event = app.nextEvent(matching: .any, until: until, inMode: .default, dequeue: true) {
                app.sendEvent(event)
                if Date() >= until { break }
            }
        }
        func checkWindow() {
            precondition(app.modalWindow == nil && app.windows.allSatisfy { $0.attachedSheet == nil })
        }
        func open() {
            popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .maxX)
            pump()
            precondition(popover.isShown)
            checkWindow()
        }
        func capture(_ name: String) {
            guard ProcessInfo.processInfo.environment["CLIPSHELF_PREVIEW"] != nil,
                  let view = popover.contentViewController?.view,
                  let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            try! bitmap.representation(using: .png, properties: [:])!.write(to:
                URL(fileURLWithPath: "build/preview-\(name).png"))
        }
        func outsideClick() {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                app.postEvent(NSEvent.mouseEvent(with: type, location: NSPoint(x: 40, y: 50),
                    modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: outside.windowNumber, context: nil, eventNumber: 1,
                    clickCount: 1, pressure: 1)!, atStart: false)
            }
            pump()
            if popover.isShown { print("Outside click did not close the popover"); exit(1) }
            checkWindow()
        }
        func checkIdle() {
            guard case .idle = flow.phase else { fatalError("Stale share state") }
        }
        open()
        flow.request(store.items[0], retention: .sevenDays)
        pump()
        capture("confirm")
        outsideClick()
        checkIdle()
        flow.confirm()
        precondition(ClipShelfShareClient.uploads == 0)
        for _ in 0..<3 {
            open()
            flow.request(store.items[0], retention: .sevenDays)
            flow.confirm()
            flow.confirm()
            pump(0.25)
            guard case .ready(_, _, true) = flow.phase else { fatalError("Expected copied link") }
            capture("ready")
            precondition(pasteboard.string(forType: .string) == expected)
            checkWindow()
            outsideClick()
            checkIdle()
        }
        precondition(ClipShelfShareClient.uploads == 3)
        open()
        flow.request(store.items[0], retention: .sevenDays)
        flow.confirm()
        popover.performClose(nil)
        pump(0.25)
        open()
        guard case .ready(_, _, true) = flow.phase else { fatalError("Lost background upload") }
        precondition(pasteboard.string(forType: .string) == expected)
        flow.dismiss()
        flow.request(store.items[0], retention: .sevenDays)
        flow.confirm()
        pasteboard.clearContents()
        pasteboard.setString("newer", forType: .string)
        pump(0.25)
        guard case .ready(_, _, false) = flow.phase else { fatalError("Missing manual copy") }
        outsideClick()
        open()
        capture("manual")
        precondition(pasteboard.string(forType: .string) == "newer")
        flow.copyLink()
        precondition(pasteboard.string(forType: .string) == expected)
        let count = pasteboard.changeCount
        flow.dismiss()
        flow.request(ClipboardItem(text: nil, imageData: Data([1])), retention: .sevenDays)
        flow.confirm()
        pump()
        precondition(count == pasteboard.changeCount)
        guard case .failed = flow.phase else { fatalError("Expected error") }
        outsideClick()
        checkIdle()
        open()
        popover.performClose(nil)
        print("PASS: cancel, repeated outside clicks, reopen, duplicate submit, late response, auto-copy, newer clipboard, manual copy, error")
    }
}
