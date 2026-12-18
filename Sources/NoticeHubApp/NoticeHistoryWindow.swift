import AppKit
import Combine
import SwiftUI
import AlertCore

@MainActor
final class NoticeHistoryWindow: NSObject, ObservableObject, NSWindowDelegate {
    @Published private(set) var entries: [NoticeEntry] = []
    @Published private(set) var issue: String?
    @Published var selection: String?
    private let inboxExactOpen = PassthroughSubject<Void, Never>()
    private let history: NoticeHistory
    private let onClose: () -> Void
    let refreshManagedUpdates: () -> Void
    private var window: NSWindow?
    var isOpen: Bool { window != nil }
    private var changedNotice = false

    init(history: NoticeHistory, refreshManagedUpdates: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.history = history
        self.onClose = onClose
        self.refreshManagedUpdates = refreshManagedUpdates
    }

    @Published var sender: String?
    @Published var logoPNG: Data?
    @Published private(set) var managedUpdates: ManagedUpdatesSnapshot?
    @Published private(set) var managedUpdatesCheckedAt: Date?
    func acceptManagedUpdates(_ snapshot: ManagedUpdatesSnapshot?, checkedAt: Date?) {
        managedUpdates = snapshot
        managedUpdatesCheckedAt = checkedAt
        if isOpen, snapshot != nil { refresh() }
    }

    func acknowledge(_ alert: AlertCore.Alert) {
        do {
            try history.acknowledge(alert)
            refresh()
        } catch { issue = "Couldn’t save acknowledgment. Reopen the notice and try again." }
    }

    func refresh() {
        do {
            entries = try history.entries()
            issue = changedNotice ? "That notice is no longer available. Choose a notice from the list." : nil
            if let selection, !entries.contains(where: { $0.id == selection }) { self.selection = nil }
        } catch {
            entries = []
            selection = nil
            issue = "Notice history couldn’t be read. Contact IT support if this persists."
        }
    }

    func select(_ id: String?, refreshUpdates: Bool = true) {
        selection = id
        changedNotice = false
        if refreshUpdates && id == ManagedUpdateNotice.id { refreshManagedUpdates() }
        if let entry = entries.first(where: { $0.id == id }) {
            do { try history.markRead(entry.alert) }
            catch {
                issue = "The notice is open, but its read status couldn’t be saved."
                return
            }
        }
        refresh()
    }

    func prepareToOpen(exact alert: AlertCore.Alert? = nil) -> Bool {
        changedNotice = false
        refresh()
        var openedExactNotice = false
        if let alert, issue == nil {
            if let match = entries.first(where: { $0.alert == alert }) {
                select(match.id, refreshUpdates: false)
                openedExactNotice = selection == match.id
            } else {
                selection = nil
                changedNotice = true
                issue = "That notice is no longer available. Choose a notice from the list."
            }
        }
        refreshManagedUpdates()
        return openedExactNotice
    }

    func show(exact alert: AlertCore.Alert? = nil) {
        let openedExactNotice = prepareToOpen(exact: alert)
        if window == nil {
            let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 920, height: 570),
                                 styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                 backing: .buffered, defer: false)
            panel.title = "IT Notices"
            panel.titleVisibility = .hidden
            panel.titlebarAppearsTransparent = true
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.contentMinSize = NSSize(width: 720, height: 420)
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            panel.contentViewController = NSHostingController(
                rootView: NoticeHubGlassInbox(model: self, exactOpen: inboxExactOpen.eraseToAnyPublisher())
            )
            panel.center()
            window = panel
        }
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        window?.makeKeyAndOrderFront(nil)
        if openedExactNotice { inboxExactOpen.send(()) }
    }

    func makeKeyIfNeeded() {
        guard let window, window.isVisible, !window.isKeyWindow, NSApp.keyWindow == nil else { return }
        window.makeKey()
    }

    func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window = nil
        selection = nil
        onClose()
    }
}
