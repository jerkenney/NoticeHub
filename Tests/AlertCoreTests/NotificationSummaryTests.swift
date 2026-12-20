import Foundation
import XCTest
@testable import AlertCore

final class NotificationSummaryTests: XCTestCase {
    func testSummaryAffectsOnlyBannerBody() throws {
        let details = "Line one.\n\nLine two."
        let command = try CommandArguments.parse([
            "send", "incident-1", "Service disruption", details, "warning", "acknowledge",
            "--summary", "Mail may be delayed.", "--category", "systemDown"
        ])
        let alert = try Command.decode(command.encoded()).alert
        XCTAssertEqual(alert.notificationBody, "Mail may be delayed.")
        XCTAssertEqual(alert.message, details)
        XCTAssertEqual(alert.category, .systemDown)
        XCTAssertEqual(alert.subtitle, "")
        XCTAssertEqual(try command.encoded(), try command.encoded())
    }

    func testOmissionPreservesLegacyEncodingAndBehavior() throws {
        let command = try CommandArguments.parse(["send", "incident-1", "Service disruption", "Full body"])
        XCTAssertNil(command.alert.summary)
        XCTAssertEqual(command.alert.notificationBody, "Full body")
        let content = try JSONSerialization.jsonObject(with: command.encoded()) as? [String: Any]
        let alert = try XCTUnwrap(content?["alert"] as? [String: Any])
        XCTAssertNil(alert["summary"])
    }

    func testRejectsInvalidSummariesAndOversizedCommand() throws {
        let base = ["send", "incident-1", "Service disruption", "Full body"]
        for summary in ["", " \n ", "nul\0here", String(repeating: "a", count: 201),
                        "a" + String(repeating: "\u{301}", count: 400)] {
            XCTAssertThrowsError(try CommandArguments.parse(base + ["--summary", summary]))
        }
        XCTAssertThrowsError(try CommandArguments.parse(base + ["--summary"]))
        XCTAssertThrowsError(try CommandArguments.parse(base + ["--summary", "--show-severity"]))
        XCTAssertThrowsError(try CommandArguments.parse(base + ["--summary", "One", "--summary", "Two"]))
        let oversized = try CommandArguments.parse(["send", "incident-1", "Title",
            String(repeating: "\u{1}", count: 1900), "--summary", String(repeating: "\u{1}", count: 200)])
        XCTAssertThrowsError(try oversized.encoded())
        let invalidIncoming = #"{"version":1,"operation":"send","alert":{"id":"safe","title":"Title","message":"Body","summary":"","severity":"info","action":"acknowledge"}}"#
        XCTAssertThrowsError(try Command.decode(Data(invalidIncoming.utf8)))
    }

    func testLegacyHistoryAndSameIDReplacement() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = directory.appendingPathComponent("history.json")
        let history = NoticeHistory(file: file)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let legacy = #"{"version":1,"entries":[{"alert":{"id":"incident-1","title":"Service disruption","message":"Full body","severity":"info","action":"acknowledge"},"receivedAt":1,"readAt":2,"acknowledgedAt":3}]}"#
        try Data(legacy.utf8).write(to: file)
        let entry = try XCTUnwrap(history.entries().first)
        XCTAssertNil(entry.alert.summary)
        XCTAssertNotNil(entry.acknowledgedAt)
        XCTAssertEqual(NoticeHistory.unreadCount(in: try history.entries()), 0)
        var replacement = entry.alert
        replacement.summary = "New summary"
        try history.record(replacement)
        XCTAssertNil(try history.exact(entry.alert))
        XCTAssertEqual(NoticeHistory.unreadCount(in: try history.entries()), 1)
        try history.markRead(replacement)
        try history.record(replacement)
        XCTAssertEqual(try history.entries().count, 1)
        XCTAssertEqual(NoticeHistory.unreadCount(in: try history.entries()), 0)
        XCTAssertEqual(try history.exact(replacement)?.alert.message, "Full body")
    }
}
