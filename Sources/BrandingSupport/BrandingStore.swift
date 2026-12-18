import AppKit
import ImageIO
import UniformTypeIdentifiers
import OrganizationBranding
import AlertTransport

struct BrandingError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

public enum LogoCodec {
    static func source(_ data: Data) throws -> CGImageSource {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) == 1,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width <= 4096, height <= 4096, width * height <= 16_000_000 else {
            throw BrandingError(message: "Choose a single PNG or JPEG image up to 4096 pixels per side and 16 megapixels.")
        }
        return source
    }
    public static func normalized(_ data: Data) throws -> Data {
        guard data.count <= 8_000_000 else { throw BrandingError(message: "The logo exceeds the 8 MB file-size limit.") }
        let source = try source(data)
        guard let type = CGImageSourceGetType(source) as String?, [UTType.png.identifier, UTType.jpeg.identifier].contains(type),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 256
              ] as CFDictionary),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]),
              png.count <= OrganizationProfile.maximumLogoBytes else {
            throw BrandingError(message: "This image cannot be used. Choose a PNG or JPEG logo.")
        }
        return png
    }
    public static func validate(_ data: Data?) throws {
        guard let data else { return }
        guard data.count <= OrganizationProfile.maximumLogoBytes else { throw ProfileError.invalid }
        let source = try source(data)
        guard CGImageSourceGetType(source) as String? == UTType.png.identifier,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, width <= 256,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, height <= 256,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width <= 256, image.height <= 256 else { throw ProfileError.invalid }
    }
}

public final class BrandingStore {
    public private(set) var profile = OrganizationProfile()
    public private(set) var isManaged = false
    public private(set) var message = "Settings apply to this account."
    private let localURL: URL
    private let managedLoader: () throws -> Data?

    public convenience init() {
        self.init(localURL: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NoticeHub", isDirectory: true).appendingPathComponent("organization.json"),
            managedLoader: {
                if let data = try ManagedPreferences.brandingData() { return data }
                return try SecureQueue.managedOrganizationData(limit: OrganizationProfile.maximumBytes)
            })
    }
    init(localURL: URL, managedLoader: @escaping () throws -> Data?) {
        self.localURL = localURL; self.managedLoader = managedLoader; reload()
    }
    public func reload() {
        do {
            if let data = try managedLoader() {
                isManaged = true
                let candidate = try OrganizationProfile.decode(data)
                try LogoCodec.validate(candidate.logoPNG)
                profile = candidate; message = "Branding is managed by your organization."
                return
            }
            isManaged = false
        } catch {
            // Never fall back to user overrides when a managed file is unsafe or invalid.
            isManaged = true; profile = OrganizationProfile()
            message = "The managed branding configuration is invalid. Contact your administrator."
            return
        }
        do {
            if FileManager.default.fileExists(atPath: localURL.path) {
                let candidate = try OrganizationProfile.decode(Self.read(localURL, limit: OrganizationProfile.maximumBytes))
                try LogoCodec.validate(candidate.logoPNG); profile = candidate
            } else { profile = OrganizationProfile() }
            message = "Settings apply to this account."
        } catch {
            profile = OrganizationProfile(); message = "Saved branding could not be read. Import a valid profile or save new settings."
        }
    }
    public func save(_ candidate: OrganizationProfile) throws {
        reload()
        guard !isManaged else { throw BrandingError(message: message) }
        try LogoCodec.validate(candidate.logoPNG)
        let data = try candidate.encoded()
        let folder = localURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try data.write(to: localURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: localURL.path)
        profile = candidate; message = "Organization settings saved."
    }
    /// Explicit file-picker inputs only. Refuse special files, symlinks, and oversized reads.
    public static func read(_ url: URL, limit: Int) throws -> Data {
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { throw BrandingError(message: "The selected file cannot be opened.") }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size >= 0 else {
            throw BrandingError(message: "Choose a regular file within the size limit.")
        }
        guard info.st_size <= limit else {
            throw BrandingError(message: "The selected file exceeds the \(limit.formatted())-byte limit.")
        }
        var bytes = [UInt8](repeating: 0, count: limit + 1)
        var count = 0
        while count < bytes.count {
            let n = bytes.withUnsafeMutableBytes { Darwin.read(fd, $0.baseAddress!.advanced(by: count), $0.count - count) }
            if n == 0 { break }
            if n < 0, errno == EINTR { continue }
            guard n > 0 else { throw BrandingError(message: "The selected file could not be read.") }
            count += n
        }
        guard count <= limit else { throw ProfileError.invalid }
        return Data(bytes.prefix(count))
    }
}
