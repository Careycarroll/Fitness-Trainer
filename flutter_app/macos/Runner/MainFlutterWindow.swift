import AVFoundation
import Cocoa
import FlutterMacOS
import IOKit.pwr_mgt
import UserNotifications

class MainFlutterWindow: NSWindow {
  private let speechSynthesizer = AVSpeechSynthesizer()
  private var displaySleepAssertionID: IOPMAssertionID = 0
  private var hasDisplaySleepAssertion = false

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
}
