import SwiftUI
import UIKit

struct TabItem: Identifiable, Equatable {
  let id: Int
  var title: String
  var symbol: String
  var badge: Int?

  init(id: Int, map: [String: Any]) {
    self.id = id
    title = map["title"] as? String ?? ""
    symbol = map["iosSymbol"] as? String ?? "circle"
    badge = (map["badge"] as? NSNumber)?.intValue
  }
}

/// Observable state shared by the platform view and the SwiftUI tree.
final class TabBarModel: ObservableObject {
  @Published var items: [TabItem]
  @Published var selected: Int
  @Published var accent: Color?
  @Published var showSearch: Bool
  @Published var changePageWhileDragging: Bool

  var onTap: (Int) -> Void = { _ in }
  var onPreview: (Int) -> Void = { _ in }
  var onSearchTap: () -> Void = {}

  init(params: [String: Any]) {
    items = TabBarModel.parseItems(params["items"])
    selected = (params["index"] as? NSNumber)?.intValue ?? 0
    accent = TabBarModel.color(params["accentColor"])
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
