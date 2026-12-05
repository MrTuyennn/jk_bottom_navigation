import CoreGraphics
import Testing

@testable import jk_bottom_navigation

/// Unit tests for the lens formulas (mirrors LensPhysicsTest.kt on Android).
struct LensPhysicsTests {
  private func close(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 1e-4 }

  @Test func stretchIsClampedAndSymmetric() {
    #expect(close(LensPhysics.stretch(velocityX: 0), 0))
    #expect(close(LensPhysics.stretch(velocityX: 600), 0.5))
    #expect(close(LensPhysics.stretch(velocityX: -600), 0.5))
    #expect(close(LensPhysics.stretch(velocityX: 5000), 1))
    #expect(close(LensPhysics.stretch(velocityX: 5000, reduceMotion: true), 0))
  }

  @Test func lensScaleFollowsFormula() {
    #expect(close(LensPhysics.lensScaleX(stretch: 0, holding: false), 1))
    #expect(close(LensPhysics.lensScaleX(stretch: 1, holding: false), 1.55))
    #expect(close(LensPhysics.lensScaleX(stretch: 0, holding: true), 1.16))
    #expect(close(LensPhysics.lensScaleX(stretch: 1, holding: true), 1.16 * 1.55))
    #expect(close(LensPhysics.lensScaleY(stretch: 1, holding: false), 1 / 1.18))
    #expect(close(LensPhysics.lensScaleY(stretch: 0, holding: true), 1.12))
    #expect(close(LensPhysics.lensScaleX(stretch: 1, holding: true, reduceMotion: true), 1))
    #expect(close(LensPhysics.lensScaleY(stretch: 1, holding: true, reduceMotion: true), 1))
  }

  @Test func iconScaleFallsOffWithDistance() {
    #expect(close(LensPhysics.iconScale(distance: 0, tabWidth: 100, holding: true), 1.32))
    #expect(close(LensPhysics.iconScale(distance: 0, tabWidth: 100, holding: false), 1.08))
    #expect(close(LensPhysics.iconScale(distance: 45, tabWidth: 100, holding: true), 1 + 0.32 * 0.5))
    #expect(close(LensPhysics.iconScale(distance: 90, tabWidth: 100, holding: true), 1))
    #expect(close(LensPhysics.iconScale(distance: -500, tabWidth: 100, holding: true), 1))
    #expect(close(LensPhysics.iconScale(distance: 0, tabWidth: 100, holding: true, reduceMotion: true), 1))
  }

  @Test func geometry() {
    #expect(close(LensPhysics.center(of: 0, tabWidth: 100), 50))
    #expect(close(LensPhysics.center(of: 2, tabWidth: 100), 250))
    #expect(close(LensPhysics.clampLens(x: -20, tabWidth: 100, count: 4), 50))
    #expect(close(LensPhysics.clampLens(x: 999, tabWidth: 100, count: 4), 350))
    #expect(close(LensPhysics.clampLens(x: 120, tabWidth: 100, count: 4), 120))
    #expect(LensPhysics.index(at: -5, tabWidth: 100, count: 4) == 0)
    #expect(LensPhysics.index(at: 150, tabWidth: 100, count: 4) == 1)
    #expect(LensPhysics.index(at: 400, tabWidth: 100, count: 4) == 3)
  }

  @Test func glassFormulas() {
    #expect(close(LensPhysics.lensLift(holdProgress: 0), 0))
    #expect(close(LensPhysics.lensLift(holdProgress: 1), 5))
    #expect(close(LensPhysics.lensLift(holdProgress: 1, reduceMotion: true), 0))
    #expect(close(LensPhysics.rimStrength(holdProgress: 0), 0.3))
    #expect(close(LensPhysics.rimStrength(holdProgress: 1), 1))
    #expect(close(LensPhysics.dispersionShift(stretch: 0), 1.5))
    #expect(close(LensPhysics.dispersionShift(stretch: 1), 3.5))
    #expect(LensPhysics.glassRimBand > 0 && LensPhysics.glassRimBand < LensPhysics.liftHeadroom)
  }

  @Test func tapSlop() {
    #expect(LensPhysics.isTap(movement: 7.9))
    #expect(!LensPhysics.isTap(movement: 8))
  }

  @Test func argbColorParsing() {
    #expect(TabBarModel.color(nil) == nil)
    #expect(TabBarModel.color(0xFF2196F3 as Int64) != nil)
  }
}
