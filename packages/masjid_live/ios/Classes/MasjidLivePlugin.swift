import Flutter
import UIKit
import ActivityKit

/// نفس التعريف موجود في إضافة الويدجت (MasjidLive)، والاسم نفسه هو الذي يربطهما.
struct MasjidLiveAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var text: String
    var rtl: Bool
  }
  var title: String
}

public class MasjidLivePlugin: NSObject, FlutterPlugin {
  private var current: Any? = nil

  public static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "masjid_live", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(MasjidLivePlugin(), channel: ch)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.2, *) else {
      result(false)
      return
    }
    let a = call.arguments as? [String: Any] ?? [:]
    let text = a["text"] as? String ?? ""
    let rtl = a["rtl"] as? Bool ?? true
    switch call.method {
    case "start":
      guard ActivityAuthorizationInfo().areActivitiesEnabled else {
        result(false)
        return
      }
      endAll()
      let attrs = MasjidLiveAttributes(title: a["title"] as? String ?? "")
      let state = MasjidLiveAttributes.ContentState(text: text, rtl: rtl)
      do {
        current = try Activity.request(attributes: attrs, content: ActivityContent(state: state, staleDate: nil), pushType: nil)
        result(true)
      } catch {
        result(false)
      }
    case "update":
      guard let act = current as? Activity<MasjidLiveAttributes> else {
        result(false)
        return
      }
      let state = MasjidLiveAttributes.ContentState(text: text, rtl: rtl)
      Task { await act.update(ActivityContent(state: state, staleDate: nil)) }
      result(true)
    case "end":
      endAll()
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.2, *)
  private func endAll() {
    for act in Activity<MasjidLiveAttributes>.activities {
      Task { await act.end(nil, dismissalPolicy: .immediate) }
    }
    current = nil
  }
}
