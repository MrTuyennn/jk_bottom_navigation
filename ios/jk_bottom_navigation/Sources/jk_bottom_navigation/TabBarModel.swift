import Flutter
import UIKit

/// Logical size (pt) of a Flutter-supplied icon; matches `kNativeTabBarIconSize` in Dart.
let tabIconSize: CGFloat = 24

/// One tab, as sent by Dart (`NativeTabItem.toMap`).
struct TabItem: Equatable {
  var title: String
  var symbol: String
  var badge: Int?
  /// Flutter-rasterised template icon (alpha only, tinted by the bar). Replaces `symbol` when set.
  var iconImage: UIImage?
  /// Active-state icon; falls back to `iconImage`.
  var selectedIconImage: UIImage?

  init(map: [String: Any]) {
    title = map["title"] as? String ?? ""
    symbol = map["iosSymbol"] as? String ?? "circle"
    badge = (map["badge"] as? NSNumber)?.intValue
    iconImage = TabItem.templateImage(map["iconPng"])
    selectedIconImage = TabItem.templateImage(map["selectedIconPng"])
  }

  /// PNG bytes → template image of `tabIconSize` points (the PNG is `size × devicePixelRatio` px).
  private static func templateImage(_ raw: Any?) -> UIImage? {
    guard let bytes = raw as? FlutterStandardTypedData, !bytes.data.isEmpty,
      let cg = UIImage(data: bytes.data)?.cgImage
    else { return nil }
    return UIImage(cgImage: cg, scale: CGFloat(cg.width) / tabIconSize, orientation: .up)
      .withRenderingMode(.alwaysTemplate)
  }

  /// The icon for UIKit. A symbol that this iOS version does not have falls back to a circle,
  /// so a newer SF Symbol never leaves an empty tab on an older system.
  var image: UIImage? {
    iconImage ?? UIImage(systemName: symbol) ?? UIImage(systemName: "circle")
  }

  var selectedImage: UIImage? { selectedIconImage ?? image }

  /// What `UITabBarItem.badgeValue` shows: nothing for `nil` or 0, `99+` above 99.
  var badgeText: String? {
    guard let badge, badge > 0 else { return nil }
    return badge > 99 ? "99+" : String(badge)
  }
}

/// Label style sent from Dart's `TextStyle`. With no field set the system label style is kept.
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

  var isDefault: Bool {
    fontSize == nil && fontWeight == nil && !italic && letterSpacing == nil && fontFamily == nil
  }

  /// Title attributes for `UITabBarItemStateAppearance`; `nil` for the system style. The colour is
  /// never set here: the bar's tint and the system own it.
  var attributes: [NSAttributedString.Key: Any]? {
    guard !isDefault else { return nil }
    var attrs: [NSAttributedString.Key: Any] = [.font: font]
    if let letterSpacing { attrs[.kern] = letterSpacing }
    return attrs
  }

  var font: UIFont {
    let size = fontSize ?? 10
    let weight = Self.weight(fontWeight)
    var font: UIFont
    if let fontFamily {
      let descriptor = UIFontDescriptor(fontAttributes: [
        .family: fontFamily,
        .traits: [UIFontDescriptor.TraitKey.weight: weight],
      ])
      font = UIFont(descriptor: descriptor, size: size)
    } else {
      font = .systemFont(ofSize: size, weight: weight)
    }
    if italic,
      let descriptor = font.fontDescriptor.withSymbolicTraits(
        font.fontDescriptor.symbolicTraits.union(.traitItalic))
    {
      font = UIFont(descriptor: descriptor, size: size)
    }
    return font
  }

  /// CSS-style 100…900 → `UIFont.Weight`; unset is semibold, like the lens bar had.
  private static func weight(_ value: Int?) -> UIFont.Weight {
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

enum TabBarModel {
  static func parseItems(_ raw: Any?) -> [TabItem] {
    guard let list = raw as? [Any] else { return [] }
    return list.compactMap { ($0 as? [String: Any]).map(TabItem.init(map:)) }
  }

  /// ARGB int → UIColor.
  static func color(_ raw: Any?) -> UIColor? {
    guard let n = raw as? NSNumber else { return nil }
    let v = UInt32(truncatingIfNeeded: n.int64Value)
    return UIColor(
      red: CGFloat((v >> 16) & 0xFF) / 255,
      green: CGFloat((v >> 8) & 0xFF) / 255,
      blue: CGFloat(v & 0xFF) / 255,
      alpha: CGFloat((v >> 24) & 0xFF) / 255)
  }
}
