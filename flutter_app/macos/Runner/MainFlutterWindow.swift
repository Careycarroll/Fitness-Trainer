import AVFoundation
import Cocoa
import FlutterMacOS
import IOKit.pwr_mgt
import UserNotifications

class MainFlutterWindow: NSWindow, UNUserNotificationCenterDelegate {
  private let speechSynthesizer = AVSpeechSynthesizer()
  private var displaySleepAssertionID: IOPMAssertionID = 0
  private var hasDisplaySleepAssertion = false
  private var remindersChannel: FlutterMethodChannel?

  private static let reminderIdPrefix = "ft_reminder_"
  private static let workoutCategoryId = "FT_WORKOUT_REMINDER"
  private static let actionStartWorkout = "FT_ACTION_START_WORKOUT"
  private static let actionSnooze1h = "FT_ACTION_SNOOZE_1H"

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    var windowFrame = self.frame
    windowFrame.size = NSSize(width: 440, height: 880)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.title = "Fitness Trainer"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerAutoBackupChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerAudioCueChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerGymHudChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerRemindersChannel(messenger: flutterViewController.engine.binaryMessenger)

    let center = UNUserNotificationCenter.current()
    center.delegate = self
    registerReminderNotificationCategories(center: center)

    super.awakeFromNib()
  }

  deinit {
    releaseDisplaySleepAssertion()
  }

  private func setKeepScreenOn(_ enabled: Bool) {
    if enabled {
      guard !hasDisplaySleepAssertion else { return }
      let reason = "Fitness Trainer active workout" as CFString
      let status = IOPMAssertionCreateWithName(
        kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
        IOPMAssertionLevel(kIOPMAssertionLevelOn),
        reason,
        &displaySleepAssertionID
      )
      if status == kIOReturnSuccess {
        hasDisplaySleepAssertion = true
      }
    } else {
      releaseDisplaySleepAssertion()
    }
  }

  private func releaseDisplaySleepAssertion() {
    if hasDisplaySleepAssertion {
      IOPMAssertionRelease(displaySleepAssertionID)
      hasDisplaySleepAssertion = false
      displaySleepAssertionID = 0
    }
  }

  private func registerGymHudChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.careycarroll.fitness_trainer/gym_hud",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "setKeepScreenOn":
        let args = call.arguments as? [String: Any]
        let enabled = (args?["enabled"] as? Bool) ?? false
        self.setKeepScreenOn(enabled)
        result(nil)
      case "setVolumeKeyCapture":
        // Hardware volume-key capture is Android-only.
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerAudioCueChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.careycarroll.fitness_trainer/audio_cues",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "speak":
        let args = call.arguments as? [String: Any]
        let text = (args?["text"] as? String) ?? ""
        let flush = (args?["flush"] as? Bool) ?? false
        let buzz = (args?["buzz"] as? Bool) ?? false
        let rateMult = (args?["rate"] as? Double) ?? 1.05
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Avoid playing NSSound.beep() concurrently with spoken digits, which delays AVSpeechSynthesizer.
        if buzz && trimmed.isEmpty {
          NSSound.beep()
        }
        if !trimmed.isEmpty {
          if flush && self.speechSynthesizer.isSpeaking {
            self.speechSynthesizer.stopSpeaking(at: .immediate)
          }
          let utterance = AVSpeechUtterance(string: trimmed)
          utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
          utterance.preUtteranceDelay = 0.0
          utterance.postUtteranceDelay = 0.0
          let baseRate = Double(AVSpeechUtteranceDefaultSpeechRate)
          utterance.rate = Float(min(max(baseRate * rateMult, Double(AVSpeechUtteranceMinimumSpeechRate)), Double(AVSpeechUtteranceMaximumSpeechRate)))
          self.speechSynthesizer.speak(utterance)
        }
        result(nil)

      case "stopSpeech":
        if self.speechSynthesizer.isSpeaking {
          self.speechSynthesizer.stopSpeaking(at: .immediate)
        }
        result(nil)

      case "showOngoingTimerNotification":
        // macOS does not support silent live-updating lock-screen ongoing notifications;
        // avoid spamming Notification Center every second.
        result(nil)

      case "showAlertNotification":
        let args = call.arguments as? [String: Any]
        let title = (args?["title"] as? String) ?? "Timer Complete"
        let body = (args?["body"] as? String) ?? ""
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(
          identifier: "fitness_trainer_timer_alert",
          content: content,
          trigger: nil
        )
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
        result(nil)

      case "clearTimerNotification":
        UNUserNotificationCenter.current().removeDeliveredNotifications(
          withIdentifiers: ["fitness_trainer_timer_alert"]
        )
        result(nil)

      case "requestNotificationPermission":
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
          DispatchQueue.main.async {
            result(granted)
          }
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerAutoBackupChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.careycarroll.fitness_trainer/auto_backup",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "pickBackupFolder":
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose Backup Folder"
        let handleResponse: (NSApplication.ModalResponse) -> Void = { response in
          guard response == .OK, let url = panel.url else {
            result(nil)
            return
          }
          do {
            let bookmark = try url.bookmarkData(
              options: .withSecurityScope,
              includingResourceValuesForKeys: nil,
              relativeTo: nil
            )
            result([
              "uri": bookmark.base64EncodedString(),
              "label": url.lastPathComponent
            ])
          } catch {
            result(FlutterError(code: "BOOKMARK_FAILED", message: error.localizedDescription, details: nil))
          }
        }
        if let window = self {
          panel.beginSheetModal(for: window, completionHandler: handleResponse)
        } else {
          handleResponse(panel.runModal())
        }

      case "writeBackupFile":
        guard let args = call.arguments as? [String: Any],
              let bookmarkB64 = args["treeUri"] as? String,
              let fileName = args["fileName"] as? String,
              let content = args["content"] as? String,
              let bookmarkData = Data(base64Encoded: bookmarkB64) else {
          result(FlutterError(code: "INVALID_ARGS", message: "Missing arguments", details: nil))
          return
        }
        do {
          var isStale = false
          let dirUrl = try URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
          )
          guard dirUrl.startAccessingSecurityScopedResource() else {
            result(FlutterError(code: "ACCESS_DENIED", message: "Cannot access backup folder", details: nil))
            return
          }
          defer { dirUrl.stopAccessingSecurityScopedResource() }
          let fileUrl = dirUrl.appendingPathComponent(fileName)
          try content.write(to: fileUrl, atomically: true, encoding: .utf8)
          result(true)
        } catch {
          result(FlutterError(code: "WRITE_FAILED", message: error.localizedDescription, details: nil))
        }

      case "pruneOldBackups":
        guard let args = call.arguments as? [String: Any],
              let bookmarkB64 = args["treeUri"] as? String,
              let keepCount = args["keepCount"] as? Int,
              let bookmarkData = Data(base64Encoded: bookmarkB64) else {
          result(0)
          return
        }
        let prefix = (args["prefix"] as? String) ?? "fitness_trainer_backup_"
        if keepCount <= 0 {
          result(0)
          return
        }
        do {
          var isStale = false
          let dirUrl = try URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
          )
          guard dirUrl.startAccessingSecurityScopedResource() else {
            result(0)
            return
          }
          defer { dirUrl.stopAccessingSecurityScopedResource() }
          let fm = FileManager.default
          let urls = try fm.contentsOfDirectory(at: dirUrl, includingPropertiesForKeys: nil)
          let matches = urls
            .filter { $0.lastPathComponent.hasPrefix(prefix) && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
          var deleted = 0
          if matches.count > keepCount {
            for oldUrl in matches.suffix(from: keepCount) {
              try fm.removeItem(at: oldUrl)
              deleted += 1
            }
          }
          result(deleted)
        } catch {
          result(FlutterError(code: "PRUNE_FAILED", message: error.localizedDescription, details: nil))
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func registerReminderNotificationCategories(center: UNUserNotificationCenter) {
    let startAction = UNNotificationAction(
      identifier: Self.actionStartWorkout,
      title: "Start Workout",
      options: [.foreground]
    )
    let snoozeAction = UNNotificationAction(
      identifier: Self.actionSnooze1h,
      title: "Snooze 1h",
      options: []
    )
    let workoutCategory = UNNotificationCategory(
      identifier: Self.workoutCategoryId,
      actions: [startAction, snoozeAction],
      intentIdentifiers: [],
      options: []
    )
    center.setNotificationCategories([workoutCategory])
  }

  private func registerRemindersChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.careycarroll.fitness_trainer/reminders",
      binaryMessenger: messenger
    )
    self.remindersChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "scheduleReminders":
        let args = call.arguments as? [String: Any]
        let json = (args?["json"] as? String) ?? ""
        if json.isEmpty {
          self.cancelAllReminders { result(nil) }
        } else {
          self.scheduleRemindersFromJson(json) { result(nil) }
        }

      case "cancelAll":
        self.cancelAllReminders { result(nil) }

      case "sendTestReminder":
        self.sendTestReminder { ok in
          DispatchQueue.main.async { result(ok) }
        }

      case "hasNotificationPermission":
        UNUserNotificationCenter.current().getNotificationSettings { settings in
          let granted = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
          DispatchQueue.main.async { result(granted) }
        }

      case "openNotificationSettings":
        DispatchQueue.main.async {
          let bundleId = Bundle.main.bundleIdentifier ?? ""
          let candidates = [
            bundleId.isEmpty ? nil : "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(bundleId)",
            "x-apple.systempreferences:com.apple.Notifications-Settings.extension",
            "x-apple.systempreferences:com.apple.preference.notifications"
          ].compactMap { $0 }.compactMap { URL(string: $0) }
          var opened = false
          for url in candidates {
            if NSWorkspace.shared.open(url) {
              opened = true
              break
            }
          }
          result(opened)
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func cancelAllReminders(completion: @escaping () -> Void) {
    let center = UNUserNotificationCenter.current()
    center.getPendingNotificationRequests { requests in
      let ids = requests.map(\.identifier).filter { $0.hasPrefix(Self.reminderIdPrefix) }
      if !ids.isEmpty {
        center.removePendingNotificationRequests(withIdentifiers: ids)
      }
      DispatchQueue.main.async { completion() }
    }
  }

  private func scheduleRemindersFromJson(_ json: String, completion: @escaping () -> Void) {
    guard let data = json.data(using: .utf8),
          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let reminders = root["reminders"] as? [[String: Any]] else {
      cancelAllReminders(completion: completion)
      return
    }

    cancelAllReminders {
      let center = UNUserNotificationCenter.current()
      let nowMs = Date().timeIntervalSince1970 * 1000.0
      let cal = Calendar.current

      for item in reminders {
        guard let id = item["id"] as? Int,
              let fireAtMs = (item["fireAtEpochMs"] as? NSNumber)?.doubleValue,
              fireAtMs > nowMs else { continue }

        let kind = (item["kind"] as? String) ?? "workout"
        let title = (item["title"] as? String) ?? "Fitness Trainer"
        let body = (item["body"] as? String) ?? ""
        let action = (item["action"] as? String) ?? "open_home"
        let isoDate = (item["isoDate"] as? String) ?? ""
        let sessionId = item["sessionId"] as? String

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        if kind == "workout" {
          content.categoryIdentifier = Self.workoutCategoryId
        }
        var userInfo: [String: Any] = [
          "action": action,
          "isoDate": isoDate,
          "kind": kind,
          "title": title,
          "body": body
        ]
        if let sid = sessionId, !sid.isEmpty {
          userInfo["sessionId"] = sid
        }
        content.userInfo = userInfo

        let fireDate = Date(timeIntervalSince1970: fireAtMs / 1000.0)
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let req = UNNotificationRequest(
          identifier: "\(Self.reminderIdPrefix)\(id)",
          content: content,
          trigger: trigger
        )
        center.add(req, withCompletionHandler: nil)
      }
      completion()
    }
  }

  private func sendTestReminder(completion: @escaping (Bool) -> Void) {
    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      let granted = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
      guard granted else {
        completion(false)
        return
      }
      let content = UNMutableNotificationContent()
      content.title = "Fitness Trainer Reminder Test"
      content.body = "Your workout & meal reminders are ready."
      content.sound = .default
      content.userInfo = ["action": "open_home"]
      let req = UNNotificationRequest(
        identifier: "\(Self.reminderIdPrefix)test",
        content: content,
        trigger: nil
      )
      center.add(req) { error in
        completion(error == nil)
      }
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(macOS 11.0, *) {
      completionHandler([.banner, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let userInfo = response.notification.request.content.userInfo
    if response.actionIdentifier == Self.actionSnooze1h {
      let content = UNMutableNotificationContent()
      content.title = (userInfo["title"] as? String) ?? response.notification.request.content.title
      content.body = (userInfo["body"] as? String) ?? response.notification.request.content.body
      content.sound = .default
      content.categoryIdentifier = Self.workoutCategoryId
      content.userInfo = userInfo
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)
      let req = UNNotificationRequest(
        identifier: "\(Self.reminderIdPrefix)snooze",
        content: content,
        trigger: trigger
      )
      center.add(req, withCompletionHandler: nil)
      completionHandler()
      return
    }

    if let action = userInfo["action"] as? String, !action.isEmpty {
      let payload: [String: Any?] = [
        "action": action,
        "sessionId": userInfo["sessionId"] as? String,
        "isoDate": userInfo["isoDate"] as? String
      ]
      DispatchQueue.main.async {
        NSApp.activate(ignoringOtherApps: true)
        self.makeKeyAndOrderFront(nil)
        self.remindersChannel?.invokeMethod("onReminderAction", arguments: payload)
      }
    }
    completionHandler()
  }
}
