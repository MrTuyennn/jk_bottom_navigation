import Flutter
import SwiftUI
import UIKit

final class NativeTabBarPlatformView: NSObject, FlutterPlatformView {
  private let model: TabBarModel
  private let channel: FlutterMethodChannel
  private let host: UIHostingController<LensTabBar>

  init(frame: CGRect, viewId: Int64, params: [String: Any], messenger: FlutterBinaryMessenger) {
    model = TabBarModel(params: params)
    channel = FlutterMethodChannel(
      name: "jk_bottom_navigation_\(viewId)",
      binaryMessenger: messenger
    )
    host = UIHostingController(rootView: LensTabBar(model: model))
    super.init()

    host.view.backgroundColor = .clear
    setDark(params["dark"])
    host.view.frame = frame
    host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    if #available(iOS 16.4, *) {
      host.safeAreaRegions = []
    }

    model.onTap = { [weak self] i in self?.channel.invokeMethod("onTap", arguments: i) }
    model.onPreview = { [weak self] i in self?.channel.invokeMethod("onPreview", arguments: i) }
    model.onSearchTap = { [weak self] in self?.channel.invokeMethod("onSearchTap", arguments: nil) }

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if Thread.isMainThread {
        self.handle(call, result: result)
      } else {
        DispatchQueue.main.async { self.handle(call, result: result) }
      }
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { host.view }

  /// Light / dark as chosen by the Flutter app, which may differ from the system.
  /// Materials, Liquid Glass and `Color.primary` all follow this trait.
  private func setDark(_ raw: Any?) {
    guard let dark = raw as? Bool else { return }
    host.view.overrideUserInterfaceStyle = dark ? .dark : .light
  }

  private func handle(_ call: FlutterMethodCall, result: FlutterResult) {
    switch call.method {
    case "setIndex":
      if let i = (call.arguments as? NSNumber)?.intValue, model.items.indices.contains(i) {
        model.selected = i
      }
      result(nil)
    case "updateItems":
      model.items = TabBarModel.parseItems(call.arguments)
      if model.selected >= model.items.count { model.selected = max(0, model.items.count - 1) }
      result(nil)
    case "setBadge":
      if let args = call.arguments as? [String: Any],
         let i = (args["index"] as? NSNumber)?.intValue,
         model.items.indices.contains(i) {
        model.items[i].badge = (args["value"] as? NSNumber)?.intValue
      }
      result(nil)
    case "setLensColor":
      model.lensColor = TabBarModel.color(call.arguments)
      result(nil)
    case "setAccent":
      model.accent = TabBarModel.color(call.arguments)
      result(nil)
    case "setTextStyle":
      model.textStyle = TabTextStyle(call.arguments)
      result(nil)
    case "setBrightness":
      setDark(call.arguments)
      result(nil)
    case "setOptions":
      if let args = call.arguments as? [String: Any] {
        if let s = args["showSearchButton"] as? Bool { model.showSearch = s }
        if let c = args["changePageWhileDragging"] as? Bool { model.changePageWhileDragging = c }
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
