import Foundation
import SQLite3
import XCTest
@testable import AlertCore

final class ManagedUpdatesPilotFixtureTests: XCTestCase {
    func testPendingListReminderAndResolutionFromAnIsolatedAddigyDatabase() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("noticehub-addigy-fixture-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        let databasePath = directory.appendingPathComponent("state.db").path
        let historyPath = directory.appendingPathComponent("history.json")
        let history = NoticeHistory(file: historyPath)
        let alert = ManagedUpdateNotice.alert
        var database: OpaquePointer?
        let result = sqlite3_open(databasePath, &database)
        defer { if let database { sqlite3_close(database) } }
        XCTAssertEqual(result, SQLITE_OK)
        let connection = try XCTUnwrap(database)
        func write(_ sql: String) throws {
            guard sqlite3_exec(connection, sql, nil, nil, nil) == SQLITE_OK else {
                throw NSError(domain: "ManagedUpdatesPilotFixture", code: Int(sqlite3_errcode(connection)),
                              userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(connection))])
            }
        }
        func check(at instant: Date, path: String) throws -> ManagedUpdatesSnapshot {
            let snapshot = ManagedUpdatesReader.read(databasePath: path)
            try history.observeManagedUpdates(snapshot, now: instant)
            return snapshot
        }
        func persistedUnread() throws -> Int {
            // The inbox and the CLI used by Root3 count the same persisted entries.
            try NoticeHistory.unreadCount(in: NoticeHistory(file: historyPath).entries())
        }

        try write("""
            CREATE TABLE prebuilt_apps (app_name TEXT, version TEXT, status TEXT);
            INSERT INTO prebuilt_apps VALUES
                ('1Password','8.12.44','installed'), ('1Password','8.12.50','pending'),
                ('Notion','7.48.0','installed'), ('Firefox','150.0','PENDING');
            """)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        func local(_ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: day,
                                                             hour: hour, minute: minute)))
        }

        let beforeMorning = try local(17, 8, 59)
        let morning = try local(17, 9)
        let afternoon = try local(17, 13)
        let nextMorning = try local(18, 9)
        let morningSlot = try XCTUnwrap(ManagedUpdateCheckSlot.current(at: morning, calendar: calendar))
        let afternoonSlot = try XCTUnwrap(ManagedUpdateCheckSlot.current(at: afternoon, calendar: calendar))
        let nextMorningSlot = try XCTUnwrap(ManagedUpdateCheckSlot.current(at: nextMorning, calendar: calendar))
        XCTAssertEqual(morningSlot.hour, 9)
        XCTAssertEqual(afternoonSlot.hour, 13)

        // An inbox refresh before the scheduled window updates the list, not the daily allowance.
        XCTAssertNil(ManagedUpdateCheckSlot.current(at: beforeMorning, calendar: calendar))
        XCTAssertEqual(try check(at: beforeMorning, path: databasePath), .available(["1Password", "Firefox"]))
        XCTAssertEqual(try persistedUnread(), 1)
        let first = try XCTUnwrap(history.exact(alert))
        let morningSnapshot = try check(at: morning, path: databasePath)
        XCTAssertTrue(morningSlot.mayNotify(for: morningSnapshot, alreadyNotified: []))
        XCTAssertFalse(try history.applyAcceptedManagedReminder(receivedAt: first.receivedAt, submittedAt: morning))
        XCTAssertEqual(try persistedUnread(), 1)

        try history.markRead(alert, now: morning.addingTimeInterval(60))
        XCTAssertEqual(try persistedUnread(), 0)
        try write("UPDATE prebuilt_apps SET status = 'installed' WHERE app_name = 'Firefox'")
        let afternoonSnapshot = try check(at: afternoon, path: databasePath)
        XCTAssertEqual(afternoonSnapshot, .available(["1Password"]))
        XCTAssertFalse(afternoonSlot.mayNotify(for: afternoonSnapshot, alreadyNotified: [morningSlot.day]))
        XCTAssertEqual(try history.entries().map(\.id), [ManagedUpdateNotice.id])
        XCTAssertEqual(try persistedUnread(), 0)

        let nextSnapshot = try check(at: nextMorning, path: databasePath)
        XCTAssertTrue(nextMorningSlot.mayNotify(for: nextSnapshot, alreadyNotified: [morningSlot.day]))
        XCTAssertTrue(try history.applyAcceptedManagedReminder(receivedAt: first.receivedAt, submittedAt: nextMorning))
        XCTAssertEqual(try persistedUnread(), 1)

        let afterReminder = nextMorning.addingTimeInterval(60)
        XCTAssertEqual(try check(at: afterReminder, path: databasePath + ".missing"), .unavailable)
        XCTAssertEqual(try persistedUnread(), 1, "An unavailable DB must not clear the unread badge")
        try write("UPDATE prebuilt_apps SET status = 'installed' WHERE app_name = '1Password'")
        let empty = try check(at: afterReminder, path: databasePath)
        XCTAssertEqual(empty, .available([]))
        XCTAssertFalse(nextMorningSlot.mayNotify(for: empty, alreadyNotified: []))
        let resolved = try XCTUnwrap(history.exact(alert))
        XCTAssertEqual(resolved.resolvedAt, afterReminder)
        XCTAssertEqual(resolved.receivedAt, first.receivedAt)
        XCTAssertEqual(try persistedUnread(), 0)
    }
}
