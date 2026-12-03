import Flutter
import Security
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let secureChannelName = "com.enjaz.enjaz_app/secure_store"
  private let shareChannelName = "com.enjaz.enjaz_app/share"
  private let notificationsChannelName = "com.enjaz.enjaz_app/notifications"
  private let keychainService = "com.hoshamalaridhi.enjaz.secure_store"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    registerSecureStoreChannel(messenger: messenger)
    registerShareChannel(messenger: messenger)
    registerNotificationsChannel(messenger: messenger)
  }

  // MARK: - 1. Secure Store (iOS Keychain)
  private func registerSecureStoreChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: secureChannelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "write":
        guard let key = args?["key"] as? String else {
          result(nil)
          return
        }
        let value = (args?["value"] as? String) ?? ""
        self.keychainWrite(key: key, value: value)
        result(nil)
      case "read":
        guard let key = args?["key"] as? String else {
          result(nil)
          return
        }
        result(self.keychainRead(key: key))
      case "delete":
        guard let key = args?["key"] as? String else {
          result(nil)
          return
        }
        self.keychainDelete(key: key)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func keychainWrite(key: String, value: String) {
    let data = Data(value.utf8)
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
    ]
    SecItemDelete(query as CFDictionary)
    var addQuery = query
    addQuery[kSecValueData as String] = data
    addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(addQuery as CFDictionary, nil)
  }

  private func keychainRead(key: String) -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    guard status == errSecSuccess, let data = item as? Data else {
      return nil
    }
    return String(data: data, encoding: .utf8)
  }

  private func keychainDelete(key: String) {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
    ]
    SecItemDelete(query as CFDictionary)
  }

  // MARK: - 2. Native File Share (UIActivityViewController)
  private func registerShareChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: shareChannelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "shareFile" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let args = call.arguments as? [String: Any]
      guard let path = args?["path"] as? String, !path.isEmpty else {
        result(FlutterError(code: "INVALID_PATH", message: "مسار الملف غير صالح", details: nil))
        return
      }
      let fileURL = URL(fileURLWithPath: path)
      DispatchQueue.main.async {
        guard let presenter = self?.topViewController() else {
          result(FlutterError(code: "NO_VIEW_CONTROLLER", message: "تعذر فتح نافذة المشاركة", details: nil))
          return
        }
        let activityVC = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
          popover.sourceView = presenter.view
          popover.sourceRect = CGRect(
            x: presenter.view.bounds.midX,
            y: presenter.view.bounds.midY,
            width: 0,
            height: 0
          )
          popover.permittedArrowDirections = []
        }
        presenter.present(activityVC, animated: true) {
          result(true)
        }
      }
    }
  }

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let root = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })?.rootViewController
    var current = root
    while let presented = current?.presentedViewController {
      current = presented
    }
    return current
  }

  // MARK: - 3. Local Notifications (UNUserNotificationCenter)
  private func registerNotificationsChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: notificationsChannelName, binaryMessenger: messenger)
    let center = UNUserNotificationCenter.current()

    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "hasPermission":
        center.getNotificationSettings { settings in
          let granted = settings.authorizationStatus == .authorized ||
            settings.authorizationStatus == .provisional
          DispatchQueue.main.async { result(granted) }
        }
      case "requestPermission":
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
          DispatchQueue.main.async { result(granted) }
        }
      case "schedule":
        guard let id = args?["notificationId"] as? Int,
              let triggerMillis = (args?["triggerAtMillis"] as? NSNumber)?.doubleValue else {
          result(FlutterError(code: "BAD_ARGS", message: "Missing notification arguments", details: nil))
          return
        }
        let title = (args?["title"] as? String) ?? "إنجاز — تذكير بمهمة"
        let body = (args?["body"] as? String) ?? ""
        let targetDate = Date(timeIntervalSince1970: triggerMillis / 1000.0)
        let interval = max(targetDate.timeIntervalSinceNow, 1.5)

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(
          identifier: "enjaz_\(id)",
          content: content,
          trigger: trigger
        )
        center.add(request) { error in
          DispatchQueue.main.async {
            if let error = error {
              result(FlutterError(code: "SCHEDULE_FAILED", message: error.localizedDescription, details: nil))
            } else {
              result(true)
            }
          }
        }
      case "cancel":
        if let id = args?["notificationId"] as? Int {
          let identifier = "enjaz_\(id)"
          center.removePendingNotificationRequests(withIdentifiers: [identifier])
          center.removeDeliveredNotifications(withIdentifiers: [identifier])
        }
        result(true)
      case "listPending":
        center.getPendingNotificationRequests { requests in
          let ids: [Int] = requests.compactMap { req in
            guard req.identifier.hasPrefix("enjaz_") else { return nil }
            return Int(req.identifier.replacingOccurrences(of: "enjaz_", with: ""))
          }
          DispatchQueue.main.async { result(ids) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  // عرض إشعار التنبيه بالصوت واللافتة حتى أثناء فتح التطبيق
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .sound, .badge])
    } else {
      completionHandler([.alert, .sound, .badge])
    }
  }
}
