import XCTest
import AppKit
import OrganizationBranding
@testable import BrandingSupport

final class BrandingSupportTests: XCTestCase {
    func withURL(_ body: (URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(directory.appendingPathComponent("organization.json"))
    }
    func testSaveAndReloadPreservesProfileAndRestrictsFile() throws {
        try withURL { url in
            let profile = OrganizationProfile(name: "Example", accentHex: "#112233")
            let store = BrandingStore(localURL: url, managedLoader: { nil })
            try store.save(profile)
            let loaded = BrandingStore(localURL: url, managedLoader: { nil })
            XCTAssertEqual(loaded.profile, profile)
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        }
    }
    func testManagedPrecedenceAndSaveRecheck() throws {
        try withURL { url in
            var managed: Data?
            let store = BrandingStore(localURL: url, managedLoader: { managed })
            try store.save(OrganizationProfile(name: "Local"))
            managed = try OrganizationProfile(name: "Managed").encoded()
            XCTAssertThrowsError(try store.save(OrganizationProfile(name: "Override")))
            XCTAssertTrue(store.isManaged)
            XCTAssertEqual(store.profile.name, "Managed")
            XCTAssertEqual(try OrganizationProfile.decode(Data(contentsOf: url)).name, "Local")
            managed = nil; store.reload()
            XCTAssertFalse(store.isManaged)
            XCTAssertEqual(store.profile.name, "Local")
        }
    }
    func testInvalidManagedNeverFallsBackToLocal() throws {
        try withURL { url in
            try OrganizationProfile(name: "Unmanaged").encoded().write(to: url)
            let store = BrandingStore(localURL: url, managedLoader: { Data("invalid".utf8) })
            XCTAssertTrue(store.isManaged)
            XCTAssertEqual(store.profile.name, "")
            XCTAssertThrowsError(try store.save(OrganizationProfile(name: "Override")))
        }
    }
    func testManagedPermissionErrorFailsClosed() throws {
        try withURL { url in
            let store = BrandingStore(localURL: url, managedLoader: { throw CocoaError(.fileReadNoPermission) })
            XCTAssertTrue(store.isManaged)
            XCTAssertThrowsError(try store.save(OrganizationProfile(name: "Override")))
        }
    }
    func testInvalidLogoDoesNotOverwriteSavedProfile() throws {
        try withURL { url in
            let store = BrandingStore(localURL: url, managedLoader: { nil })
            try store.save(OrganizationProfile(name: "Saved"))
            XCTAssertThrowsError(try store.save(OrganizationProfile(name: "Invalid", logoPNG: Data([1, 2, 3]))))
            XCTAssertEqual(try OrganizationProfile.decode(Data(contentsOf: url)).name, "Saved")
        }
    }
    func testPNGNormalizationAndEmbeddedSizeLimit() throws {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 512, pixelsHigh: 512, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        if let bytes = bitmap.bitmapData { memset(bytes, 0, bitmap.bytesPerRow * bitmap.pixelsHigh) }
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        XCTAssertThrowsError(try LogoCodec.validate(data))
        let normalized = try LogoCodec.normalized(data)
        try LogoCodec.validate(normalized)
        XCTAssertThrowsError(try LogoCodec.normalized(Data([0, 1])))
        XCTAssertThrowsError(try LogoCodec.normalized(Data(repeating: 0, count: 8_000_001)))
    }
    func testCustomIconPersistsAndCanBeReset() throws {
        try withURL { url in
            let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 8, pixelsHigh: 8, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
            if let bytes = bitmap.bitmapData { memset(bytes, 255, bitmap.bytesPerRow * bitmap.pixelsHigh) }
            let raw = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            let png = try LogoCodec.normalized(raw)
            let store = BrandingStore(localURL: url, managedLoader: { nil })
            try store.save(OrganizationProfile(name: "Example", logoPNG: png))
            store.reload()
            XCTAssertEqual(store.profile.logoPNG, png)
            var updated = store.profile
            updated.logoPNG = nil
            try store.save(updated)
            store.reload()
            XCTAssertNil(store.profile.logoPNG)
            XCTAssertEqual(store.profile.name, "Example")
        }
    }

    @MainActor func testSetupLayoutAndPreview() throws {
        _ = NSApplication.shared
        try withURL { url in
            let store = BrandingStore(localURL: url, managedLoader: { nil })
            try store.save(OrganizationProfile(name: "Example Company", supportEmail: "support@example.com"))
            let actions = PreviewActions()
            let editor = OrganizationSetupView(store: store, permissionStatus: NSTextField(wrappingLabelWithString: "Notification status appears here."), target: actions, enable: #selector(PreviewActions.enable), test: #selector(PreviewActions.test))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 740), styleMask: [.titled], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: .aqua)
            let content = try XCTUnwrap(window.contentView)
            content.wantsLayer = true
            content.layer?.backgroundColor = NSColor(white: 0.96, alpha: 1).cgColor
            let scroll = editor.scrollableContent(); content.addSubview(scroll)
            NSLayoutConstraint.activate([
                scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
                scroll.topAnchor.constraint(equalTo: content.topAnchor), scroll.bottomAnchor.constraint(equalTo: content.bottomAnchor)
            ])
            content.layoutSubtreeIfNeeded()
            XCTAssertGreaterThan(editor.view.frame.height, 500)
            XCTAssertGreaterThan(editor.view.frame.width, 500)
            for item in editor.view.arrangedSubviews {
                XCTAssertGreaterThan(item.frame.height, 0)
                XCTAssertGreaterThan(item.frame.width, 0)
            }
            if let bitmap = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
                content.cacheDisplay(in: content.bounds, to: bitmap)
                try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "/tmp/organization-setup-preview.png"))
            }
            window.orderOut(nil)
        }
    }

    func testBoundedImportRejectsSymlink() throws {
        try withURL { url in
            try Data(repeating: 65, count: 20).write(to: url)
            XCTAssertThrowsError(try BrandingStore.read(url, limit: 19))
            let link = url.appendingPathExtension("link")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: url)
            XCTAssertThrowsError(try BrandingStore.read(link, limit: 20))
        }
    }
}

private final class PreviewActions: NSObject {
    @objc func enable() {}
    @objc func test() {}
}
