import CoreGraphics
import Flutter
import Testing
import UIKit

@testable import jk_bottom_navigation

/// A messenger that goes nowhere: the platform view is driven through `handle(_:result:)` directly.
private final class NullMessenger: NSObject, FlutterBinaryMessenger {
  func send(onChannel channel: String, message: Data?) {}
  func send(onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply? = nil) {}
  func setMessageHandlerOnChannel(
    _ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler? = nil
  ) -> FlutterBinaryMessengerConnection { 0 }
  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}

@MainActor
struct NativeTabBarTests {
  private let messenger = NullMessenger()

  private func tabs(_ count: Int = 3) -> [[String: Any]] {
    (0..<count).map { i in
      ["title": "Tab \(i)", "iosSymbol": ["house.fill", "person.crop.circle", "gearshape.fill", "star", "bell"][i % 5]]
    }
  }

  private func make(
    count: Int = 3, selected: Int = 0, search: Bool = false, extra: [String: Any] = [:]
  ) -> NativeTabBarPlatformView {
    var params: [String: Any] = [
      "items": tabs(count), "index": selected, "showSearchButton": search, "dark": false,
    ]
    params.merge(extra) { _, new in new }
    let view = NativeTabBarPlatformView(
      frame: CGRect(x: 0, y: 0, width: 400, height: 83), viewId: 1, params: params, messenger: messenger)
    view.view().layoutIfNeeded()
    return view
  }

  @discardableResult
  private func call(_ view: NativeTabBarPlatformView, _ method: String, _ args: Any? = nil) -> Any? {
    var out: Any?
    view.handle(FlutterMethodCall(methodName: method, arguments: args)) { out = $0 }
    view.view().layoutIfNeeded()
    return out
  }

  private func selected(_ bar: UITabBar?) -> Int? {
    guard let bar, let item = bar.selectedItem else { return nil }
    return bar.items?.firstIndex(of: item)
  }

  // MARK: Selection

  @Test func selectsTheGivenTabAndIgnoresBadIndexes() {
    let view = make(selected: 2)
    #expect(view.tabBar?.items?.count == 3)
    #expect(selected(view.tabBar) == 2)
    call(view, "setIndex", 1)
    #expect(selected(view.tabBar) == 1)
    // Out of range or negative: no crash and the selection stays.
    call(view, "setIndex", -1)
    call(view, "setIndex", 3)
    #expect(selected(view.tabBar) == 1)
  }

  @Test func outOfRangeCreationIndexSelectsNothing() {
    #expect(selected(make(selected: -3).tabBar) == nil)
    #expect(selected(make(selected: 99, search: true).tabBar) == nil)
  }

  @Test func tappingATabReportsItsIndex() throws {
    let view = make(selected: 0)
    let bar = try #require(view.tabBar)
    view.tabBar(bar, didSelect: bar.items![2])
    #expect(view.selectedIndex == 2)
  }

  // MARK: Search button

  @Test func searchButtonIsASecondBarThatNeverKeepsTheSelection() throws {
    let view = make(selected: 1, search: true)
    let tabBar = try #require(view.tabBar), search = try #require(view.searchBar)
    #expect(search.items?.count == 1)
    // The search bar is as wide as the round glass plus its two insets on iOS 26, else one tab's share.
    if #available(iOS 26, *), Bundle.main.object(forInfoDictionaryKey: "UIDesignRequiresCompatibility") as? Bool != true {
      #expect(abs(search.frame.width - 102) < 0.5)
      #expect(abs(tabBar.frame.maxX - search.frame.minX - 32) < 0.5)
    } else {
      #expect(abs(search.frame.width - 100) < 0.5)
      #expect(abs(search.frame.minX - tabBar.frame.maxX - 8) < 0.5)
    }
    #expect(tabBar.frame.minY == search.frame.minY && tabBar.frame.height == search.frame.height)
    // Tapping it keeps the tab selection and the search bar clear.
    search.selectedItem = search.items![0]
    view.tabBar(search, didSelect: search.items![0])
    #expect(selected(view.tabBar) == 1)
    #expect(search.selectedItem == nil)
  }

  @Test func togglingTheSearchButtonKeepsItemsSelectionAndStyle() throws {
    let view = make(selected: 2, extra: ["accentColor": 0xFF336699 as Int64])
    #expect(view.searchBar == nil)
    call(view, "setOptions", ["showSearchButton": true, "changePageWhileDragging": false])
    #expect(view.searchBar != nil)
    for bar in [try #require(view.tabBar), try #require(view.searchBar)] {
      #expect(bar.tintColor == TabBarModel.color(0xFF336699 as Int64))
    }
    #expect(selected(view.tabBar) == 2 && view.tabBar?.items?.count == 3)
    call(view, "setOptions", ["showSearchButton": false])
    #expect(view.searchBar == nil)
    #expect(selected(view.tabBar) == 2)
    #expect(view.tabBar?.tintColor == TabBarModel.color(0xFF336699 as Int64))
  }

  // MARK: Items, badge

  @Test func updateItemsRebuildsAndClampsTheSelection() {
    let view = make(count: 5, selected: 4, search: true)
    call(view, "updateItems", tabs(2))
    #expect(view.tabBar?.items?.count == 2)
    #expect(selected(view.tabBar) == 1)
    #expect(view.searchBar != nil)
  }

  @Test func badgeShowsLikeTheSystemBadge() {
    let view = make()
    call(view, "setBadge", ["index": 0, "value": 3])
    #expect(view.tabBar?.items?[0].badgeValue == "3")
    call(view, "setBadge", ["index": 0, "value": 120])
    #expect(view.tabBar?.items?[0].badgeValue == "99+")
    call(view, "setBadge", ["index": 0, "value": NSNull()])
    #expect(view.tabBar?.items?[0].badgeValue == nil)
    call(view, "setBadge", ["index": 9, "value": 1])  // out of range: ignored
    #expect(view.tabBar?.items?.compactMap(\.badgeValue).isEmpty == true)
  }

  @Test func tabItemBadgeTextAndIconFallback() {
    #expect(TabItem(map: ["title": "A", "badge": 0]).badgeText == nil)
    #expect(TabItem(map: ["title": "A", "badge": 100]).badgeText == "99+")
    // A symbol this iOS does not know still gets an icon.
    #expect(TabItem(map: ["title": "A", "iosSymbol": "no.such.symbol.exists"]).image != nil)
    #expect(TabItem(map: ["title": "A"]).image != nil)
  }

  // MARK: Style

  @Test func appearanceIsGlassAndSetOnBothStates() throws {
    let view = make(search: true)
    for bar in [try #require(view.tabBar), try #require(view.searchBar)] {
      #expect(bar.scrollEdgeAppearance != nil)
      // The default background is the system glass / blur: no colour of ours.
      #expect(bar.standardAppearance.backgroundColor == nil)
    }
  }

  @Test func accentAndLensColorApplyAndSurviveARebuild() throws {
    let view = make()
    call(view, "setAccent", 0xFFFF0000 as Int64)
    #expect(view.tabBar?.tintColor == TabBarModel.color(0xFFFF0000 as Int64))
    call(view, "setLensColor", 0x40112233 as Int64)
    let bar = try #require(view.tabBar)
    #expect(bar.standardAppearance.selectionIndicatorTintColor == TabBarModel.color(0x40112233 as Int64))
    call(view, "updateItems", tabs(4))
    #expect(view.tabBar?.tintColor == TabBarModel.color(0xFFFF0000 as Int64))
    #expect(
      view.tabBar?.standardAppearance.selectionIndicatorTintColor == TabBarModel.color(0x40112233 as Int64))
    call(view, "setAccent", NSNull())
    #expect(view.tabBar?.tintColor != TabBarModel.color(0xFFFF0000 as Int64))
  }

  @Test func textStyleReachesEveryLayout() throws {
    let view = make()
    let systemFont = view.tabBar?.standardAppearance.stackedLayoutAppearance.normal.titleTextAttributes[.font]
    call(view, "setTextStyle", ["fontSize": 12.0, "fontWeight": 700, "letterSpacing": 0.5])
    let appearance = try #require(view.tabBar?.standardAppearance)
    for layout in [
      appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
      appearance.compactInlineLayoutAppearance,
    ] {
      for state in [layout.normal, layout.selected] {
        let font = try #require(state.titleTextAttributes[.font] as? UIFont)
        #expect(font.pointSize == 12)
        #expect(state.titleTextAttributes[.kern] as? CGFloat == 0.5)
      }
    }
    // No style: back to what the system uses.
    call(view, "setTextStyle", NSNull())
    let after = view.tabBar?.standardAppearance.stackedLayoutAppearance.normal.titleTextAttributes[.font]
    #expect((after as? UIFont)?.pointSize == (systemFont as? UIFont)?.pointSize)
  }

  @Test func textStyleDefaultsWhenPartiallySet() {
    #expect(TabTextStyle(nil).isDefault && TabTextStyle(nil).attributes == nil)
    let style = TabTextStyle(["fontWeight": 500])
    #expect(!style.isDefault)
    #expect(style.font.pointSize == 10)
  }

  @Test func brightnessOverridesTheSystemStyle() {
    let view = make()
    call(view, "setBrightness", true)
    #expect(view.view().overrideUserInterfaceStyle == .dark)
    call(view, "setBrightness", false)
    #expect(view.view().overrideUserInterfaceStyle == .light)
  }

  // MARK: Size, channel

  @Test func intrinsicSizeIsTheSystemBarHeight() throws {
    let view = make()
    let size = try #require(call(view, "getIntrinsicSize") as? [String: Double])
    #expect(size["height"]! > 40 && size["height"]! < 120)
  }

  @Test func unknownMethodIsNotImplemented() {
    let view = make()
    #expect((call(view, "nope") as AnyObject) === (FlutterMethodNotImplemented as AnyObject))
  }

  @Test func colorParsing() {
    #expect(TabBarModel.color(nil) == nil)
    #expect(TabBarModel.color("x") == nil)
    #expect(TabBarModel.color(0xFF2196F3 as Int64) != nil)
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    TabBarModel.color(0x80FF0000 as Int64)?.getRed(&r, green: &g, blue: &b, alpha: &a)
    #expect(abs(r - 1) < 0.01 && g == 0 && b == 0 && abs(a - 0.5) < 0.01)
  }
}
