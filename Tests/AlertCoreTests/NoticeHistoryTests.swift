import Foundation
import XCTest
@testable import AlertCore

final class NoticeHistoryTests: XCTestCase {
    private let maintenance = Alert(id: "pilot-maintenance", title: "Mac maintenance tonight",
                                    message: "Save your work before 10 p.m.")
    private func fixture(_ body: (URL, NoticeHistory) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("history.json")
        try body(file, NoticeHistory(file: file))
    }

    func testPersistAndMarkReadWithoutReordering() throws {
        try fixture { file, store in
            XCTAssertTrue(try store.entries().isEmpty)
            let t = Date(timeIntervalSince1970: 100)
            try store.record(maintenance, now: t)
            let reopened = NoticeHistory(file: file)
            XCTAssertEqual(try reopened.exact(maintenance)?.receivedAt, t)
            XCTAssertNil(try reopened.exact(maintenance)?.readAt)
            let read = Date(timeIntervalSince1970: 120)
            try reopened.markRead(maintenance, now: read)
            XCTAssertEqual(try store.exact(maintenance)?.readAt, read)
            let dirAttrs = try FileManager.default.attributesOfItem(atPath: file.deletingLastPathComponent().path)
            let fileAttrs = try FileManager.default.attributesOfItem(atPath: file.path)
            XCTAssertEqual((dirAttrs[.posixPermissions] as? NSNumber)?.intValue, 0o700)
            XCTAssertEqual((fileAttrs[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        }
    }

    func testIdenticalNoticePreservesOriginalTimestampAndReadState() throws {
        try fixture { _, store in
            let t = Date(timeIntervalSince1970: 100)
            let r = Date(timeIntervalSince1970: 110)
            try store.record(maintenance, now: t)
            try store.markRead(maintenance, now: r)
            try store.record(maintenance, now: Date(timeIntervalSince1970: 150))
            XCTAssertEqual(try store.entries().count, 1)
            XCTAssertEqual(try store.exact(maintenance)?.receivedAt, t)
            XCTAssertEqual(try store.exact(maintenance)?.readAt, r)
        }
    }

    func testStaleBannerCannotMarkReplacementRead() throws {
        try fixture { _, store in
            try store.record(maintenance)
            var replacement = maintenance
            replacement.message = "Maintenance moved to tomorrow."
            try store.record(replacement)
            XCTAssertNil(try store.exact(maintenance))
            try store.markRead(maintenance)
            XCTAssertNil(try store.exact(replacement)?.readAt)
            XCTAssertEqual(try store.entries().first?.alert, replacement)
        }
    }

    func testBoundedHistoryAndExplicitRemoval() throws {
        try fixture { _, store in
            for index in 0...NoticeHistory.capacity {
                var notice = maintenance
                notice.id = "pilot-\(index)"
                try store.record(notice)
            }
            let entries = try store.entries()
            XCTAssertEqual(entries.count, NoticeHistory.capacity)
            XCTAssertEqual(entries.first?.id, "pilot-\(NoticeHistory.capacity)")
            XCTAssertFalse(entries.contains { $0.id == "pilot-0" })
            try store.remove(id: "pilot-1")
            XCTAssertFalse(try store.entries().contains { $0.id == "pilot-1" })
        }
    }

    func testInvalidNoticeAndUnreadableSnapshotAreNotSilentlyAccepted() throws {
        try fixture { file, store in
            var bad = maintenance
            bad.id = "invalid/id"
            XCTAssertThrowsError(try store.record(bad))
            try store.record(maintenance)
            let corrupt = Data("not a history".utf8)
            try corrupt.write(to: file)
            XCTAssertThrowsError(try store.entries())
            XCTAssertThrowsError(try store.record(maintenance))
            XCTAssertEqual(try Data(contentsOf: file), corrupt)
        }
    }
}

extension NoticeHistoryTests {
    func testLegacyV1HistoryCanBeReopenedWithoutLosingIndependentState() throws {
        try fixture { file, store in
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let legacy = """
            {"version":1,"entries":[{"alert":{"id":"legacy","title":"Legacy","message":"Body","severity":"info","action":"acknowledge"},"receivedAt":10,"readAt":11,"acknowledgedAt":12}]}
            """
            try Data(legacy.utf8).write(to: file)
            let row = try XCTUnwrap(store.entries().first)
            XCTAssertEqual(row.readAt, Date(timeIntervalSinceReferenceDate: 11))
            XCTAssertEqual(row.acknowledgedAt, Date(timeIntervalSinceReferenceDate: 12))
            XCTAssertFalse(row.isUnread)
        }
    }

    func testIdempotentAcknowledgmentDoesNotOverwriteReadDate() throws {
        try fixture { _, store in
            let first = Date(timeIntervalSince1970: 100)
            let second = Date(timeIntervalSince1970: 200)
            try store.record(maintenance, now: first)
            try store.markRead(maintenance, now: first)
            try store.acknowledge(maintenance, now: second)
            try store.acknowledge(maintenance, now: second.addingTimeInterval(100))
            let entry = try XCTUnwrap(store.exact(maintenance))
            XCTAssertEqual(entry.readAt, first)
            XCTAssertEqual(entry.acknowledgedAt, second)
        }
    }
}

extension NoticeHistoryTests {
    func testResolutionIsRetainedAndDoesNotPretendTheNoticeWasReadOrAcknowledged() throws {
        try fixture { file, store in
            let t = Date(timeIntervalSince1970: 100)
            let resolved = t.addingTimeInterval(50)
            try store.observeManagedUpdates(.available(["Notion"]), now: t)
            try store.observeManagedUpdates(.available([]), now: resolved)
            let reopened = NoticeHistory(file: file)
            try reopened.observeManagedUpdates(.available([]), now: resolved.addingTimeInterval(5))
            let item = try XCTUnwrap(reopened.exact(ManagedUpdateNotice.alert))
            XCTAssertEqual(item.receivedAt, t)
            XCTAssertEqual(item.resolvedAt, resolved)
            XCTAssertNil(item.readAt)
            XCTAssertNil(item.acknowledgedAt)
            XCTAssertFalse(item.isUnread)
            XCTAssertFalse(NoticeFilter(status: .unread).matches(item))
            XCTAssertTrue(NoticeFilter(status: .resolved, category: .update).matches(item))
            XCTAssertThrowsError(try reopened.acknowledge(item.alert))
            try reopened.markRead(item.alert, now: resolved.addingTimeInterval(6))
            XCTAssertNotNil(try reopened.exact(item.alert)?.readAt)
            XCTAssertEqual(try reopened.exact(item.alert)?.resolvedAt, resolved)
        }
    }

    func testManagedUpdatesOnlyResolveOnSuccessfulEmptyReadAndDoNotCreateEmptyHistory() throws {
        try fixture { _, store in
            try store.observeManagedUpdates(.available([]))
            try store.observeManagedUpdates(.unavailable)
            XCTAssertTrue(try store.entries().isEmpty)
            try store.observeManagedUpdates(.available(["Notion"]))
            try store.observeManagedUpdates(.unavailable)
            let item = try XCTUnwrap(store.exact(ManagedUpdateNotice.alert))
            XCTAssertTrue(item.isUnread)
            XCTAssertFalse(item.isResolved)
        }
    }

    func testPendingUpdatesReopenTheRollingManagedRowWithoutChangingOtherNotices() throws {
        try fixture { _, store in
            let t = Date(timeIntervalSince1970: 100)
            try store.record(maintenance, now: t)
            try store.observeManagedUpdates(.available(["Notion"]), now: t)
            try store.markRead(ManagedUpdateNotice.alert, now: t)
            try store.observeManagedUpdates(.available(["Notion", "1Password"]), now: t.addingTimeInterval(1))
            XCTAssertEqual(try store.exact(ManagedUpdateNotice.alert)?.readAt, t)
            try store.observeManagedUpdates(.available([]), now: t)
            try store.observeManagedUpdates(.available(["1Password"]), now: t.addingTimeInterval(10))
            let item = try XCTUnwrap(store.exact(ManagedUpdateNotice.alert))
            XCTAssertEqual(try store.entries().count, 2)
            XCTAssertTrue(item.isUnread)
            XCTAssertNil(item.resolvedAt)
            XCTAssertEqual(item.receivedAt, t.addingTimeInterval(10))
            XCTAssertFalse(try XCTUnwrap(store.exact(maintenance)).isResolved)
        }
    }

    func testResolutionDoesNotEraseAnExistingAcknowledgment() throws {
        try fixture { _, store in
            let t = Date(timeIntervalSince1970: 100)
            try store.record(maintenance, now: t)
            try store.acknowledge(maintenance, now: t)
            try store.resolve(id: maintenance.id, now: t.addingTimeInterval(20))
            let item = try XCTUnwrap(store.exact(maintenance))
            XCTAssertEqual(item.acknowledgedAt, t)
            XCTAssertEqual(item.readAt, t)
            XCTAssertEqual(item.resolvedAt, t.addingTimeInterval(20))
        }
    }
}

extension NoticeHistoryTests {
    func testAcceptedReminderKeepsOneRowAndOneUnreadInBothConsumers() throws {
        try fixture { file, store in
            let start = Date(timeIntervalSince1970: 100)
            let later = start.addingTimeInterval(24 * 3600)
            try store.observeManagedUpdates(.available(["Notion"]), now: start)
            XCTAssertFalse(try store.applyAcceptedManagedReminder(receivedAt: start, submittedAt: later))
            XCTAssertEqual(NoticeHistory.unreadCount(in: try store.entries()), 1)

            try store.acknowledge(ManagedUpdateNotice.alert, now: start.addingTimeInterval(10))
            XCTAssertEqual(NoticeHistory.unreadCount(in: try store.entries()), 0)
            try store.observeManagedUpdates(.available(["Notion"]), now: later)
            XCTAssertEqual(NoticeHistory.unreadCount(in: try store.entries()), 0, "Refresh alone never resets a read")
            XCTAssertTrue(try store.applyAcceptedManagedReminder(receivedAt: start, submittedAt: later))
            let cliHistory = NoticeHistory(file: file)
            let row = try XCTUnwrap(cliHistory.exact(ManagedUpdateNotice.alert))
            XCTAssertEqual(try cliHistory.entries().count, 1)
            XCTAssertEqual(NoticeHistory.unreadCount(in: try cliHistory.entries()), 1)
            XCTAssertTrue(NoticeFilter(status: .unread).matches(row))
            XCTAssertEqual(row.receivedAt, start)
            XCTAssertNotNil(row.acknowledgedAt)

            try store.markRead(row.alert, now: later.addingTimeInterval(1))
            XCTAssertEqual(NoticeHistory.unreadCount(in: try cliHistory.entries()), 0)
        }
    }

    func testAcceptedReminderDoesNotUndoReopeningAReadRowWhileSubmissionWasInFlight() throws {
        try fixture { _, store in
            let start = Date(timeIntervalSince1970: 100)
            let submission = start.addingTimeInterval(10)
            let opened = submission.addingTimeInterval(1)
            try store.observeManagedUpdates(.available(["Notion"]), now: start)
            try store.markRead(ManagedUpdateNotice.alert, now: start.addingTimeInterval(1))
            try store.markRead(ManagedUpdateNotice.alert, now: opened)
            XCTAssertFalse(try store.applyAcceptedManagedReminder(receivedAt: start, submittedAt: submission))
            XCTAssertEqual(try store.exact(ManagedUpdateNotice.alert)?.readAt, opened)
        }
    }

    func testAcceptedReminderCannotRestoreAResolvedOrReopenedRevision() throws {
        try fixture { _, store in
            let start = Date(timeIntervalSince1970: 100)
            let submission = start.addingTimeInterval(10)
            try store.observeManagedUpdates(.available(["Notion"]), now: start)
            try store.markRead(ManagedUpdateNotice.alert, now: start.addingTimeInterval(5))
            try store.observeManagedUpdates(.available([]), now: submission.addingTimeInterval(1))
            XCTAssertFalse(try store.applyAcceptedManagedReminder(receivedAt: start, submittedAt: submission))
            XCTAssertTrue(try XCTUnwrap(store.exact(ManagedUpdateNotice.alert)).isResolved)
            try store.observeManagedUpdates(.available(["1Password"]), now: submission.addingTimeInterval(2))
            try store.markRead(ManagedUpdateNotice.alert, now: submission.addingTimeInterval(3))
            XCTAssertFalse(try store.applyAcceptedManagedReminder(receivedAt: start, submittedAt: submission))
            XCTAssertFalse(try XCTUnwrap(store.exact(ManagedUpdateNotice.alert)).isUnread)
        }
    }
}
