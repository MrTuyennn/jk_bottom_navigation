import XCTest

/// The system `UITabBar` of `NativeTabBar`, driven through the example app (five tabs; the last one
/// is the settings page with the switches used below).
final class NativeTabBarUITests: XCTestCase {
  private let titles = ["Trang chủ", "Khách hàng", "CTV", "Giao dịch", "Hoa hồng"]

  override func setUp() {
    continueAfterFailure = false
  }

  private func launch() -> XCUIApplication {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
    // The very first touch after a cold launch is swallowed by the bar when it comes from XCUITest
    // (also seen with a plain tap on the already selected tab). Spend it on the selected tab, which
    // changes nothing, so every test starts from the same state.
    sleep(2)
    tabs(app)[0].tap()
    sleep(1)
    return app
  }

  /// Every button of every tab bar, left to right.
  private func tabs(_ app: XCUIApplication) -> [XCUIElement] {
    app.tabBars.allElementsBoundByIndex
      .flatMap { $0.buttons.allElementsBoundByIndex }
      .sorted { $0.frame.minX < $1.frame.minX }
  }

  private func selectedIndexes(_ app: XCUIApplication) -> [Int] {
    tabs(app).enumerated().filter { $0.element.isSelected }.map { $0.offset }
  }

  private func waitForSelection(_ app: XCUIApplication, _ expected: [Int], line: UInt = #line) {
    let deadline = Date().addingTimeInterval(5)
    while Date() < deadline && selectedIndexes(app) != expected { usleep(100_000) }
    XCTAssertEqual(selectedIndexes(app), expected, line: line)
  }

  /// The first row of each page: "Home #1", "Customer #1", "Partner #1", "Transaction #1"; the settings page has "Theme".
  private let pageMarkers = ["Home #1", "Customer #1", "Partner #1", "Transaction #1", "Theme"]

  private func page(_ app: XCUIApplication, _ index: Int) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", pageMarkers[index])).firstMatch
  }

  private func text(_ app: XCUIApplication, _ part: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
  }

  private func setSwitch(_ app: XCUIApplication, _ title: String, on: Bool) {
    let toggle = app.switches.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout: 5), title)
    if (toggle.value as? String == "1") != on { toggle.tap() }
  }

  /// Opens the settings page (the last tab) and comes back to the first tab.
  private func configure(_ app: XCUIApplication, _ block: () -> Void) {
    tabs(app)[4].tap()
    block()
    app.buttons[titles[0]].firstMatch.tap()
    waitForSelection(app, [0])
  }

  func testTapSelectsTabAndTheAppFollows() {
    let app = launch()
    XCTAssertEqual(tabs(app).count, 5)
    waitForSelection(app, [0])
    for index in [3, 1, 4, 2, 0] {
      tabs(app)[index].tap()
      waitForSelection(app, [index])
      XCTAssertTrue(page(app, index).waitForExistence(timeout: 5), pageMarkers[index])
    }
  }

  func testSearchButtonIsASeparateBarAndKeepsTheSelection() {
    let app = launch()
    configure(app) { setSwitch(app, "Show search button", on: true) }
    XCTAssertEqual(app.tabBars.count, 2, "tabs + search")
    XCTAssertEqual(tabs(app).count, 6)
    tabs(app)[2].tap()
    waitForSelection(app, [2])
    tabs(app)[5].tap()  // the search button
    XCTAssertTrue(text(app, "Search tapped").waitForExistence(timeout: 5))
    waitForSelection(app, [2])
    tabs(app)[1].tap()
    waitForSelection(app, [1])
    configure(app) { setSwitch(app, "Show search button", on: false) }
    XCTAssertEqual(app.tabBars.count, 1)
  }

  func testThemeChangeKeepsTheSelection() {
    let app = launch()
    tabs(app)[3].tap()
    waitForSelection(app, [3])
    tabs(app)[4].tap()
    for mode in ["Dark", "Light", "System"] {
      app.buttons[mode].firstMatch.tap()
      sleep(1)
      waitForSelection(app, [4])
      XCTAssertEqual(tabs(app).count, 5)
    }
  }

  /// Screenshots for the report: light and dark, with and without the search button.
  func testCaptureStates() {
    let app = launch()
    func shot(_ name: String) {
      sleep(2)
      let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
      attachment.name = name
      attachment.lifetime = .keepAlways
      add(attachment)
    }
    shot("1-home-light-or-system")
    tabs(app)[1].tap()
    shot("2-customer")
    tabs(app)[4].tap()
    app.buttons["Dark"].firstMatch.tap()
    shot("3-settings-dark")
    setSwitch(app, "Show search button", on: true)
    shot("4-search-dark")
    app.buttons["Light"].firstMatch.tap()
    shot("5-search-light")
    tabs(app)[0].tap()
    shot("6-home-search-light")
  }
}
