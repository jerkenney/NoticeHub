import Foundation
import XCTest
@testable import AlertCore

final class ManagedUpdatesScheduleTests: XCTestCase {
    private func local(_ text: String, zone: String = "America/New_York") -> (Date, Calendar) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return (f.date(from: text)!, calendar)
    }

    private func slot(_ text: String, zone: String = "America/New_York") -> ManagedUpdateCheckSlot? {
        let (date, calendar) = local(text, zone: zone)
        return ManagedUpdateCheckSlot.current(at: date, calendar: calendar)
    }

    func testLocalCheckWindowsAndNoLateCatchUp() {
        XCTAssertNil(slot("2026-12-17 08:59"))
        XCTAssertEqual(slot("2026-12-17 09:00")?.hour, 9)
        XCTAssertEqual(slot("2026-12-17 12:59")?.hour, 9)
        XCTAssertEqual(slot("2026-12-17 13:00")?.hour, 13)
        XCTAssertEqual(slot("2026-12-17 16:59")?.hour, 13)
        XCTAssertNil(slot("2026-12-17 17:00"))
        XCTAssertEqual(slot("2027-03-15 09:00", zone: "America/Los_Angeles")?.hour, 9)
    }

    func testOnlyPendingAndOnlyOneClaimPerLocalDay() throws {
        let morning = try XCTUnwrap(slot("2026-12-17 09:00"))
        let noon = try XCTUnwrap(slot("2026-12-17 13:00"))
        let nextDay = try XCTUnwrap(slot("2026-12-18 09:00"))
        XCTAssertNotEqual(morning.key, noon.key)
        XCTAssertFalse(morning.mayNotify(for: .unavailable, alreadyNotified: []))
        XCTAssertFalse(morning.mayNotify(for: .available([]), alreadyNotified: []))
        XCTAssertTrue(morning.mayNotify(for: .available(["1Password"]), alreadyNotified: []))
        XCTAssertFalse(noon.mayNotify(for: .available(["Notion"]), alreadyNotified: [morning.day]))
        XCTAssertTrue(nextDay.mayNotify(for: .available(["Notion"]), alreadyNotified: [morning.day]))
    }

    func testSameInstantUsesLocalWindowAndLocalDay() throws {
        let (instant, eastern) = local("2026-12-17 09:00")
        let (_, pacific) = local("2026-12-17 06:00", zone: "America/Los_Angeles")
        let (_, tokyo) = local("2026-12-17 23:00", zone: "Asia/Tokyo")
        let (_, auckland) = local("2026-12-18 03:00", zone: "Pacific/Auckland")

        let morning = try XCTUnwrap(ManagedUpdateCheckSlot.current(at: instant, calendar: eastern))
        XCTAssertEqual(morning.hour, 9)
        XCTAssertNil(ManagedUpdateCheckSlot.current(at: instant, calendar: pacific))
        XCTAssertNil(ManagedUpdateCheckSlot.current(at: instant, calendar: tokyo))
        XCTAssertNil(ManagedUpdateCheckSlot.current(at: instant, calendar: auckland))

        let (nextInstant, _) = local("2026-12-17 16:00")
        let pacificAfternoon = try XCTUnwrap(ManagedUpdateCheckSlot.current(at: nextInstant, calendar: pacific))
        let aucklandMorning = try XCTUnwrap(ManagedUpdateCheckSlot.current(at: nextInstant, calendar: auckland))
        XCTAssertEqual(pacificAfternoon.hour, 13)
        XCTAssertEqual(aucklandMorning.hour, 9)
        XCTAssertNotEqual(pacificAfternoon.day, aucklandMorning.day)
    }

    func testSpringDSTChangesAbsoluteTimeButNotLocalWindow() throws {
        let (before, calendar) = local("2027-03-13 09:00")
        let (after, _) = local("2027-03-14 09:00")
        let saturday = try XCTUnwrap(ManagedUpdateCheckSlot.current(at: before, calendar: calendar))
        let sunday = try XCTUnwrap(ManagedUpdateCheckSlot.current(at: after, calendar: calendar))
        XCTAssertEqual(after.timeIntervalSince(before), 23 * 60 * 60)
        XCTAssertEqual(saturday.hour, sunday.hour)
        XCTAssertNotEqual(saturday.day, sunday.day)
        XCTAssertTrue(sunday.mayNotify(for: .available(["1Password"]), alreadyNotified: [saturday.day]))
        XCTAssertNil(ManagedUpdateCheckSlot.current(at: after.addingTimeInterval(-1), calendar: calendar))
    }

    func testAfternoonCanNotifyAfterQuietMorningButNotAfterDelivery() throws {
        let morning = try XCTUnwrap(slot("2026-12-31 09:00"))
        let afternoon = try XCTUnwrap(slot("2026-12-31 13:00"))
        let followingYear = try XCTUnwrap(slot("2027-01-01 09:00"))
        let pending: ManagedUpdatesSnapshot = .available(["1Password"])
        XCTAssertEqual(morning.day, afternoon.day)
        XCTAssertFalse(morning.mayNotify(for: .unavailable, alreadyNotified: []))
        XCTAssertTrue(afternoon.mayNotify(for: pending, alreadyNotified: []))
        XCTAssertFalse(afternoon.mayNotify(for: pending, alreadyNotified: [morning.day]))
        XCTAssertTrue(followingYear.mayNotify(for: pending, alreadyNotified: [morning.day]))
    }

    func testManagedUpdatesNoticeIsStableAndDoesNotEmbedAppNames() throws {
        let alert = ManagedUpdateNotice.alert
        XCTAssertEqual(alert, ManagedUpdateNotice.alert)
        XCTAssertEqual(alert.category, .update)
        XCTAssertNoThrow(try alert.validate())
        XCTAssertFalse(alert.message.contains("1Password"))
        XCTAssertEqual(ManagedUpdateNotice.selfServiceURL.scheme, "sss")
    }
}
