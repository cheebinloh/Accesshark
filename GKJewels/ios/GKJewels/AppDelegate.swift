import UIKit
import UserNotifications
import FirebaseCore
import FirebaseMessaging

@main
class AppDelegate: UIResponder, UIApplicationDelegate,
                   UNUserNotificationCenterDelegate,
                   MessagingDelegate {

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

        FirebaseApp.configure()

        // FCM delegate
        Messaging.messaging().delegate = self

        // Push notification center delegate
        UNUserNotificationCenter.current().delegate = self

        // Request notification permission
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .badge, .sound]
        ) { granted, _ in
            guard granted else { return }
            DispatchQueue.main.async {
                application.registerForRemoteNotifications()
            }
        }

        return true
    }

    // ===== APNs Token =====
    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("[GKJewels] APNs registration failed: \(error)")
    }

    // ===== FCM Token =====
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let token = fcmToken else { return }
        print("[GKJewels] FCM token: \(token)")
        UserDefaults.standard.set(token, forKey: "fcm_token")
        // TODO: Send token to your API server
    }

    // ===== Foreground notification display =====
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                 willPresent notification: UNNotification,
                                 withCompletionHandler completionHandler:
                                    @escaping (UNNotificationPresentationOptions) -> Void) {
        let userInfo = notification.request.content.userInfo
        // Forward to WebView if app is in foreground
        NotificationCenter.default.post(
            name: .pushNotificationReceived, object: nil, userInfo: userInfo)
        completionHandler([.banner, .badge, .sound])
    }

    // ===== Notification tap =====
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                 didReceive response: UNNotificationResponse,
                                 withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        if let deeplink = userInfo["deeplink"] as? String,
           let url = URL(string: deeplink) {
            NotificationCenter.default.post(
                name: .deepLinkReceived, object: nil, userInfo: ["url": url])
        }
        completionHandler()
    }

    // ===== Scene lifecycle (iOS 13+) =====
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration",
                                     sessionRole: connectingSceneSession.role)
    }
}

// MARK: - Notification Names
extension Notification.Name {
    static let pushNotificationReceived = Notification.Name("pushNotificationReceived")
    static let deepLinkReceived         = Notification.Name("deepLinkReceived")
}
