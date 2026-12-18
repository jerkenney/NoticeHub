import AppKit
import AlertCore
import AlertTransport
import UserNotifications
import OSLog

@MainActor
final class ManagedUpdatesMonitor {
    private let center: UNUserNotificationCenter
    private let history: NoticeHistory
    private let defaults: UserDefaults
    private let historyChanged: () -> Void
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.cletechguy.noticehub", category: "ManagedUpdates")
    private let updateUI: (ManagedUpdatesSnapshot?, Date?) -> Void
    private let slotsKey = "managedUpdates.checkedSlots.v1"
    private let noticesKey = "managedUpdates.notifiedDays.v1"
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var inFlight: Task<ManagedUpdatesSnapshot?, Never>?

    init(center: UNUserNotificationCenter, history: NoticeHistory, defaults: UserDefaults = .standard,
         historyChanged: @escaping () -> Void, updateUI: @escaping (ManagedUpdatesSnapshot?, Date?) -> Void) {
        self.center = center
        self.history = history
        self.defaults = defaults
        self.updateUI = updateUI
        self.historyChanged = historyChanged
    }

    static var category: UNNotificationCategory {
        let open = UNNotificationAction(identifier: ManagedUpdateNotice.viewActionID, title: "View Updates",
                                        options: [.authenticationRequired, .foreground])
        return UNNotificationCategory(identifier: ManagedUpdateNotice.categoryID, actions: [open], intentIdentifiers: [])
    }

    func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.runScheduledCheck() }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.runScheduledCheck() }
        }
        Task { await runScheduledCheck() }
    }

    private var isCurrentUser: Bool { (try? SecureQueue.consoleUser()) == getuid() }

    private func remember(_ value: String, in key: String) {
        let old = defaults.stringArray(forKey: key) ?? []
        defaults.set(Array(old.filter { $0 != value }.suffix(31)) + [value], forKey: key)
    }

    func refresh() {
        Task { _ = await readUpdates() }
    }

    private func readUpdates() async -> ManagedUpdatesSnapshot? {
        guard isCurrentUser else { updateUI(.unavailable, Date()); return nil }
        if let inFlight { return await inFlight.value }
        updateUI(nil, nil)
        let task = Task { [self] () -> ManagedUpdatesSnapshot? in
            defer { inFlight = nil }
            let snapshot = await Task.detached(priority: .utility) { ManagedUpdatesReader.read() }.value
            let checkedAt = Date()
            guard isCurrentUser else { updateUI(.unavailable, checkedAt); return nil }
            do { try history.observeManagedUpdates(snapshot, now: checkedAt) }
            catch { updateUI(.unavailable, checkedAt); return nil }
            if case .available(let names) = snapshot, names.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: [ManagedUpdateNotice.id])
                center.removeDeliveredNotifications(withIdentifiers: [ManagedUpdateNotice.id])
            }
            updateUI(snapshot, checkedAt)
            return snapshot
        }
        inFlight = task
        return await task.value
    }

    func runScheduledCheck() async {
        guard isCurrentUser, let slot = ManagedUpdateCheckSlot.current(at: Date()),
              !(defaults.stringArray(forKey: slotsKey) ?? []).contains(slot.key) else { return }
        let result = await readUpdates()
        guard isCurrentUser, ManagedUpdateCheckSlot.current(at: Date()) == slot,
              !(defaults.stringArray(forKey: slotsKey) ?? []).contains(slot.key) else { return }
        remember(slot.key, in: slotsKey)
        guard let result, slot.mayNotify(for: result, alreadyNotified: defaults.stringArray(forKey: noticesKey) ?? []) else { return }
        let settings = await center.notificationSettings()
        guard isCurrentUser, ManagedUpdateCheckSlot.current(at: Date()) == slot,
              settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional,
              let entry = try? history.exact(ManagedUpdateNotice.alert), !entry.isResolved,
              !(defaults.stringArray(forKey: noticesKey) ?? []).contains(slot.day) else { return }
        // Claim before the submission await. An ambiguous failure or process exit
        // must not allow a second banner. Only explicit permission rejection is refunded.
        remember(slot.day, in: noticesKey)
        let submittedAt = Date()
        let content = UNMutableNotificationContent()
        content.title = ManagedUpdateNotice.title
        content.body = ManagedUpdateNotice.summary
        content.categoryIdentifier = ManagedUpdateNotice.categoryID
        center.removeDeliveredNotifications(withIdentifiers: [ManagedUpdateNotice.id])
        do {
            try await center.add(UNNotificationRequest(identifier: ManagedUpdateNotice.id, content: content, trigger: nil))
        } catch {
            if Self.isExplicitPermissionRejection(error) {
                let days = defaults.stringArray(forKey: noticesKey) ?? []
                defaults.set(days.filter { $0 != slot.day }, forKey: noticesKey)
            }
            log.error("Managed update reminder submission failed (code \((error as NSError).code)).")
            return
        }
        guard isCurrentUser else { return }
        do {
            if try history.applyAcceptedManagedReminder(receivedAt: entry.receivedAt, submittedAt: submittedAt) {
                historyChanged()
            }
        } catch {
            log.error("Could not refresh unread state after an accepted managed update reminder.")
        }
    }

    nonisolated static func isExplicitPermissionRejection(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == UNErrorDomain && error.code == UNError.Code.notificationsNotAllowed.rawValue
    }
}
