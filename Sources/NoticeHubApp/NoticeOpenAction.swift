import UserNotifications

enum NoticeOpenAction {
    static let detailsID = "notice.viewDetails"
    static var details: UNNotificationAction {
        UNNotificationAction(identifier: detailsID, title: "View Details",
                             options: [.authenticationRequired, .foreground])
    }
}
