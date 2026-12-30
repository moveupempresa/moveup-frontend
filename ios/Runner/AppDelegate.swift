import Flutter
import UIKit
import EventKit

// Mirrors MainActivity.kt's "atryum/calendar" channel: inserts every
// session silently via EventKit instead of presenting the interactive
// add-event screen once per session (which only waits for the screen to
// open, not for the user to save, so looping it drops every session but
// the one left on screen when the user finally saves).
@main
@objc class AppDelegate: FlutterAppDelegate {
  private let eventStore = EKEventStore()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "atryum/calendar",
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard call.method == "addEvents" else {
          result(FlutterMethodNotImplemented)
          return
        }
        let args = call.arguments as? [String: Any]
        let events = args?["events"] as? [[String: Any]] ?? []
        self?.addEvents(events, result: result)
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func addEvents(_ events: [[String: Any]], result: @escaping FlutterResult) {
    let insertAll: () -> Void = { [weak self] in
      result(self?.insertEvents(events) ?? 0)
    }

    if #available(iOS 17, *) {
      eventStore.requestFullAccessToEvents { granted, _ in
        DispatchQueue.main.async {
          granted ? insertAll() : result(FlutterError(code: "PERMISSION_DENIED", message: nil, details: nil))
        }
      }
    } else {
      switch EKEventStore.authorizationStatus(for: .event) {
      case .authorized:
        insertAll()
      case .notDetermined:
        eventStore.requestAccess(to: .event) { granted, _ in
          DispatchQueue.main.async {
            granted ? insertAll() : result(FlutterError(code: "PERMISSION_DENIED", message: nil, details: nil))
          }
        }
      default:
        result(FlutterError(code: "PERMISSION_DENIED", message: nil, details: nil))
      }
    }
  }

  private func insertEvents(_ events: [[String: Any]]) -> Int {
    guard let calendar = eventStore.defaultCalendarForNewEvents else { return 0 }
    var added = 0
    for raw in events {
      guard
        let title = raw["title"] as? String,
        let startMillis = raw["startMillis"] as? NSNumber,
        let endMillis = raw["endMillis"] as? NSNumber
      else { continue }

      let event = EKEvent(eventStore: eventStore)
      event.calendar = calendar
      event.title = title
      event.notes = raw["description"] as? String
      event.location = raw["location"] as? String
      event.startDate = Date(timeIntervalSince1970: startMillis.doubleValue / 1000)
      event.endDate = Date(timeIntervalSince1970: endMillis.doubleValue / 1000)
      if let urlString = raw["url"] as? String {
        event.url = URL(string: urlString)
      }

      if (try? eventStore.save(event, span: .thisEvent, commit: true)) != nil {
        added += 1
      }
    }
    return added
  }
}
