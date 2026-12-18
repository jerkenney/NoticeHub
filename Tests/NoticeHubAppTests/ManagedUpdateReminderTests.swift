import XCTest
import UserNotifications
import AlertCore
@testable import NoticeHubApp

final class ManagedUpdateReminderTests: XCTestCase {
    func testOnlyExplicitPermissionRejectionReleasesTheDailyClaim() {
        let denied = UNError.Code.notificationsNotAllowed.rawValue
        XCTAssertTrue(ManagedUpdatesMonitor.isExplicitPermissionRejection(
            NSError(domain: UNErrorDomain, code: denied)
        ))
        for error in [
            NSError(domain: NSCocoaErrorDomain, code: denied),
            NSError(domain: UNErrorDomain, code: UNError.Code.notificationInvalidNoDate.rawValue),
            NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)
        ] {
            XCTAssertFalse(ManagedUpdatesMonitor.isExplicitPermissionRejection(error))
        }
    }
}

extension ManagedUpdateReminderTests {
    @MainActor
    func testInboxOpenAndExactOpenEachRequestOneRefresh() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let history = NoticeHistory(file: directory.appendingPathComponent("history.json"))
        try history.observeManagedUpdates(.available(["Notion"]))
        var refreshes = 0
        let inbox = NoticeHistoryWindow(history: history, refreshManagedUpdates: { refreshes += 1 }, onClose: {})

        XCTAssertFalse(inbox.prepareToOpen())
        XCTAssertEqual(refreshes, 1)
        XCTAssertNil(inbox.selection)
        XCTAssertTrue(try XCTUnwrap(history.exact(ManagedUpdateNotice.alert)).isUnread)

        XCTAssertTrue(inbox.prepareToOpen(exact: ManagedUpdateNotice.alert))
        XCTAssertEqual(refreshes, 2)
        XCTAssertEqual(inbox.selection, ManagedUpdateNotice.id)
        XCTAssertFalse(try XCTUnwrap(history.exact(ManagedUpdateNotice.alert)).isUnread)

        XCTAssertFalse(inbox.prepareToOpen())
        XCTAssertEqual(refreshes, 3)
    }
}
