import CoreGraphics
import Foundation

/// Pure formulas for the lens behaviour. Mirrors `LensPhysics.kt` on Android.
public enum LensPhysics {
  /// Long-press duration before the lens is "held".
  public static let longPressDuration: Double = 0.25
  /// Movement (pt) before the long press that still counts as a tap.
  public static let tapSlop: CGFloat = 8
  /// Spring damping ratio used for tap / release (bouncy).
  public static let springDamping: Double = 0.58
  /// Spring response (seconds).
  public static let springResponse: Double = 0.42
  /// Lens scale while held.
  public static let holdScaleX: CGFloat = 1.16
  public static let holdScaleY: CGFloat = 1.12
  /// Velocity (pt/s) giving full stretch.
  public static let maxStretchVelocity: CGFloat = 1200

  /// stretch = clamp(|vx| / 1200, 0, 1). Always 0 when `reduceMotion`.
  public static func stretch(velocityX: CGFloat, reduceMotion: Bool = false) -> CGFloat {
    if reduceMotion { return 0 }
    return min(max(abs(velocityX) / maxStretchVelocity, 0), 1)
  }

  /// Horizontal lens scale: hold scale × (1 + stretch·0.55).
  public static func lensScaleX(stretch: CGFloat, holding: Bool, reduceMotion: Bool = false) -> CGFloat {
    if reduceMotion { return 1 }
    let base: CGFloat = holding ? holdScaleX : 1
    return base * (1 + stretch * 0.55)
  }

  /// Vertical lens scale: hold scale / (1 + stretch·0.18).
  public static func lensScaleY(stretch: CGFloat, holding: Bool, reduceMotion: Bool = false) -> CGFloat {
    if reduceMotion { return 1 }
    let base: CGFloat = holding ? holdScaleY : 1
    return base / (1 + stretch * 0.18)
  }

  /// iconScale = 1 + k·max(0, 1 − dist/(tabWidth·0.9)); k = 0.32 held, 0.08 otherwise.
  public static func iconScale(distance: CGFloat, tabWidth: CGFloat, holding: Bool, reduceMotion: Bool = false) -> CGFloat {
    if reduceMotion || tabWidth <= 0 { return 1 }
    let k: CGFloat = holding ? 0.32 : 0.08
    return 1 + k * max(0, 1 - abs(distance) / (tabWidth * 0.9))
  }

  /// Centre x of tab `index`.
  public static func center(of index: Int, tabWidth: CGFloat) -> CGFloat {
    (CGFloat(index) + 0.5) * tabWidth
  }

  /// Clamps the lens centre so the lens stays inside the bar.
  public static func clampLens(x: CGFloat, tabWidth: CGFloat, count: Int) -> CGFloat {
    guard count > 0 else { return 0 }
    let lo = tabWidth / 2
    let hi = tabWidth * CGFloat(count) - tabWidth / 2
    return min(max(x, lo), hi)
  }

  /// Tab index under x.
  public static func index(at x: CGFloat, tabWidth: CGFloat, count: Int) -> Int {
    guard count > 0, tabWidth > 0 else { return 0 }
    return min(max(Int(floor(x / tabWidth)), 0), count - 1)
  }

  // MARK: Glass

  /// Empty space above the bar so the lifted lens can rise over its top edge.
  public static let liftHeadroom: CGFloat = 10
  /// How far (pt) the held lens rises.
  public static let maxLift: CGFloat = 5

  /// Width (pt) of the rim band where icons show chromatic dispersion fringes.
  public static let glassRimBand: CGFloat = 6

  /// Offset (pt) of the orange / cyan dispersion copies: 1.5 + 2·stretch.
  public static func dispersionShift(stretch: CGFloat) -> CGFloat {
    1.5 + 2 * min(max(stretch, 0), 1)
  }

  /// Lens lift: 5pt × hold progress (0 with reduce motion).
  public static func lensLift(holdProgress: CGFloat, reduceMotion: Bool = false) -> CGFloat {
    reduceMotion ? 0 : maxLift * min(max(holdProgress, 0), 1)
  }

  /// Rim highlight opacity: 0.3 at rest → 1 while held.
  public static func rimStrength(holdProgress: CGFloat) -> CGFloat {
    0.3 + 0.7 * min(max(holdProgress, 0), 1)
  }

  /// Whether a gesture that moved `distance` before the long press is a tap.
  public static func isTap(movement distance: CGFloat) -> Bool {
    distance < tapSlop
  }
}
