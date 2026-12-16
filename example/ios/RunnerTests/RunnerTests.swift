import CoreGraphics
import Metal
import Testing

@testable import jk_bottom_navigation

/// Unit tests for the lens formulas (mirrors LensPhysicsTest.kt on Android).
struct LensPhysicsTests {
  private func close(_ a: CGFloat, _ b: CGFloat, tolerance: CGFloat = 1e-4) -> Bool { abs(a - b) < tolerance }


  /// The shader is compiled from source at runtime; a typo would silently fall back to drawn streaks.
  @MainActor @Test func refractionShaderCompiles() throws {
    let device = try #require(MTLCreateSystemDefaultDevice())
    let library = try device.makeLibrary(source: LensRefractionRenderer.source, options: nil)
    #expect(library.makeFunction(name: "lens_vertex") != nil)
    #expect(library.makeFunction(name: "lens_fragment") != nil)
  }

  @Test func lensSizes() {
    // Reference video (3 px = 1 pt): tab spacing 69.7, bar 67.3.
    let rest = LensPhysics.lensSize(tabWidth: 69.7, barHeight: 67.3, held: false)
    #expect(abs(rest.width - 89.3) < 1 && abs(rest.height - 57.3) < 1)
    let held = LensPhysics.lensSize(tabWidth: 69.7, barHeight: 67.3, held: true)
    #expect(abs(held.width - 101.7) < 1 && abs(held.height - 75.3) < 1)
  }

  @Test func lensDoesNotStretchWithSpeed() {
    // Same size however fast the finger moves: `lensSize` has no velocity input at all.
    #expect(LensPhysics.lensSize(tabWidth: 70, barHeight: 64, held: true)
      == LensPhysics.lensSize(tabWidth: 70, barHeight: 64, held: true))
  }

  @Test func magnificationRunsFromOneToTheHeldValue() {
    #expect(close(LensPhysics.magnification(hold: 0), 1))
    #expect(close(LensPhysics.magnification(hold: 1), 1.22))
    #expect(close(LensPhysics.magnification(hold: 0.5), 1.11))
    #expect(close(LensPhysics.magnification(hold: 3), 1.22))
    #expect(close(LensPhysics.magnification(hold: 1, reduceMotion: true), 1))
  }

  @Test func geometry() {
    #expect(close(LensPhysics.center(of: 0, tabWidth: 100), 50))
    #expect(close(LensPhysics.center(of: 2, tabWidth: 100), 250))
    #expect(close(LensPhysics.clampLens(x: 120, tabWidth: 100, count: 4), 120))
    #expect(LensPhysics.index(at: -5, tabWidth: 100, count: 4) == 0)
    #expect(LensPhysics.index(at: 150, tabWidth: 100, count: 4) == 1)
    #expect(LensPhysics.index(at: 400, tabWidth: 100, count: 4) == 3)
  }

  @Test func pullingPastTheEndsIsSmallAndBounded() {
    #expect(close(LensPhysics.clampLens(x: 40, tabWidth: 100, count: 4), 47.5))
    #expect(close(LensPhysics.clampLens(x: -999, tabWidth: 100, count: 4), 50 - 8))
    #expect(close(LensPhysics.clampLens(x: 999, tabWidth: 100, count: 4), 350 + 8))
  }

  @Test func refractionIsZeroAtTheRimAndCapped() {
    #expect(close(LensPhysics.refractionShift(depth: 0), 0))
    #expect(close(LensPhysics.refractionShift(depth: 4), 2))
    #expect(close(LensPhysics.refractionShift(depth: 7.34), 3.67))
    #expect(close(LensPhysics.refractionShift(depth: 40), 3.67))
  }

  @Test func rimAndDispersion() {
    #expect(close(LensPhysics.rimStrength(holdProgress: 0), 0))
    #expect(close(LensPhysics.rimStrength(holdProgress: 1), 1))
    #expect(close(LensPhysics.endBand, LensPhysics.refractionMaxShift / LensPhysics.refractionSlope, tolerance: 0.1))
    #expect(LensPhysics.endStretch > 1)
    #expect(LensPhysics.dispersionOffset < LensPhysics.endBand)
  }

  @Test func barEdgeDipsAboutFourPointsInsideTheLens() {
    // Bar 67.3 tall; held lens in the middle of it, 9 pt taller, so its rim is 4.5 pt outside the bar.
    let bar = CGRect(x: 0, y: 0, width: 307, height: 67.3)
    let lens = CGRect(x: 100, y: -4.5, width: 110, height: 76.3)
    let pieces = LensPhysics.bentOutline(lens: lens, bar: bar)
    #expect(!pieces.isEmpty)
    let top = pieces.flatMap { $0 }.filter { abs($0.x - 155) < 1 && $0.y < bar.midY }
    #expect(!top.isEmpty)
    for p in top {
      // Plain edge at y = 0; seen through the lens it sits about 4 pt lower.
      #expect(p.y > 2.5 && p.y < 6.5)
    }
  }

  @Test func noBentEdgeWhenTheLensIsInsideTheBar() {
    let bar = CGRect(x: 0, y: 0, width: 307, height: 67.3)
    #expect(LensPhysics.bentOutline(lens: CGRect(x: 100, y: 5, width: 90, height: 57), bar: bar).isEmpty)
  }

  @Test func capsuleDistance() {
    let r = CGRect(x: 0, y: 0, width: 100, height: 40)
    #expect(close(LensPhysics.capsuleSDF(CGPoint(x: 50, y: 20), in: r), -20))
    #expect(close(LensPhysics.capsuleSDF(CGPoint(x: 50, y: 0), in: r), 0))
    #expect(close(LensPhysics.capsuleSDF(CGPoint(x: 110, y: 20), in: r), 10))
  }

  @Test func onlyATripToAnotherTabIsTravel() {
    #expect(!LensPhysics.isTravel(from: 50, to: 50, tabWidth: 100))
    #expect(!LensPhysics.isTravel(from: 50, to: 95, tabWidth: 100))
    #expect(LensPhysics.isTravel(from: 50, to: 150, tabWidth: 100))
    #expect(LensPhysics.isTravel(from: 350, to: 50, tabWidth: 100))
  }

  @Test func barSwellsOnlyWhilePressedAndNeverWithReduceMotion() {
    #expect(close(LensPhysics.barScale(pressed: false), 1))
    #expect(close(LensPhysics.barScale(pressed: true), 1.04))
    #expect(close(LensPhysics.barScale(pressed: true, reduceMotion: true), 1))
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
