import XCTest

/// Drives the lens tab bar like a finger (long press + drag + hold) so screenshots of the held
/// lens can be captured from outside with `xcrun simctl io booted screenshot`.
/// Each phase holds still for a few seconds; see tool/ios_screenshots.sh.
final class LensScreenshotUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  func testCaptureLensStates() {
    let app = XCUIApplication()
    app.launch()
    let window = app.windows.firstMatch
    XCTAssertTrue(window.waitForExistence(timeout: 20))

    // Tab bar centre line and tab centres, as fractions of the window (iPhone 17 Pro layout).
    func point(_ x: CGFloat) -> XCUICoordinate {
      window.coordinate(withNormalizedOffset: CGVector(dx: x / 402, dy: 793 / 874))
    }
    let chats: CGFloat = 63, calls: CGFloat = 132, contacts: CGFloat = 201, settings: CGFloat = 339

    // Phase 1 (≈4 s): resting state.
    sleep(4)

    // Phase 2 (≈4 s): held lens parked between Calls and Contacts.
    point(chats).press(
      forDuration: 0.6, thenDragTo: point((calls + contacts) / 2),
      withVelocity: XCUIGestureVelocity(300), thenHoldForDuration: 4)
    sleep(2)

    // Phase 3 (≈4 s): fast drag to Settings and hold there.
    point(contacts).press(
      forDuration: 0.6, thenDragTo: point(settings),
      withVelocity: .fast, thenHoldForDuration: 4)
    sleep(4)
  }
}

/// Tap and drag really change the selected tab (the example's app bar shows the tab's title).
final class LensInteractionUITests: XCTestCase {
  private let tabs = ["Trang chủ", "Khách hàng", "CTV", "Giao dịch", "Hoa hồng"]

  override func setUp() {
    continueAfterFailure = false
  }

  private func launch() -> XCUIApplication {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.buttons[tabs[0]].firstMatch.waitForExistence(timeout: 20))
    return app
  }

  private func centre(_ element: XCUIElement) -> XCUICoordinate {
    element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
  }

  private func waitUntilSelected(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    let selected = NSPredicate(format: "isSelected == true")
    let result = XCTWaiter().wait(for: [expectation(for: selected, evaluatedWith: element)], timeout: 5)
    XCTAssertEqual(result, .completed, file: file, line: line)
  }

  func testTapSelectsTab() {
    let app = launch()
    let target = app.buttons[tabs[3]].firstMatch
    centre(target).tap()
    waitUntilSelected(target)
    XCTAssertFalse(app.buttons[tabs[0]].firstMatch.isSelected)
  }

  func testHoldAndDragSelectsTabUnderTheFinger() {
    let app = launch()
    let first = app.buttons[tabs[0]].firstMatch
    let third = app.buttons[tabs[2]].firstMatch
    centre(first).press(forDuration: 0.5, thenDragTo: centre(third))
    waitUntilSelected(third)
    XCTAssertFalse(first.isSelected)
  }

  func testSlidingWithoutWaitingSelectsTabUnderTheFinger() {
    let app = launch()
    let first = app.buttons[tabs[0]].firstMatch
    let third = app.buttons[tabs[2]].firstMatch
    // Far shorter than the hold: the lens reacts to the touch at once and follows the finger.
    centre(first).press(forDuration: 0.02, thenDragTo: centre(third))
    waitUntilSelected(third)
    XCTAssertFalse(first.isSelected)
  }

  /// The example starts with `changePageWhileDragging` on, which selects before the finger lifts.
  /// With it off, only the release may select.
  func testSelectionIsCommittedOnReleaseWithoutPageChangeWhileDragging() {
    let app = launch()
    let settings = app.buttons[tabs[4]].firstMatch
    centre(settings).tap()
    waitUntilSelected(settings)
    let toggle = app.switches.firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    let off = NSPredicate(format: "value == '0'")
    XCTAssertEqual(XCTWaiter().wait(for: [expectation(for: off, evaluatedWith: toggle)], timeout: 5), .completed)

    let second = app.buttons[tabs[1]].firstMatch
    centre(second).tap()
    waitUntilSelected(second)
    let fourth = app.buttons[tabs[3]].firstMatch
    centre(second).press(forDuration: 0.5, thenDragTo: centre(fourth))
    waitUntilSelected(fourth)
    XCTAssertFalse(second.isSelected)
  }

  func testReleasingOnTheSameTabKeepsItSelected() {
    let app = launch()
    let first = app.buttons[tabs[0]].firstMatch
    centre(first).press(forDuration: 0.5)
    waitUntilSelected(first)
  }
}
