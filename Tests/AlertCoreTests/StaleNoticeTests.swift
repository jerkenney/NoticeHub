import Foundation
import XCTest
@testable import AlertCore

final class StaleNoticeTests: XCTestCase {
    // Round-trip the same bytes the app stores in notification userInfo.
    private func response(_ action: AlertAction) throws -> Alert {
        let command = try CommandArguments.parse([
            "send", "fixture-1", "Maintenance", "Details", "info", action.rawValue,
            "--summary", "First summary"
        ])
        return try Command.decode(command.encoded()).alert
    }

    private func history() -> NoticeHistory {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        return NoticeHistory(file: directory.appendingPathComponent("history.json"))
    }

    func testOldDetailsAndAcknowledgmentCannotChangeSummaryReplacement() throws {
        let store = history()
        let old = try response(.acknowledge)
        var current = old
        current.summary = "Revised summary"
        try store.record(old)
        try store.record(current)
        XCTAssertNil(try store.exact(old))
        try store.markRead(old)
        XCTAssertThrowsError(try store.acknowledge(old))
        let row = try XCTUnwrap(store.exact(current))
        XCTAssertTrue(row.isUnread)
        XCTAssertNil(row.acknowledgedAt)
        try store.acknowledge(current)
        XCTAssertNotNil(try store.exact(current)?.acknowledgedAt)
    }

    func testSoftwareUpdateRequiresCurrentUnresolvedHistoryEntry() throws {
        let store = history()
        let old = try response(.softwareUpdate)
        try store.record(old)
        XCTAssertFalse(try XCTUnwrap(store.exact(old)).isResolved)
        XCTAssertThrowsError(try store.acknowledge(old))
        var current = old
        current.summary = "Revised summary"
        try store.record(current)
        XCTAssertNil(try store.exact(old))
        XCTAssertFalse(try XCTUnwrap(store.exact(current)).isResolved)
        try store.resolve(id: current.id)
        XCTAssertTrue(try XCTUnwrap(store.exact(current)).isResolved)
        let previousAction = current
        current.action = .acknowledge
        try store.record(current)
        XCTAssertNil(try store.exact(previousAction))
        XCTAssertTrue(try XCTUnwrap(store.exact(current)).isUnread)
    }

    func testRemovedResponsesCannotRestoreHistory() throws {
        for action in [AlertAction.acknowledge, .softwareUpdate] {
            let store = history()
            let old = try response(action)
            try store.record(old)
            try store.remove(id: old.id)
            XCTAssertNil(try store.exact(old))
            try store.markRead(old)
            XCTAssertThrowsError(try store.acknowledge(old))
            XCTAssertTrue(try store.entries().isEmpty)
        }
    }
}
