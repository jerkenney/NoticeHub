import AppKit
import UserNotifications
import AlertCore
import AlertTransport
import OrganizationBranding
import BrandingSupport

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate, UNUserNotificationCenterDelegate {
    let center = UNUserNotificationCenter.current()
    var window: NSWindow!
    let branding = BrandingStore()
    var organizationSetup: OrganizationSetupView?
    let status = NSTextField(wrappingLabelWithString: "Enable notifications to begin.")
    // Serialize requests, including across suspension points, so replacements keep arrival order.
    var tail: Task<Void, Never>?
    var pollTimer: Timer?
    var polling = false
    var finishedLaunching = false
    @MainActor private var foregroundHandoffInProgress = false
    let agentLaunch = CommandLine.arguments.contains("--agent")
    let ledgerKey = "authenticatedQueueSequence"
    private var didCheckNotificationPermission = false
    private lazy var noticeHistory = NoticeHistory(homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
                                                  bundleIdentifier: Bundle.main.bundleIdentifier ?? "com.cletechguy.noticehub")
    @MainActor private lazy var noticeWindow = NoticeHistoryWindow(history: noticeHistory,
        refreshManagedUpdates: { [weak self] in self?.refreshManagedUpdates() },
        onClose: { [weak self] in self?.restoreBackgroundModeIfNeeded() })
    @MainActor private lazy var managedUpdates = ManagedUpdatesMonitor(center: center, history: noticeHistory, historyChanged: { [weak self] in
        guard let window = self?.noticeWindow, window.isOpen else { return }
        window.refresh()
    }) { [weak self] snapshot, checkedAt in
        self?.noticeWindow.acceptManagedUpdates(snapshot, checkedAt: checkedAt)
    }
    @MainActor private func refreshManagedUpdates() { managedUpdates.refresh() }

    @MainActor func applicationDidFinishLaunching(_ notification: Notification) {
        finishedLaunching = true
        if noticeWindow.isOpen { requestForegroundHandoff() }
        managedUpdates.start()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.pollQueue()
        }
        pollQueue()
    }
    func pollQueue() {
        guard !polling else { return }
        polling = true
        let previous = tail
        tail = Task { @MainActor in
            defer { polling = false }
            await previous?.value
            do {
                let watermark = UInt64(UserDefaults.standard.string(forKey: ledgerKey) ?? "0") ?? 0
                for envelope in try SecureQueue.pending(userID: getuid(), after: watermark) {
                    guard try SecureQueue.consoleUser() == getuid() else { break }
                    try envelope.validate(userID: getuid())
                    // Consume before submission: a crash can lose this request, never claim exactly-once delivery.
                    UserDefaults.standard.set(String(envelope.sequence), forKey: ledgerKey)
                    await process(envelope.command, envelope: envelope)
                }
            } catch QueueError.noConsoleUser { /* Inactive sessions must not display queued alerts. */ }
            catch { status.stringValue = "Local queue unavailable or rejected. Check pilot installation." }
        }
    }
    @MainActor func applicationWillFinishLaunching(_ notification: Notification) {
        installMenus()
        center.delegate = self
        center.setNotificationCategories(Set([category("acknowledge", title: "Acknowledge"), category("softwareUpdate", title: "Open Software Update"), ManagedUpdatesMonitor.category]))
    }
    func prepareWindow() {
        guard window == nil else { return }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 740), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "NoticeHub Settings"; window.isReleasedWhenClosed = false
        window.delegate = self
        let editor = OrganizationSetupView(store: branding, permissionStatus: status, target: self,
            enable: #selector(enableNotifications), test: #selector(testAlert))
        editor.onProfileSaved = { [weak self] profile in self?.applyBranding(profile) }
        organizationSetup = editor
        let content = window.contentView!
        let scroll = editor.scrollableContent()
        content.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: content.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        window.center()
    }
    @objc @MainActor private func showSetup() {
        guard ManagedPreferences.allowsNotificationSetup() else { return }
        prepareWindow()
        if !window.isVisible { organizationSetup?.load() }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
    }
    @MainActor private var settingsItem: NSMenuItem?
    @MainActor private var settingsSeparator: NSMenuItem?

    @MainActor private func installMenus() {
        // Register once before launch/reopen and never replace the tracked main menu.
        let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "NoticeHub"
        let bar = NSMenu()
        func addMenu(_ title: String) -> NSMenu {
            let item = NSMenuItem()
            bar.addItem(item)
            let menu = NSMenu(title: title)
            item.submenu = menu
            return menu
        }

        let app = addMenu(appName)
        app.addItem(withTitle: "About " + appName, action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "").target = NSApp
        let separator = NSMenuItem.separator()
        app.addItem(separator)
        let settings = app.addItem(withTitle: "Settings…", action: #selector(showSetup), keyEquivalent: ",")
        settings.target = self
        settings.allowsKeyEquivalentWhenHidden = false
        settingsItem = settings
        settingsSeparator = separator
        app.delegate = self
        menuNeedsUpdate(app)
        app.addItem(.separator())
        app.addItem(withTitle: "Hide " + appName, action: #selector(NSApplication.hide(_:)), keyEquivalent: "h").target = NSApp
        app.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let edit = addMenu("Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        NSApp.mainMenu = bar
    }

    @MainActor func menuNeedsUpdate(_ menu: NSMenu) {
        let hidden = !ManagedPreferences.allowsNotificationSetup()
        settingsItem?.isHidden = hidden
        settingsSeparator?.isHidden = hidden
    }

    @MainActor private func showNotices(exact alert: AlertCore.Alert? = nil) {
        // An LSUIElement is an accessory while polling. AppKit requires a
        // regular role for an interactive application menu. Promote before
        // requesting activation, never from window layout or a timer.
        guard NSApp.activationPolicy() == .regular || NSApp.setActivationPolicy(.regular) else { return }
        branding.reload()
        applyBranding(branding.profile)
        noticeWindow.show(exact: alert)
        if finishedLaunching { requestForegroundHandoff() }

        guard !didCheckNotificationPermission else { return }
        Task { @MainActor in
            let settings = await center.notificationSettings()
            guard noticeWindow.isOpen, !didCheckNotificationPermission else { return }
            didCheckNotificationPermission = true
            guard settings.authorizationStatus == .notDetermined else { return }
            await requestNotificationPermission()
        }
    }

    @MainActor private func requestForegroundHandoff() {
        // An accessory process can receive the open before it has a regular
        // application menu. In that case a local activate() is not a guaranteed
        // transfer. Ask Launch Services to activate this same, now regular,
        // instance after AppKit has completed launch. Do not retry on a timer.
        guard !NSApp.isActive, !foregroundHandoffInProgress else { return }
        foregroundHandoffInProgress = true
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.addsToRecentItems = false
        configuration.promptsUserIfNeeded = false
        configuration.allowsRunningApplicationSubstitution = false
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { [weak self] _, _ in
            Task { @MainActor in self?.foregroundHandoffInProgress = false }
        }
    }

    @MainActor private func applyBranding(_ profile: OrganizationProfile) {
        noticeWindow.sender = profile.inboxSender
        noticeWindow.logoPNG = profile.logoPNG
    }

    @MainActor private func restoreBackgroundModeIfNeeded(closing settings: NSWindow? = nil) {
        guard !noticeWindow.isOpen, window?.isVisible != true || window === settings else { return }
        NSApp.setActivationPolicy(.accessory)
    }

    @MainActor func applicationDidBecomeActive(_ notification: Notification) {
        // Activation is an AppKit event, not a fixed delay. Finish the key
        // transition if the inbox was ordered while activation was in flight.
        noticeWindow.makeKeyIfNeeded()
    }

    @MainActor func windowWillClose(_ notification: Notification) {
        restoreBackgroundModeIfNeeded(closing: notification.object as? NSWindow)
    }

    @MainActor func applicationOpenUntitledFile(_ sender: NSApplication) -> Bool {
        if finishedLaunching || !agentLaunch { showNotices() }
        return true
    }
    @MainActor func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !foregroundHandoffInProgress, finishedLaunching || !agentLaunch { showNotices() }
        return false
    }
    func category(_ id: String, title: String) -> UNNotificationCategory {
        // Notification Center transfers foreground activation for the action;
        // the response delegate still opens the exact validated notice.
        let details = NoticeOpenAction.details
        let existing = UNNotificationAction(identifier: id, title: title,
                                            options: id == "softwareUpdate" ? [.authenticationRequired] : [])
        return UNNotificationCategory(identifier: id, actions: [details, existing], intentIdentifiers: [])
    }
    @objc func enableNotifications() {
        guard ManagedPreferences.allowsNotificationSetup() else { return }
        Task { @MainActor in await requestNotificationPermission() }
    }
    @MainActor private func requestNotificationPermission() async {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            status.stringValue = granted ? "Notifications enabled." : "Notifications denied. Enable them in System Settings."
        } catch {
            status.stringValue = "Permission error: \(error.localizedDescription)"
        }
    }
    @objc func testAlert() {
        guard ManagedPreferences.allowsNotificationSetup() else { return }
        enqueue(Command(operation: .send, alert: Alert(id: "setup-test-\(UUID().uuidString)", title: "Test notification", message: "Your organization notification settings are ready to test."))) }
    func enqueue(_ command: Command) {
        let previous = tail
        tail = Task { @MainActor in await previous?.value; await process(command) }
    }
    @MainActor func process(_ command: Command, envelope: Envelope? = nil) async {
        func sessionIsCurrent() -> Bool {
            guard let envelope else { return true } // Local setup test button.
            return (try? SecureQueue.consoleUser()) == getuid() && envelope.expiresAt > Date()
        }
        guard sessionIsCurrent() else { status.stringValue = "Request expired or user session changed."; return }
        guard let payload = try? command.encoded() else {
            status.stringValue = "Rejected invalid alert request."; return
        }
        let id = command.alert.id
        guard id != ManagedUpdateNotice.id else {
            status.stringValue = "This notice ID is reserved for NoticeHub."
            return
        }
        if command.operation == .remove {
            clearBanner(id)
            do { try noticeHistory.remove(id: id); status.stringValue = "Removal requested: \(id)" }
            catch { status.stringValue = "Banner removal requested; notice history couldn’t be updated." }
            noticeWindow.refresh()
            return
        }
        // History and permission are separate; a stored row is not proof of delivery.
        try? noticeHistory.record(command.alert)
        noticeWindow.refresh()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { status.stringValue = "Alert not sent: enable notifications first."; return }
        let pending = await center.pendingNotificationRequests()
        let delivered = await center.deliveredNotifications()
        let subtitle = command.alert.subtitle
        let existing = pending + delivered.map { $0.request }
        if existing.contains(where: { $0.identifier == id && ($0.content.userInfo["payload"] as? Data) == payload && $0.content.subtitle == subtitle && $0.content.attachments.isEmpty }) {
            status.stringValue = "Duplicate suppressed: \(id)"; return
        }
        let content = UNMutableNotificationContent(); content.title = command.alert.title
        content.subtitle = subtitle
        content.body = command.alert.notificationBody; content.sound = .default
        content.categoryIdentifier = command.alert.action.rawValue
        content.userInfo = ["payload": payload]
        // Recheck after the notification-center awaits to narrow the logout/switch race.
        guard sessionIsCurrent() else { status.stringValue = "Request expired or user session changed."; return }
        clearBanner(id)
        do { try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil)); status.stringValue = "Submitted: \(id). Visibility depends on macOS settings." }
        catch { status.stringValue = "Send failed: \(error.localizedDescription)" }
    }
    private func clearBanner(_ id: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) { if notification.request.content.categoryIdentifier == ManagedUpdateNotice.categoryID {
            completionHandler([.banner, .list])
        } else {
            completionHandler([.banner, .list, .sound])
        }
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        DispatchQueue.main.async {
            defer { completionHandler() }
            let request = response.notification.request
            if request.identifier == ManagedUpdateNotice.id,
               request.content.categoryIdentifier == ManagedUpdateNotice.categoryID {
                if response.actionIdentifier == UNNotificationDefaultActionIdentifier ||
                    response.actionIdentifier == ManagedUpdateNotice.viewActionID {
                    self.showNotices(exact: ManagedUpdateNotice.alert)
                }
                return
            }
            guard let raw = response.notification.request.content.userInfo["payload"] as? Data, let command = try? Command.decode(raw), command.operation == .send else { return }
            // The response must refer to the same request ID as the validated payload.
            guard response.notification.request.identifier == command.alert.id else { return }
            if response.actionIdentifier == "softwareUpdate", command.alert.action == .softwareUpdate {
                guard let entry = try? self.noticeHistory.exact(command.alert), !entry.isResolved else { return }
                NSWorkspace.shared.open(AlertAction.softwareUpdateURL)
            } else if response.actionIdentifier == UNNotificationDefaultActionIdentifier ||
                        response.actionIdentifier == NoticeOpenAction.detailsID {
                self.showNotices(exact: command.alert)
            }
            else if response.actionIdentifier == "acknowledge", command.alert.action == .acknowledge { self.noticeWindow.acknowledge(command.alert) }
        }
    }
}
let app = NSApplication.shared
let delegate = AppDelegate(); app.delegate = delegate
app.run()
