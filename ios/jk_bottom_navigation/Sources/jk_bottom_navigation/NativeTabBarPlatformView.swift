// Portions of this file are derived from cupertino_native
// (https://github.com/serverpod/cupertino_native), CupertinoTabBarPlatformView.swift.
// Copyright (c) 2025, Serverpod AB. BSD 3-Clause License, see the LICENSE file.

import Flutter
import UIKit

/// The iOS tab bar: a real `UITabBar` (Liquid Glass on iOS 26, the standard system bar before that).
///
/// With a search button the bar is split in two: the tabs on the left and a second bar with only the
/// search item on the right, so it reads as a round button next to the tab bar.
///
/// Channel `jk_bottom_navigation_<viewId>`:
/// * Dart → native: `getIntrinsicSize`, `setIndex`, `updateItems`, `setBadge`, `setAccent`,
///   `setLensColor`, `setTextStyle`, `setBrightness`, `setOptions`.
/// * native → Dart: `onTap` (index of a tab), `onSearchTap`.
final class NativeTabBarPlatformView: NSObject, FlutterPlatformView, UITabBarDelegate {
  private let channel: FlutterMethodChannel
  private let container: UIView
  /// iOS 26 draws the glass of a bar about 20 pt in from each side of its frame. The search bar is
  /// that much wider than the round button it shows, and the tab bar reaches under its inset.
  private static let glassInset: CGFloat = 20
  private static let searchDiameter: CGFloat = 62
  private static let searchGap: CGFloat = 8

  /// iOS 26 Liquid Glass, unless the app opted out with `UIDesignRequiresCompatibility`, which makes
  /// iOS 26 draw the standard bar like earlier versions.
  private static var drawsGlass: Bool {
    if #available(iOS 26, *) {
      return Bundle.main.object(forInfoDictionaryKey: "UIDesignRequiresCompatibility") as? Bool != true
    }
    return false
  }

  private(set) var tabBar: UITabBar?
  private(set) var searchBar: UITabBar?

  // Everything the bars are built from. `rebuild()` only reads these, so the items, the selection and
  // the style can never get lost when the layout changes.
  private var items: [TabItem] = []
  private(set) var selectedIndex = 0
  private var showSearch = false
  private var accent: UIColor?
  private var lensColor: UIColor?
  private var textStyle = TabTextStyle(nil)

  init(frame: CGRect, viewId: Int64, params: [String: Any], messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "jk_bottom_navigation_\(viewId)", binaryMessenger: messenger)
    container = UIView(frame: frame)
    super.init()

    container.backgroundColor = .clear
    items = TabBarModel.parseItems(params["items"])
    selectedIndex = (params["index"] as? NSNumber)?.intValue ?? 0
    accent = TabBarModel.color(params["accentColor"])
    lensColor = TabBarModel.color(params["lensColor"])
    textStyle = TabTextStyle(params["textStyle"])
    showSearch = params["showSearchButton"] as? Bool ?? false
    setDark(params["dark"])

    rebuild()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if Thread.isMainThread {
        self.handle(call, result: result)
      } else {
        DispatchQueue.main.async { self.handle(call, result: result) }
      }
    }
  }

  deinit { channel.setMethodCallHandler(nil) }

  func view() -> UIView { container }

  // MARK: Build

  private func makeBar(_ tabItems: [UITabBarItem]) -> UITabBar {
    let bar = UITabBar(frame: .zero)
    bar.translatesAutoresizingMaskIntoConstraints = false
    bar.delegate = self
    bar.items = tabItems
    container.addSubview(bar)
    return bar
  }

  private func makeItem(_ index: Int) -> UITabBarItem {
    let tab = items[index]
    let item = UITabBarItem(
      title: tab.title.isEmpty ? nil : tab.title, image: tab.image, selectedImage: tab.selectedImage)
    item.badgeValue = tab.badgeText
    return item
  }

  /// The one place that builds the bars: used at creation and when the items or the search button change.
  private func rebuild() {
    tabBar?.removeFromSuperview()
    searchBar?.removeFromSuperview()
    tabBar = nil
    searchBar = nil

    let tabs = makeBar(items.indices.map(makeItem))
    tabBar = tabs
    if showSearch && !items.isEmpty {
      let search = makeBar([
        {
          let item = UITabBarItem(title: nil, image: UIImage(systemName: "magnifyingglass"), tag: -1)
          item.accessibilityLabel = "Search"
          return item
        }()
      ])
      searchBar = search
      if Self.drawsGlass {
        // Round button: the glass is `searchDiameter` wide, and the gap is measured between the glass
        // edges, so the frames overlap by the two insets minus the gap.
        let overlap = 2 * Self.glassInset - Self.searchGap
        NSLayoutConstraint.activate([
          tabs.leadingAnchor.constraint(equalTo: container.leadingAnchor),
          tabs.trailingAnchor.constraint(equalTo: search.leadingAnchor, constant: overlap),
          search.trailingAnchor.constraint(equalTo: container.trailingAnchor),
          search.widthAnchor.constraint(equalToConstant: Self.searchDiameter + 2 * Self.glassInset),
        ])
      } else {
        // The standard bar fills its frame: one item's share of the width, like another tab.
        NSLayoutConstraint.activate([
          tabs.leadingAnchor.constraint(equalTo: container.leadingAnchor),
          tabs.trailingAnchor.constraint(equalTo: search.leadingAnchor, constant: -Self.searchGap),
          search.trailingAnchor.constraint(equalTo: container.trailingAnchor),
          search.widthAnchor.constraint(
            equalTo: container.widthAnchor, multiplier: 1 / CGFloat(items.count + 1)),
        ])
      }
      for bar in [tabs, search] {
        NSLayoutConstraint.activate([
          bar.topAnchor.constraint(equalTo: container.topAnchor),
          bar.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
      }
    } else {
      NSLayoutConstraint.activate([
        tabs.leadingAnchor.constraint(equalTo: container.leadingAnchor),
        tabs.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        tabs.topAnchor.constraint(equalTo: container.topAnchor),
        tabs.bottomAnchor.constraint(equalTo: container.bottomAnchor),
      ])
    }
    applyAppearance()
    applySelection()
  }

  private var bars: [UITabBar] { [tabBar, searchBar].compactMap { $0 } }

  // MARK: Style

  /// Glass by default. The label style goes through the appearance of every layout (stacked, inline and
  /// compact inline), so it applies on iPhone and iPad alike.
  private func applyAppearance() {
    for bar in bars {
      let appearance = UITabBarAppearance()
      appearance.configureWithDefaultBackground()
      if let lensColor { appearance.selectionIndicatorTintColor = lensColor }
      if let attributes = textStyle.attributes {
        for layout in [
          appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
          appearance.compactInlineLayoutAppearance,
        ] {
          layout.normal.titleTextAttributes = attributes
          layout.selected.titleTextAttributes = attributes
        }
      }
      bar.standardAppearance = appearance
      bar.scrollEdgeAppearance = appearance
      bar.tintColor = accent
    }
  }

  /// Light / dark as chosen by the Flutter app, which may differ from the system.
  private func setDark(_ raw: Any?) {
    guard let dark = raw as? Bool else { return }
    container.overrideUserInterfaceStyle = dark ? .dark : .light
  }

  // MARK: Selection

  /// Selects `selectedIndex` in the tab bar. An index outside the items leaves nothing selected
  /// instead of crashing. The search bar never keeps a selection.
  private func applySelection() {
    if let tabBar {
      tabBar.selectedItem = tabBar.items?.indices.contains(selectedIndex) == true
        ? tabBar.items?[selectedIndex] : nil
    }
    searchBar?.selectedItem = nil
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    if tabBar === searchBar {
      // A button, not a tab: give the selection back to the tab that has it.
      applySelection()
      // UIKit selects the tapped item after this callback returns: clear it once that is done.
      DispatchQueue.main.async { [weak self] in self?.applySelection() }
      channel.invokeMethod("onSearchTap", arguments: nil)
      return
    }
    guard let index = tabBar.items?.firstIndex(of: item) else { return }
    selectedIndex = index
    searchBar?.selectedItem = nil
    channel.invokeMethod("onTap", arguments: index)
  }

  // MARK: Channel

  func handle(_ call: FlutterMethodCall, result: FlutterResult) {
    switch call.method {
    case "getIntrinsicSize":
      guard let bar = tabBar else { return result(["width": 0.0, "height": 0.0]) }
      let size = bar.sizeThatFits(
        CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
      result(["width": Double(size.width), "height": Double(size.height)])

    case "setIndex":
      if let index = (call.arguments as? NSNumber)?.intValue, items.indices.contains(index) {
        selectedIndex = index
        applySelection()
      }
      result(nil)

    case "updateItems":
      items = TabBarModel.parseItems(call.arguments)
      if selectedIndex >= items.count { selectedIndex = max(0, items.count - 1) }
      rebuild()
      result(nil)

    case "setBadge":
      if let args = call.arguments as? [String: Any],
        let index = (args["index"] as? NSNumber)?.intValue, items.indices.contains(index)
      {
        items[index].badge = (args["value"] as? NSNumber)?.intValue
        tabBar?.items?[safe: index]?.badgeValue = items[index].badgeText
      }
      result(nil)

    case "setAccent":
      accent = TabBarModel.color(call.arguments)
      applyAppearance()
      result(nil)

    case "setLensColor":
      lensColor = TabBarModel.color(call.arguments)
      applyAppearance()
      result(nil)

    case "setTextStyle":
      textStyle = TabTextStyle(call.arguments)
      applyAppearance()
      result(nil)

    case "setBrightness":
      setDark(call.arguments)
      result(nil)

    case "setOptions":
      if let show = (call.arguments as? [String: Any])?["showSearchButton"] as? Bool, show != showSearch {
        showSearch = show
        rebuild()
      }
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

extension Array {
  fileprivate subscript(safe index: Int) -> Element? {
    indices.contains(index) ? self[index] : nil
  }
}
