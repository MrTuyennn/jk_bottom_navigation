import Flutter
import SwiftUI
import UIKit

/// Logical size (pt) of a Flutter-supplied icon; matches `kNativeTabBarIconSize` in Dart.
let tabIconSize: CGFloat = 24

struct TabItem: Identifiable, Equatable {
  let id: Int
  var title: String
  var symbol: String
  var badge: Int?
  /// Flutter-rasterised template icon (alpha only, tinted by the bar). Replaces `symbol` when set.
  var iconImage: UIImage?
  /// Active-state icon, drawn inside the lens; falls back to `iconImage`.
  var selectedIconImage: UIImage?

  init(id: Int, map: [String: Any]) {
    self.id = id
    title = map["title"] as? String ?? ""
    symbol = map["iosSymbol"] as? String ?? "circle"
    badge = (map["badge"] as? NSNumber)?.intValue
    iconImage = TabItem.templateImage(map["iconPng"])
    selectedIconImage = TabItem.templateImage(map["selectedIconPng"])
  }

  /// PNG bytes → template image of `tabIconSize` points (the PNG is `size × devicePixelRatio` px).
  private static func templateImage(_ raw: Any?) -> UIImage? {
    guard let bytes = raw as? FlutterStandardTypedData, !bytes.data.isEmpty,
          let cg = UIImage(data: bytes.data)?.cgImage else { return nil }
    return UIImage(cgImage: cg, scale: CGFloat(cg.width) / tabIconSize, orientation: .up)
      .withRenderingMode(.alwaysTemplate)
  }
}

/// Label style sent from Dart's `TextStyle`; a `nil` field keeps the default (semibold, 10 pt).
struct TabTextStyle: Equatable {
  var fontSize: CGFloat?
  var fontWeight: Int?
  var italic = false
  var letterSpacing: CGFloat?
  var fontFamily: String?

  init(_ raw: Any?) {
    guard let m = raw as? [String: Any] else { return }
    fontSize = (m["fontSize"] as? NSNumber).map { CGFloat($0.doubleValue) }
    fontWeight = (m["fontWeight"] as? NSNumber)?.intValue
    italic = m["italic"] as? Bool ?? false
    letterSpacing = (m["letterSpacing"] as? NSNumber).map { CGFloat($0.doubleValue) }
    fontFamily = (m["fontFamily"] as? String).flatMap { $0.isEmpty ? nil : $0 }
  }

  var font: Font {
    let size = fontSize ?? 10
    let weight = Self.weight(fontWeight)
    var f: Font = fontFamily.map { Font.custom($0, size: size).weight(weight) }
      ?? .system(size: size, weight: weight)
    if italic { f = f.italic() }
    return f
  }

  /// CSS-style 100…900 → `Font.Weight`.
  private static func weight(_ value: Int?) -> Font.Weight {
    switch value ?? 600 {
    case ..<150: return .ultraLight
    case ..<250: return .thin
    case ..<350: return .light
    case ..<450: return .regular
    case ..<550: return .medium
    case ..<650: return .semibold
    case ..<750: return .bold
    case ..<850: return .heavy
    default: return .black
    }
  }
}

/// Observable state shared by the platform view and the SwiftUI tree.
final class TabBarModel: ObservableObject {
  @Published var items: [TabItem]
  @Published var selected: Int
  @Published var accent: Color?
  @Published var lensColor: Color?
  @Published var textStyle: TabTextStyle
  @Published var showSearch: Bool
  @Published var changePageWhileDragging: Bool

  var onTap: (Int) -> Void = { _ in }
  var onPreview: (Int) -> Void = { _ in }
  var onSearchTap: () -> Void = {}

  init(params: [String: Any]) {
    items = TabBarModel.parseItems(params["items"])
    selected = (params["index"] as? NSNumber)?.intValue ?? 0
    accent = TabBarModel.color(params["accentColor"])
    lensColor = TabBarModel.color(params["lensColor"])
    textStyle = TabTextStyle(params["textStyle"])
    showSearch = params["showSearchButton"] as? Bool ?? false
    changePageWhileDragging = params["changePageWhileDragging"] as? Bool ?? false
  }

  static func parseItems(_ raw: Any?) -> [TabItem] {
    guard let list = raw as? [Any] else { return [] }
    return list.enumerated().compactMap { i, e in
      (e as? [String: Any]).map { TabItem(id: i, map: $0) }
    }
  }

  /// ARGB int → Color.
  static func color(_ raw: Any?) -> Color? {
    guard let n = raw as? NSNumber else { return nil }
    let v = UInt32(truncatingIfNeeded: n.int64Value)
    return Color(
      .sRGB,
      red: Double((v >> 16) & 0xFF) / 255,
      green: Double((v >> 8) & 0xFF) / 255,
      blue: Double(v & 0xFF) / 255,
      opacity: Double((v >> 24) & 0xFF) / 255
    )
  }
}
