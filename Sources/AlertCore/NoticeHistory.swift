import Foundation

public struct NoticeEntry: Codable, Equatable, Identifiable {
    public let alert: Alert
    public let receivedAt: Date
    public fileprivate(set) var readAt: Date?
    public fileprivate(set) var acknowledgedAt: Date?
    public fileprivate(set) var resolvedAt: Date?
    public var isResolved: Bool { resolvedAt != nil }
    public var id: String { alert.id }
    public var category: NoticeCategory {
        alert.category ?? (alert.action == .softwareUpdate ? .update : .general)
    }
    public var isUnread: Bool { readAt == nil && !isResolved }
}

/// Local presentation state, not an audit log or a source of executable actions.
public struct NoticeHistory {
    public static let capacity = 50
    public static func unreadCount(in entries: [NoticeEntry]) -> Int { entries.lazy.filter(\.isUnread).count }
    private static let maxBytes = 2_000_000
    private struct Snapshot: Codable {
        let version: Int
        let entries: [NoticeEntry]
    }
    private let file: URL
    public init(file: URL) { self.file = file }

    public init(homeDirectory: URL, bundleIdentifier: String) {
        file = homeDirectory
            .appendingPathComponent("Library/Application Support", isDirectory: true)
            .appendingPathComponent(bundleIdentifier + ".notice-history", isDirectory: true)
            .appendingPathComponent("history.json")
    }

    public func entries() throws -> [NoticeEntry] {
        let handle: FileHandle
        do {
            handle = try FileHandle(forReadingFrom: file)
        } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
            return []
        }
        defer { try? handle.close() }
        let data = try handle.read(upToCount: Self.maxBytes + 1) ?? Data()
        guard data.count <= Self.maxBytes else { throw InputError.invalid }
        let snapshot = try JSONDecoder().decode(Snapshot.self, from: data)
        guard snapshot.version == 1, snapshot.entries.count <= Self.capacity,
              Set(snapshot.entries.map(\.id)).count == snapshot.entries.count else { throw InputError.invalid }
        for entry in snapshot.entries { try entry.alert.validate() }
        return snapshot.entries
    }

    public func record(_ alert: Alert, now: Date = Date()) throws {
        try alert.validate()
        try change { items in
            if items.contains(where: { $0.alert == alert && !$0.isResolved }) { return }
            items.removeAll { $0.id == alert.id }
            items.insert(NoticeEntry(alert: alert, receivedAt: now, readAt: nil), at: 0)
            if items.count > Self.capacity { items.removeLast() }
        }
    }

    /// An exact payload, not just its ID, is required for user actions.
    public func exact(_ alert: Alert) throws -> NoticeEntry? {
        try entries().first { $0.alert == alert }
    }

    public func markRead(_ alert: Alert, now: Date = Date()) throws {
        try change { items in
            guard let index = items.firstIndex(where: { $0.alert == alert }) else { return }
            if let previous = items[index].readAt {
                // Viewing the rolling row again should beat a concurrent reminder.
                guard alert == ManagedUpdateNotice.alert, now > previous else { return }
            }
            items[index].readAt = now
        }
    }

    public func acknowledge(_ alert: Alert, now: Date = Date()) throws {
        try change { items in
            guard alert.action == .acknowledge, let index = items.firstIndex(where: { $0.alert == alert }),
                  !items[index].isResolved else { throw InputError.invalid }
            if items[index].acknowledgedAt == nil {
                items[index].readAt = items[index].readAt ?? now
                items[index].acknowledgedAt = now
            }
        }
    }

    public func resolve(id: String, now: Date = Date()) throws {
        try change { items in
            guard let index = items.firstIndex(where: { $0.id == id }), !items[index].isResolved else { return }
            items[index].resolvedAt = now
        }
    }

    public func remove(id: String) throws {
        try change { $0.removeAll { $0.id == id } }
    }

    /// Database errors are not evidence of completion. Opening history and scheduled
    /// checks use the same transition; only the scheduler may issue a reminder.
    public func observeManagedUpdates(_ snapshot: ManagedUpdatesSnapshot, now: Date = Date()) throws {
        guard case .available(let names) = snapshot else { return }
        if names.isEmpty { try resolve(id: ManagedUpdateNotice.id, now: now) }
        else { try record(ManagedUpdateNotice.alert, now: now) }
    }

    /// A new accepted daily reminder can make the same rolling row unread again.
    /// Never undo a read that happened while macOS was accepting the request, or
    /// update a row that resolved or reopened while the request was in flight.
    @discardableResult
    public func applyAcceptedManagedReminder(receivedAt: Date, submittedAt: Date) throws -> Bool {
        var changed = false
        try change { items in
            guard let index = items.firstIndex(where: { $0.alert == ManagedUpdateNotice.alert }),
                  items[index].receivedAt == receivedAt, !items[index].isResolved,
                  let readAt = items[index].readAt, readAt < submittedAt else { return }
            items[index].readAt = nil
            changed = true
        }
        return changed
    }

    private func change(_ mutate: (inout [NoticeEntry]) throws -> Void) throws {
        let original = try entries()
        var updated = original
        try mutate(&updated)
        if updated != original { try save(updated) }
    }

    private func save(_ entries: [NoticeEntry]) throws {
        let bytes = try JSONEncoder().encode(Snapshot(version: 1, entries: entries))
        guard bytes.count <= Self.maxBytes else { throw InputError.invalid }
        let directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        // The directory is private to the user before the atomic write takes place.
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        try bytes.write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}

public struct NoticeFilter: Equatable {
    public enum Status: String, CaseIterable {
        case all = "All notices", unread = "Unread", acknowledged = "Acknowledged", resolved = "Resolved"
    }
    public var status: Status
    public var category: NoticeCategory?

    public init(status: Status = .all, category: NoticeCategory? = nil) {
        self.status = status
        self.category = category
    }

    public func matches(_ entry: NoticeEntry) -> Bool {
        if let category, entry.category != category { return false }
        switch status {
        case .all: return true
        case .unread: return entry.isUnread
        case .acknowledged: return entry.acknowledgedAt != nil
        case .resolved: return entry.isResolved
        }
    }
}
