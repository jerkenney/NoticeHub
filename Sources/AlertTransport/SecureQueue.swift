import Foundation
import Darwin
import AlertCore

public enum QueueError: Error { case unsafePath, io, full, noConsoleUser, rootRequired }

/// Filesystem authentication: every ancestor and opened object must be root owned,
/// not group/world writable, have no extended ACL, and never follow symlinks.
/// Root is the trust boundary; this does not distinguish MDM from another root process.
public enum SecureQueue {
    public static let path = "/Library/NoticeHub/com.cletechguy.noticehub/Queue"
    public static let maximumEntries = 128

    public static func consoleUser() throws -> uid_t {
        var info = stat()
        guard lstat("/dev/console", &info) == 0, info.st_uid >= 500,
              let entry = getpwuid(info.st_uid), String(cString: entry.pointee.pw_name) != "_mbsetupuser" else {
            throw QueueError.noConsoleUser
        }
        return info.st_uid
    }

    static func check(_ fd: Int32, directory: Bool, owner: uid_t = 0) throws {
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_uid == owner, info.st_mode & 0o022 == 0,
              info.st_mode & S_IFMT == (directory ? S_IFDIR : S_IFREG),
              directory || info.st_nlink == 1 else { throw QueueError.unsafePath }
        guard let acl = acl_get_fd_np(fd, ACL_TYPE_EXTENDED) else {
            // Darwin returns ENOENT for an opened vnode with no extended ACL.
            guard errno == ENOENT else { throw QueueError.unsafePath }
            return
        }
        defer { acl_free(UnsafeMutableRawPointer(acl)) }
        var entry: acl_entry_t?
        guard acl_valid(acl) == 0, acl_get_entry(acl, Int32(ACL_FIRST_ENTRY.rawValue), &entry) == -1, errno == EINVAL else { throw QueueError.unsafePath }
    }

    static func directory(at parent: Int32, name: String, create: Bool) throws -> Int32 {
        if create, mkdirat(parent, name, 0o755) != 0, errno != EEXIST { throw QueueError.io }
        let fd = openat(parent, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw QueueError.unsafePath }
        do { try check(fd, directory: true); return fd }
        catch { close(fd); throw error }
    }

    /// Optional MDM branding shares the root-owned installation directory, not the alert inbox.
    public static func managedOrganizationData(limit: Int) throws -> Data? {
        var fd = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { throw QueueError.io }
        defer { close(fd) }
        for component in ["Library", "NoticeHub", "com.cletechguy.noticehub"] {
            var info = stat()
            if fstatat(fd, component, &info, AT_SYMLINK_NOFOLLOW) != 0 {
                if errno == ENOENT { return nil }
                throw QueueError.unsafePath
            }
            let next = try directory(at: fd, name: component, create: false)
            close(fd); fd = next
        }
        var info = stat()
        if fstatat(fd, "organization.json", &info, AT_SYMLINK_NOFOLLOW) != 0 {
            if errno == ENOENT { return nil }
            throw QueueError.unsafePath
        }
        return try readFile(fd, "organization.json", limit: limit)
    }

    static func rootDirectory() throws -> Int32 {
        var fd = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { throw QueueError.io }
        do {
            // Root itself is the system trust anchor; every child descriptor is checked.
            var info = stat()
            guard fstat(fd, &info) == 0, info.st_uid == 0, info.st_mode & 0o022 == 0 else { throw QueueError.unsafePath }
            for component in ["Library", "NoticeHub", "com.cletechguy.noticehub", "Queue"] {
                let next = try directory(at: fd, name: component, create: false)
                close(fd); fd = next
            }
            return fd
        } catch { close(fd); throw error }
    }

    static func names(_ fd: Int32) throws -> [String] {
        // Open a new description, not dup: enumeration must not share the offset.
        let copy = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW)
        guard copy >= 0 else { throw QueueError.io }
        guard let dir = fdopendir(copy) else { close(copy); throw QueueError.io }
        defer { closedir(dir) }
        var result: [String] = []
        while let entry = readdir(dir) {
            let name = withUnsafePointer(to: &entry.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(entry.pointee.d_namlen) + 1) { String(cString: $0) }
            }
            if name.hasSuffix(".json") {
                result.append(name)
                guard result.count <= maximumEntries else { throw QueueError.full }
            }
        }
        return result.sorted()
    }

    static func readFile(_ parent: Int32, _ name: String, limit: Int, owner: uid_t = 0) throws -> Data {
        let fd = openat(parent, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw QueueError.unsafePath }
        defer { close(fd) }
        try check(fd, directory: false, owner: owner)
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_size >= 0, info.st_size <= limit else { throw QueueError.unsafePath }
        var bytes = [UInt8](repeating: 0, count: limit + 1)
        var total = 0
        while total < bytes.count {
            let count = bytes.withUnsafeMutableBytes { buffer in
                Darwin.read(fd, buffer.baseAddress!.advanced(by: total), buffer.count - total)
            }
            if count == 0 { break }
            if count < 0 { if errno == EINTR { continue }; throw QueueError.io }
            total += count
        }
        guard total <= limit else { throw QueueError.unsafePath }
        return Data(bytes.prefix(total))
    }

    static func atomicWrite(_ parent: Int32, name: String, data: Data) throws {
        let temporary = ".pending-\(UUID().uuidString)"
        let fd = openat(parent, temporary, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o644)
        guard fd >= 0 else { throw QueueError.io }
        defer { close(fd); unlinkat(parent, temporary, 0) }
        guard fchmod(fd, 0o644) == 0 else { throw QueueError.io }
        try check(fd, directory: false)
        try data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let n = Darwin.write(fd, bytes.baseAddress!.advanced(by: offset), bytes.count - offset)
                if n < 0, errno == EINTR { continue }
                guard n > 0 else { throw QueueError.io }
                offset += n
            }
        }
        guard fsync(fd) == 0, renameat(parent, temporary, parent, name) == 0 else { throw QueueError.io }
    }

    public static func submit(_ command: Command, userID: uid_t) throws -> UUID {
        guard getuid() == 0, geteuid() == 0 else { throw QueueError.rootRequired }
        _ = try command.encoded()
        guard try consoleUser() == userID else { throw QueueError.noConsoleUser }
        let root = try rootDirectory(); defer { close(root) }
        let lock = openat(root, ".lock", O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK, 0o600)
        guard lock >= 0 else { throw QueueError.io }; defer { close(lock) }
        try check(lock, directory: false)
        guard flock(lock, LOCK_EX | LOCK_NB) == 0 else { throw QueueError.io }
        defer { flock(lock, LOCK_UN) }
        let user = try directory(at: root, name: String(userID), create: true); defer { close(user) }
        let now = Date()
        for name in try names(user) {
            let envelope = try Envelope.decode(readFile(user, name, limit: Envelope.maximumBytes))
            if envelope.expiresAt <= now { guard unlinkat(user, name, 0) == 0 else { throw QueueError.io } }
        }
        guard try names(user).count < maximumEntries else { throw QueueError.full }
        var previous: UInt64 = 0
        var info = stat()
        if fstatat(root, ".sequence", &info, AT_SYMLINK_NOFOLLOW) == 0 {
            let data = try readFile(root, ".sequence", limit: 32)
            guard let string = String(data: data, encoding: .utf8), let value = UInt64(string), value < UInt64.max else { throw QueueError.unsafePath }
            previous = value
        } else if errno != ENOENT { throw QueueError.io }
        let sequence = max(previous + 1, UInt64(now.timeIntervalSince1970 * 1_000_000))
        let envelope = Envelope(sequence: sequence, userID: userID, command: command, now: now)
        try envelope.validate(userID: userID, now: now)
        try atomicWrite(root, name: ".sequence", data: Data(String(sequence).utf8))
        guard try consoleUser() == userID else { throw QueueError.noConsoleUser }
        let filename = String(format: "%020llu", sequence) + "-" + envelope.requestID.uuidString + ".json"
        try atomicWrite(user, name: filename, data: envelope.encoded())
        return envelope.requestID
    }

    public static func pending(userID: uid_t, after sequence: UInt64) throws -> [Envelope] {
        guard getuid() == userID, userID >= 500, try consoleUser() == userID else { throw QueueError.noConsoleUser }
        let root = try rootDirectory(); defer { close(root) }
        var info = stat()
        if fstatat(root, String(userID), &info, AT_SYMLINK_NOFOLLOW) != 0, errno == ENOENT { return [] }
        let user = try directory(at: root, name: String(userID), create: false); defer { close(user) }
        var result: [Envelope] = []
        for name in try names(user) {
            let envelope = try Envelope.decode(readFile(user, name, limit: Envelope.maximumBytes))
            // Expired root-authored entries are ignored until the next root submission prunes them.
            if envelope.expiresAt <= Date() { continue }
            try envelope.validate(userID: userID)
            let expected = String(format: "%020llu", envelope.sequence) + "-" + envelope.requestID.uuidString + ".json"
            guard name == expected else { throw QueueError.unsafePath }
            if envelope.sequence > sequence { result.append(envelope) }
        }
        return result.sorted { $0.sequence < $1.sequence }
    }
}
