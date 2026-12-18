import UserNotifications
import XCTest
@testable import NoticeHubApp

final class NoticeOpenActionTests: XCTestCase {
    func testViewDetailsRequestsRealForegroundHandoff() {
        let action = NoticeOpenAction.details
        XCTAssertEqual(action.identifier, "notice.viewDetails")
        XCTAssertTrue(action.options.contains(.foreground))
        XCTAssertTrue(action.options.contains(.authenticationRequired))
    }
}
