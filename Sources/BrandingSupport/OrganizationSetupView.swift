import AppKit
import UniformTypeIdentifiers
import OrganizationBranding

public final class OrganizationSetupView: NSObject, NSTextFieldDelegate {
    public var onProfileSaved: (@MainActor (OrganizationProfile) -> Void)?
    public let view = NSStackView()
    private let store: BrandingStore
    private let name = NSTextField(string: "")
    private let email = NSTextField(string: "")
    private let phone = NSTextField(string: "")
    private let color = NSColorWell()
    private let logo = NSImageView()
    private let previewName = NSTextField(labelWithString: "")
    private let feedback = NSTextField(wrappingLabelWithString: "")
    private let preview = NSBox()
    private var editableButtons: [NSButton] = []
    private var applyButton: NSButton!
    private var draftLogoPNG: Data?
    private var resetIconButton: NSButton!

    public init(store: BrandingStore, permissionStatus: NSTextField, target: AnyObject, enable: Selector, test: Selector) {
        self.store = store
        super.init()
        view.orientation = .vertical; view.alignment = .leading; view.spacing = 14
        let title = NSTextField(labelWithString: "NoticeHub")
        title.font = .systemFont(ofSize: 25, weight: .bold)
        view.addArrangedSubview(title)
        view.addArrangedSubview(note("Organization Setup", font: .systemFont(ofSize: 16, weight: .semibold)))
        view.addArrangedSubview(note("The company name appears above the date in IT Notices. Leave it blank to show only the date. Notification subtitles show only severity when requested by the sender."))

        let identity = NSStackView(views: [logo, previewName]); identity.spacing = 16
        logo.imageScaling = .scaleProportionallyUpOrDown
        logo.widthAnchor.constraint(equalToConstant: 64).isActive = true
        logo.heightAnchor.constraint(equalToConstant: 64).isActive = true
        logo.setAccessibilityLabel("Organization logo preview")
        previewName.font = .systemFont(ofSize: 21, weight: .semibold)
        preview.boxType = .custom; preview.borderWidth = 0; preview.cornerRadius = 12
        preview.contentViewMargins = NSSize(width: 18, height: 16)
        preview.contentView = identity
        preview.heightAnchor.constraint(equalToConstant: 100).isActive = true
        view.addArrangedSubview(preview)

        for (label, field, placeholder) in [("Company name", name, "Your company"), ("Support email", email, "Optional"), ("Support phone", phone, "Optional")] {
            field.placeholderString = placeholder; field.delegate = self
            field.setAccessibilityLabel(label)
            field.setContentHuggingPriority(.defaultLow, for: .horizontal)
            view.addArrangedSubview(row(label, control: field))
        }
        color.target = self; color.action = #selector(edited)
        if #available(macOS 14.0, *) { color.supportsAlpha = false }
        color.setAccessibilityLabel("Organization accent color")
        color.widthAnchor.constraint(equalToConstant: 70).isActive = true
        color.heightAnchor.constraint(equalToConstant: 28).isActive = true
        view.addArrangedSubview(row("Accent color", control: color))
        let chooseIcon = button("Choose Icon…", #selector(chooseIcon))
        resetIconButton = button("Use Default Icon", #selector(resetIcon))
        let iconActions = NSStackView(views: [chooseIcon, resetIconButton]); iconActions.spacing = 10
        view.addArrangedSubview(row("Inbox icon", control: iconActions))
        view.addArrangedSubview(note("Choose a PNG or JPEG for the IT Notices window, then save. This does not change the signed app icon or macOS notification icon. Accent color applies inside setup only."))

        applyButton = button("Save Settings", #selector(save))
        let revert = button("Revert", #selector(revert))
        let importButton = button("Import…", #selector(importProfile))
        let exportButton = button("Export JSON…", #selector(exportProfile))
        editableButtons = [applyButton, revert, importButton, chooseIcon]
        let actions = NSStackView(views: [applyButton, revert, importButton, exportButton]); actions.spacing = 10
        view.addArrangedSubview(actions)
        view.addArrangedSubview(button("Export for MDM…", #selector(exportMobileconfig)))
        feedback.font = .systemFont(ofSize: 12); feedback.textColor = .secondaryLabelColor
        view.addArrangedSubview(feedback)
        let divider = NSBox(); divider.boxType = .separator; view.addArrangedSubview(divider)
        view.addArrangedSubview(note("Notifications", font: .systemFont(ofSize: 16, weight: .semibold)))
        let notifications = NSStackView(views: [
            NSButton(title: "Enable Notifications", target: target, action: enable),
            NSButton(title: "Send Test Alert", target: target, action: test)
        ]); notifications.spacing = 10
        view.addArrangedSubview(notifications)
        view.addArrangedSubview(note("Save your settings before sending a test. Notification visibility follows macOS permissions and Focus."))
        view.addArrangedSubview(permissionStatus)
        for item in view.arrangedSubviews { item.widthAnchor.constraint(equalTo: view.widthAnchor).isActive = true }
        load()
    }
    public func scrollableContent() -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let document = SetupDocumentView()
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document
        view.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(view)
        NSLayoutConstraint.activate([
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            view.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 28),
            view.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -28),
            view.topAnchor.constraint(equalTo: document.topAnchor, constant: 24),
            view.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -24)
        ])
        return scroll
    }

    private func note(_ text: String, font: NSFont = .systemFont(ofSize: 12)) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = font; field.textColor = .secondaryLabelColor
        return field
    }
    private func row(_ text: String, control: NSView) -> NSStackView {
        let label = NSTextField(labelWithString: text)
        label.widthAnchor.constraint(equalToConstant: 120).isActive = true
        let items: [NSView] = control is NSTextField ? [label, control] : [label, control, NSView()]
        let row = NSStackView(views: items); row.spacing = 12; row.alignment = .centerY
        return row
    }
    private func button(_ title: String, _ action: Selector) -> NSButton {
        NSButton(title: title, target: self, action: action)
    }
    private func draft() -> OrganizationProfile {
        let rgb = color.color.usingColorSpace(.sRGB) ?? .systemBlue
        let hex = String(format: "#%02X%02X%02X", Int((rgb.redComponent * 255).rounded()), Int((rgb.greenComponent * 255).rounded()), Int((rgb.blueComponent * 255).rounded()))
        return OrganizationProfile(name: name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines), accentHex: hex,
            supportEmail: email.stringValue.trimmingCharacters(in: .whitespacesAndNewlines),
            supportPhone: phone.stringValue.trimmingCharacters(in: .whitespacesAndNewlines), logoPNG: draftLogoPNG)
    }
    private func display(_ profile: OrganizationProfile) {
        draftLogoPNG = profile.logoPNG
        name.stringValue = profile.name; email.stringValue = profile.supportEmail; phone.stringValue = profile.supportPhone
        let rgb = UInt32(profile.accentHex.dropFirst(), radix: 16) ?? 0x2474D2
        color.color = NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
        updatePreview()
    }
    public func load() {
        store.reload(); display(store.profile)
        name.isEnabled = !store.isManaged; email.isEnabled = !store.isManaged; phone.isEnabled = !store.isManaged
        color.isEnabled = !store.isManaged
        editableButtons.forEach { $0.isEnabled = !store.isManaged }
        resetIconButton.isEnabled = !store.isManaged && draftLogoPNG != nil
        feedback.stringValue = store.message
    }
    private func updatePreview() {
        previewName.stringValue = draft().displayName
        logo.image = draftLogoPNG.flatMap(NSImage.init(data:)) ?? Bundle.main.url(forResource: "NoticeHub", withExtension: "icns").flatMap(NSImage.init(contentsOf:)) ?? NSImage(systemSymbolName: "bell.badge", accessibilityDescription: "App icon")
        resetIconButton?.isEnabled = !store.isManaged && draftLogoPNG != nil
        logo.contentTintColor = nil
        preview.fillColor = color.color.withAlphaComponent(0.10)
        applyButton?.contentTintColor = color.color
    }
    public func controlTextDidChange(_ obj: Notification) { edited() }
    @objc private func edited() { updatePreview(); feedback.stringValue = "Unsaved changes. Save to apply your settings." }
    @objc private func revert() { load() }
    @objc private func chooseIcon() {
        guard !store.isManaged else { return }
        let panel = NSOpenPanel()
        panel.title = "Choose an Inbox Icon"
        panel.allowedContentTypes = [.png, .jpeg]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            draftLogoPNG = try LogoCodec.normalized(BrandingStore.read(url, limit: 8_000_000))
            edited()
        } catch { feedback.stringValue = error.localizedDescription }
    }
    @objc private func resetIcon() {
        guard !store.isManaged else { return }
        draftLogoPNG = nil
        edited()
    }
    @MainActor @objc private func save() {
        guard ManagedPreferences.allowsNotificationSetup() else {
            feedback.stringValue = "Settings access is no longer available."
            return
        }
        do {
            try store.save(draft())
            load()
            onProfileSaved?(store.profile)
            feedback.stringValue = "Settings saved."
        }
        catch { feedback.stringValue = "Could not save. Check field lengths. \(error.localizedDescription)" }
    }
    @objc private func importProfile() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.json]; panel.allowsMultipleSelection = false; panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let candidate = try OrganizationProfile.decode(BrandingStore.read(url, limit: OrganizationProfile.maximumBytes))
            try LogoCodec.validate(candidate.logoPNG)
            display(candidate); feedback.stringValue = "Settings imported for preview. Save to apply."
        } catch { feedback.stringValue = "This profile is invalid or unsupported. Your saved settings were not changed." }
    }
    @objc private func exportMobileconfig() {
        do {
            let candidate = draft(); try LogoCodec.validate(candidate.logoPNG)
            let data = try ManagedBrandingProfile.export(candidate)
            let panel = NSSavePanel()
            panel.allowedContentTypes = [UTType(filenameExtension: "mobileconfig") ?? .data]
            panel.nameFieldStringValue = "NoticeHub-Organization.mobileconfig"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try data.write(to: url, options: .atomic)
            feedback.stringValue = "MDM profile exported. Deploy to Macs with NoticeHub 0.4.0 or later. The app icon is set during the signed build."
        } catch { feedback.stringValue = "Could not export the MDM profile. Check settings and destination." }
    }
    @objc private func exportProfile() {
        do {
            let candidate = draft(); try LogoCodec.validate(candidate.logoPNG)
            let data = try candidate.encoded()
            let panel = NSSavePanel(); panel.allowedContentTypes = [.json]; panel.nameFieldStringValue = "organization.json"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try data.write(to: url, options: .atomic)
            feedback.stringValue = "Settings exported. The signed app icon is not included."
        } catch { feedback.stringValue = "Could not export. Check the settings and destination." }
    }
}

private final class SetupDocumentView: NSView { override var isFlipped: Bool { true } }
