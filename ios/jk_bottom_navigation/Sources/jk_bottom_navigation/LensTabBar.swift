import SwiftUI
import UIKit

/// SwiftUI builds a lot lazily the first time a view type animates (type caches, mask and glass
/// layers): a few hundred ms, which would otherwise swallow the animation of the first tap. So once
/// per process, shortly after launch, an all but invisible copy of the tabs makes one trip.
@MainActor
private enum Rehearsal {
  static var done = false
}

@MainActor
private enum Haptics {
  static let selection = UISelectionFeedbackGenerator()
  static let impact = UIImpactFeedbackGenerator(style: .light)
}

private enum GlassTone {
  /// Fill of the resting pill. The bar and the lens are untinted system glass: any dark tint
  /// dulls the colours they pick up from the page.
  static func pill(_ scheme: ColorScheme) -> Double { scheme == .dark ? 0.48 : 0.10 }
}

/// Floating capsule tab bar with a draggable "lens", plus optional round search button.
///
/// What is system glass and what is drawn here:
/// * iOS 26+: the bar, the search button and the held lens body are system Liquid Glass.
/// * Always ours: the resting pill, the magnified copy of the tabs inside the lens, the sideways
///   pull and colour fringe at its ends, the bent bar edge and the prism rim. The Flutter content
///   behind the lens is refracted per pixel by `LensRefractionView`; where that isn't possible,
///   drawn rainbow streaks stand in for it. There is no per-pixel
///   refraction (no Metal shader, see doc/COMPATIBILITY.md), so these are drawn from geometry.
struct LensTabBar: View {
  @ObservedObject var model: TabBarModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.colorScheme) private var colorScheme
  @Namespace private var glassNamespace
  @Namespace private var rehearsalNamespace
  @State private var rehearsal: TabBarModel?

  var body: some View {
    GeometryReader { geo in
      let barHeight = max(geo.size.height - LensPhysics.liftHeadroom - LensPhysics.bottomRoom, 1)
      bar(height: barHeight)
        .background {
          if let rehearsal {
            TabsCapsule(model: rehearsal, reduceMotion: false, glassNamespace: rehearsalNamespace, rehearsing: true)
              .opacity(0.01)
              .allowsHitTesting(false)
              .accessibilityHidden(true)
          }
        }
        .padding(.horizontal, LensPhysics.sideRoom)
        .frame(width: geo.size.width, height: barHeight)
        .offset(y: LensPhysics.liftHeadroom)
    }
    .ignoresSafeArea()
    .onAppear { rehearse() }
  }

  private func rehearse() {
    guard !Rehearsal.done, !reduceMotion, model.items.count > 1 else { return }
    Rehearsal.done = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
      // Its own model, with no callbacks: nothing it does reaches Flutter.
      let copy = TabBarModel(params: [:])
      copy.items = model.items
      copy.selected = 0
      copy.accent = model.accent
      copy.lensColor = model.lensColor
      copy.textStyle = model.textStyle
      rehearsal = copy
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { rehearsal = nil }
    }
  }

  private var layoutAnimation: Animation {
    reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.38, dampingFraction: 0.8)
  }

  @ViewBuilder
  private func bar(height: CGFloat) -> some View {
    if #available(iOS 26.0, *) {
      GlassEffectContainer(spacing: 12) {
        HStack(spacing: LensPhysics.actionGap) {
          TabsCapsule(model: model, reduceMotion: reduceMotion, glassNamespace: glassNamespace)
          if model.showSearch {
            SearchButton(action: model.onSearchTap)
              .frame(width: height, height: height)
              .glassEffect(.regular.interactive(), in: .circle)
              .glassEffectID("search", in: glassNamespace)
          }
        }
      }
      .animation(layoutAnimation, value: model.showSearch)
    } else {
      HStack(spacing: LensPhysics.actionGap) {
        TabsCapsule(model: model, reduceMotion: reduceMotion, glassNamespace: glassNamespace)
        if model.showSearch {
          SearchButton(action: model.onSearchTap)
            .frame(width: height, height: height)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(BarRim(shape: Circle()))
            .shadow(color: .black.opacity(0.14), radius: 8, y: 4)
            .transition(.scale.combined(with: .opacity))
        }
      }
      .animation(layoutAnimation, value: model.showSearch)
    }
  }
}

/// Fallback bar edge (before iOS 26): a thin bright line, brighter on top, and a soft glow
/// about 5 pt wide inside it that fades out towards the ends.
private struct BarRim<S: InsettableShape>: View {
  let shape: S

  var body: some View {
    ZStack {
      shape.strokeBorder(
        LinearGradient(
          colors: [Color.white.opacity(0.55), Color.white.opacity(0.10), Color.white.opacity(0.32)],
          startPoint: .top, endPoint: .bottom),
        lineWidth: 1)
      shape.strokeBorder(Color.white.opacity(0.20), lineWidth: 5)
        .blur(radius: 3)
        .mask(
          LinearGradient(
            stops: [
              .init(color: .black, location: 0), .init(color: .clear, location: 0.3),
              .init(color: .clear, location: 0.7), .init(color: .black, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        )
        .clipShape(shape)
    }
    .allowsHitTesting(false)
  }
}

private struct SearchButton: View {
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 20, weight: .semibold))
        .foregroundStyle(Color.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("Search"))
  }
}

/// Where the lens is, in the coordinates of the tab row.
private struct LensLayout {
  let x: CGFloat
  let midY: CGFloat
  let size: CGSize
  let hold: CGFloat
  let rowWidth: CGFloat
  let rowHeight: CGFloat
  let tabWidth: CGFloat

  var magnification: CGFloat { LensPhysics.magnification(hold: hold) }
  /// Width of the two end zones; 0 at rest, so the lens is then one magnified region.
  var band: CGFloat { LensPhysics.endBand * hold }
  var innerLeft: CGFloat { x - size.width / 2 + band }
  var innerRight: CGFloat { x + size.width / 2 - band }
  var rect: CGRect {
    CGRect(x: x - size.width / 2, y: midY - size.height / 2, width: size.width, height: size.height)
  }

  var capsule: some View {
    Capsule().frame(width: size.width, height: size.height).position(x: x, y: midY)
  }

  /// Where the lens recolours and magnifies. At rest a little narrower than the pill.
  var contentCapsule: some View {
    Capsule()
      .frame(width: max(size.width - 2 * LensPhysics.restContentInset * (1 - hold), 0), height: size.height)
      .position(x: x, y: midY)
  }

  /// Content x (in the row) that the magnified middle part draws at screen x `screenX`.
  func content(at screenX: CGFloat) -> CGFloat { x + (screenX - x) / magnification }
}

/// The bar's capsule, joined with the lens wherever the lens is taller than the bar.
@available(iOS 26.0, *)
private struct BarWithLens: Shape {
  var lensX: CGFloat
  var lensSize: CGSize
  var scale: CGFloat
  var anchorX: CGFloat
  /// Margin between the shape's rect and the bar itself.
  let room: CGSize

  var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGSize.AnimatableData>, AnimatablePair<CGFloat, CGFloat>> {
    get { .init(.init(lensX, lensSize.animatableData), .init(scale, anchorX)) }
    set {
      lensX = newValue.first.first
      lensSize.animatableData = newValue.first.second
      scale = newValue.second.first
      anchorX = newValue.second.second
    }
  }

  func path(in rect: CGRect) -> Path {
    let anchor = CGPoint(x: rect.minX + anchorX, y: rect.midY)
    let transform = CGAffineTransform(translationX: anchor.x, y: anchor.y)
      .scaledBy(x: scale, y: scale)
      .translatedBy(x: -anchor.x, y: -anchor.y)
    return unscaledPath(in: rect).applying(transform)
  }

  private func unscaledPath(in rect: CGRect) -> Path {
    let bar = rect.insetBy(dx: room.width, dy: room.height)
    let barPath = Capsule().path(in: bar)
    guard lensSize.height > bar.height else { return barPath }
    let lens = CGRect(
      x: rect.minX + lensX - lensSize.width / 2, y: bar.midY - lensSize.height / 2,
      width: lensSize.width, height: lensSize.height)
    return barPath.union(Capsule().path(in: lens))
  }
}

/// iOS 26: the bar's system glass, shaped to take in the held lens.
private struct BarGlass: ViewModifier {
  let layout: LensLayout
  let endPadding: CGFloat
  let scale: CGFloat
  let anchorX: CGFloat
  let namespace: Namespace.ID

  func body(content: Content) -> some View {
    if #available(iOS 26.0, *) {
      content
        .glassEffect(
          .regular,
          // The stack is the tab row; the bar reaches `endPadding` past it on both sides.
          in: BarWithLens(
            lensX: layout.x, lensSize: layout.size, scale: scale, anchorX: anchorX,
            room: CGSize(width: -endPadding, height: 0)))
        .glassEffectID("bar", in: namespace)
    } else {
      content
    }
  }
}

private struct TabsCapsule: View {
  /// Space at both ends of the bar, so the wide lens stays inside it.
  static let endPadding: CGFloat = 14

  @ObservedObject var model: TabBarModel
  let reduceMotion: Bool
  let glassNamespace: Namespace.ID
  /// This is the invisible copy of `Rehearsal`: it taps itself once, without haptics.
  var rehearsing = false
  @Environment(\.colorScheme) private var colorScheme

  /// Lens centre while touched. `nil` = centre of the selected tab.
  @State private var lensX: CGFloat?
  @State private var lifted = false
  @State private var touchActive = false
  @State private var previewIndex: Int?
  @State private var sentDuringTouch: Int?
  @State private var glideUntil = Date.distantPast
  @State private var holdTick: DispatchWorkItem?
  /// A tap sent the lens to another tab: it stays glass until this moment.
  @State private var travelUntil = Date.distantPast
  @State private var landing: DispatchWorkItem?
  /// The bar is swollen. Kept apart from `lifted`: it has its own, bouncier spring.
  @State private var pressed = false
  @State private var pressedAt = Date.distantPast
  @State private var release: DispatchWorkItem?
  @GestureState private var touching = false
  @StateObject private var refraction = LensRefractionState()
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

  private static let space = "jk_tabs"

  private var accent: Color { model.accent ?? .blue }

  private var bounceAnimation: Animation {
    .spring(response: LensPhysics.barBounceResponse, dampingFraction: LensPhysics.barBounceDamping)
  }

  private var settleAnimation: Animation {
    reduceMotion
      ? .easeOut(duration: 0.15)
      : .spring(response: LensPhysics.settleResponse, dampingFraction: LensPhysics.settleDamping)
  }

  var body: some View {
    GeometryReader { geo in
      let count = max(model.items.count, 1)
      let tabWidth = geo.size.width / CGFloat(count)
      let height = geo.size.height
      // Reduce Motion: the pill only moves; it never turns into the lens.
      let glass = lifted && !reduceMotion
      let hold: CGFloat = glass ? 1 : 0
      let layout = LensLayout(
        x: lensX ?? LensPhysics.center(of: model.selected, tabWidth: tabWidth),
        midY: height / 2,
        size: LensPhysics.lensSize(tabWidth: tabWidth, barHeight: height, held: glass),
        hold: hold, rowWidth: tabWidth * CGFloat(count), rowHeight: height, tabWidth: tabWidth)
      /// The bar around these tabs, in this stack's coordinates.
      let barRect = CGRect(x: -Self.endPadding, y: 0, width: geo.size.width + Self.endPadding * 2, height: height)

      let barScale = LensPhysics.barScale(pressed: pressed, reduceMotion: reduceMotion)
      // Next to the action button the bar swells away from it.
      let anchorX = barRect.minX + barRect.width * (model.showSearch ? 0.9 : 0.5)

      ZStack(alignment: .topLeading) {
        barSurface(layout, bar: barRect)

        // Resting selection: a dim pill. Held, it fades out into clear glass.
        Capsule()
          .fill(model.lensColor ?? Color.black.opacity(GlassTone.pill(colorScheme)))
          .frame(width: layout.size.width, height: layout.size.height)
          .position(x: layout.x, y: layout.midY)
          .opacity(glass ? 0 : 1)
          .accessibilityHidden(true)

        // iOS 26: clear Liquid Glass lens *behind* the icons (glass frosts whatever it covers,
        // so icons stay on top and sharp). Own container so it doesn't merge with the bar glass.
        if #available(iOS 26.0, *) {
          GlassEffectContainer {
            // Untinted: a dark tint kills the colours the glass picks up from the page.
            Capsule()
              .fill(model.lensColor?.opacity(0.4) ?? accent.opacity(0.06))
              // Not .interactive(): that inflates the glass on touch, past our rim.
              .glassEffect(.clear, in: .capsule)
          }
          .opacity(Double(hold))
          // Position and size take the same animation as the rim, so the glass travels with it.
          .frame(width: layout.size.width, height: layout.size.height)
          .position(x: layout.x, y: layout.midY)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
        } else {
          // Before iOS 26: a clear lens is a faint lightening of the bar.
          Capsule()
            .fill(Color.white.opacity(0.07))
            .frame(width: layout.size.width, height: layout.size.height)
            .position(x: layout.x, y: layout.midY)
            .opacity(glass ? 1 : 0)
            .accessibilityHidden(true)
        }

        refractionLayer(layout, bar: barRect, active: glass && !reduceTransparency)

        BentBarEdge(layout: layout, bar: barRect)
          .opacity(Double(hold))
          .allowsHitTesting(false)
          .accessibilityHidden(true)

        // Under the tabs, so the streaks never cover a label.
        if !refraction.available && !reduceTransparency {
          LensPrism(layout: layout, bar: barRect)
            .opacity(Double(hold))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }

        content(layout)

        LensRim(strength: LensPhysics.rimStrength(holdProgress: hold))
          .frame(width: layout.size.width, height: layout.size.height)
          .position(x: layout.x, y: layout.midY)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .frame(width: geo.size.width, height: height, alignment: .topLeading)
      // The content scales here and the glass scales through its shape, by the same amount.
      .scaleEffect(barScale, anchor: UnitPoint(x: anchorX / max(geo.size.width, 1), y: 0.5))
      .modifier(
        BarGlass(
          layout: layout, endPadding: Self.endPadding, scale: barScale, anchorX: anchorX,
          namespace: glassNamespace))
      .coordinateSpace(name: Self.space)
      .contentShape(Capsule().inset(by: -Self.endPadding))
      .gesture(touchGesture(tabWidth: tabWidth, count: count))
      .modifier(CancelWatcher(touching: touching) { touchCancelled() })
      .onAppear {
        guard rehearsing else { return }
        let target = LensPhysics.center(of: count - 1, tabWidth: tabWidth)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
          touchMoved(target, tabWidth: tabWidth, count: count)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
          touchEnded(tabWidth: tabWidth, count: count)
        }
      }
    }
    .padding(.horizontal, Self.endPadding)
    .accessibilityElement(children: .contain)
  }

  // MARK: Bar

  /// The page behind the bar, seen through the lens. The view covers the bar plus the room the
  /// lens can overhang, and never moves; the lens rect is passed to it frame by frame.
  @ViewBuilder
  private func refractionLayer(_ l: LensLayout, bar: CGRect, active: Bool) -> some View {
    let frame = bar.insetBy(dx: -24, dy: -16)
    LensRefractionView(state: refraction, active: active)
      .frame(width: frame.width, height: frame.height)
      .position(x: frame.midX, y: frame.midY)
      .opacity(Double(l.hold))
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    LensRectReporter(x: l.x, size: l.size, midY: l.midY, origin: frame.origin, state: refraction)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }

  /// The bar's own surface. While held, the lens is part of its shape: otherwise the bar's straight
  /// top and bottom edges show through the clear lens, behind the bent ones.
  @ViewBuilder
  private func barSurface(_ l: LensLayout, bar: CGRect) -> some View {
    if #available(iOS 26.0, *) {
      // Drawn by `BarGlass`, on the whole stack, so the glass stays behind the tabs.
      EmptyView()
    } else {
      ZStack {
        Capsule()
          .fill(.ultraThinMaterial)
          .shadow(color: .black.opacity(0.14), radius: 8, y: 4)
        BarRim(shape: Capsule())
          .mask(
            ZStack {
              Rectangle()
              Capsule()
                .frame(width: l.size.width, height: l.size.height)
                .position(x: l.x - bar.minX, y: l.midY)
                .opacity(Double(l.hold))
                .blendMode(.destinationOut)
            }
            .compositingGroup()
          )
      }
      .frame(width: bar.width, height: bar.height)
      .position(x: bar.midX, y: bar.midY)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }

  // MARK: Content

  /// The tabs, drawn so that exactly one copy shows at any point:
  /// * outside the lens: the plain row;
  /// * in the middle of the lens: the row magnified around the lens centre;
  /// * in the two end zones: stretched further sideways, continuing the magnified row without a jump,
  ///   with an orange and a cyan copy peeking out on either side.
  @ViewBuilder
  private func content(_ l: LensLayout) -> some View {
    let g = l.magnification
    let rowAnchorY: CGFloat = 0.5
    ZStack(alignment: .topLeading) {
      // Outside the lens.
      row(l, color: Color.primary.opacity(colorScheme == .dark ? 1 : 0.78))
        .mask(
          ZStack {
            Rectangle().padding(-Self.endPadding)
            l.contentCapsule.blendMode(.destinationOut)
          }
          .compositingGroup()
        )
        .accessibilityElement(children: .contain)

      // Colour fringes, at the ends only.
      ForEach([false, true], id: \.self) { right in
        endZone(l, right: right, color: Color(red: 1.0, green: 0.55, blue: 0.2), shift: -LensPhysics.dispersionOffset)
        endZone(l, right: right, color: Color(red: 0.25, green: 0.8, blue: 1.0), shift: LensPhysics.dispersionOffset)
      }

      // Middle of the lens.
      row(l, color: accent, active: true)
        .scaleEffect(g, anchor: UnitPoint(x: l.x / max(l.rowWidth, 1), y: rowAnchorY))
        .mask(
          band(l, from: l.innerLeft, to: l.innerRight)
        )
        .mask(l.contentCapsule)
        .accessibilityHidden(true)
        .allowsHitTesting(false)

      // The two ends.
      ForEach([false, true], id: \.self) { right in
        endZone(l, right: right, color: accent, active: true, shift: 0)
      }

      // Badges, once, on top.
      row(l, color: .clear, badges: true)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
  }

  /// A vertical strip of the bar between two screen x positions.
  private func band(_ l: LensLayout, from: CGFloat, to: CGFloat) -> some View {
    Rectangle()
      .frame(width: max(to - from, 0), height: l.rowHeight * 2)
      .position(x: (from + to) / 2, y: l.midY)
  }

  /// One end of the lens. `shift` moves the copy sideways (dispersion).
  @ViewBuilder
  private func endZone(_ l: LensLayout, right: Bool, color: Color, active: Bool = false, shift: CGFloat) -> some View {
    let g = l.magnification
    let edge = right ? l.innerRight : l.innerLeft
    let anchor = l.content(at: edge)
    let stretch = g * (1 + (LensPhysics.endStretch - 1) * l.hold)
    let far = l.size.width
    row(l, color: color, active: active)
      .scaleEffect(x: stretch, y: g, anchor: UnitPoint(x: anchor / max(l.rowWidth, 1), y: 0.5))
      .offset(x: edge - anchor + shift)
      .mask(right ? band(l, from: edge, to: l.x + far) : band(l, from: l.x - far, to: edge))
      .mask(l.contentCapsule)
      .opacity(shift == 0 ? 1 : Double(l.hold) * 0.75)
      .accessibilityHidden(true)
      .allowsHitTesting(false)
  }

  /// One row of tab glyphs. Only the base row (not masked) carries accessibility.
  private func row(_ l: LensLayout, color: Color, badges: Bool = false, active: Bool = false) -> some View {
    HStack(spacing: 0) {
      ForEach(model.items) { item in
        TabCell(
          item: item,
          color: color,
          showBadge: badges,
          active: active,
          textStyle: model.textStyle
        )
        .frame(width: l.tabWidth, height: l.rowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(item.title))
        .accessibilityValue(Text(badgeDescription(item.badge)))
        .accessibilityAddTraits(item.id == model.selected ? [.isButton, .isSelected] : [.isButton])
        .accessibilityAction { activate(item.id) }
      }
    }
  }

  private func badgeDescription(_ badge: Int?) -> String {
    guard let b = badge, b > 0 else { return "" }
    return "\(b)"
  }

  // MARK: Gesture

  /// One gesture for tap, hold and drag. The lens reacts on touch-down, follows the finger 1:1,
  /// and the tab under it is chosen on release (or while dragging, with `changePageWhileDragging`).
  private func touchGesture(tabWidth: CGFloat, count: Int) -> some Gesture {
    DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
      .updating($touching) { _, state, _ in state = true }
      .onChanged { touchMoved($0.location.x, tabWidth: tabWidth, count: count) }
      .onEnded { _ in touchEnded(tabWidth: tabWidth, count: count) }
  }

  private func touchMoved(_ rawX: CGFloat, tabWidth: CGFloat, count: Int) {
    let x = LensPhysics.clampLens(x: rawX, tabWidth: tabWidth, count: count)
    if !touchActive {
      touchActive = true
      landing?.cancel()
      let from = lensX ?? LensPhysics.center(of: model.selected, tabWidth: tabWidth)
      travelUntil =
        !reduceMotion && LensPhysics.isTravel(from: from, to: x, tabWidth: tabWidth)
        ? Date().addingTimeInterval(LensPhysics.travelDuration) : .distantPast
      sentDuringTouch = nil
      previewIndex = nil
      glideUntil = Date().addingTimeInterval(LensPhysics.glideDuration)
      if !rehearsing { Haptics.selection.prepare() }
      release?.cancel()
      pressedAt = Date()
      // Next run loop: in the same update the lens's own animation would replace this spring.
      DispatchQueue.main.async {
        guard touchActive else { return }
        withAnimation(bounceAnimation) { pressed = true }
      }
      withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.24, dampingFraction: 0.9)) {
        lifted = true
      }
      let tick = DispatchWorkItem { if touchActive && !rehearsing { Haptics.impact.impactOccurred() } }
      holdTick = tick
      DispatchQueue.main.asyncAfter(deadline: .now() + LensPhysics.longPressDuration, execute: tick)
    }

    // The first touch eases the lens over to the finger; after that it follows 1:1, no spring.
    if Date() < glideUntil {
      withAnimation(travelUntil > Date() ? settleAnimation : .easeOut(duration: 0.14)) { lensX = x }
    } else {
      var t = Transaction()
      t.disablesAnimations = true
      withTransaction(t) { lensX = x }
    }

    let idx = LensPhysics.index(at: x, tabWidth: tabWidth, count: count)
    if idx != (previewIndex ?? model.selected) {
      if !rehearsing { Haptics.selection.selectionChanged() }
      previewIndex = idx
      model.onPreview(idx)
      // The page follows the lens: it changes as soon as the lens is over another tab. Also on
      // the first visit to a tab: holding that back plays the whole effect over the old page.
      if model.changePageWhileDragging && idx != model.selected {
        model.selected = idx
        sentDuringTouch = idx
        model.onTap(idx)
      }
    }
  }

  private func touchEnded(tabWidth: CGFloat, count: Int) {
    guard touchActive else { return }
    let idx = LensPhysics.index(at: lensX ?? 0, tabWidth: tabWidth, count: count)
    finish { model.selected = idx }
    if sentDuringTouch != idx { model.onTap(idx) }
    sentDuringTouch = nil
  }

  /// The system took the touch away: the lens goes back to the selected tab. No callback, except
  /// that a page already switched while dragging stays switched.
  private func touchCancelled() {
    guard touchActive else { return }
    travelUntil = .distantPast
    finish {}
    sentDuringTouch = nil
  }

  private func finish(_ change: () -> Void) {
    holdTick?.cancel()
    touchActive = false
    let remaining = travelUntil.timeIntervalSinceNow
    let swell = max(remaining, pressedAt.addingTimeInterval(LensPhysics.barMinPressDuration).timeIntervalSinceNow)
    let letGo = DispatchWorkItem {
      guard !touchActive else { return }
      withAnimation(bounceAnimation) { pressed = false }
    }
    release = letGo
    // A very quick tap can end before the swell above has started.
    if !pressed { withAnimation(bounceAnimation) { pressed = true } }
    DispatchQueue.main.asyncAfter(deadline: .now() + max(swell, 0.02), execute: letGo)
    withAnimation(settleAnimation) {
      change()
      lensX = nil
      if remaining <= 0 { lifted = false }
      previewIndex = nil
    }
    guard remaining > 0 else { return }
    // Still on its way to the tapped tab: let it get there as glass, then land.
    let work = DispatchWorkItem {
      guard !touchActive else { return }
      withAnimation(settleAnimation) { lifted = false }
    }
    landing = work
    DispatchQueue.main.asyncAfter(deadline: .now() + remaining, execute: work)
  }

  /// VoiceOver activation.
  private func activate(_ index: Int) {
    guard model.items.indices.contains(index) else { return }
    withAnimation(settleAnimation) { model.selected = index }
    model.onTap(index)
  }
}

/// A `DragGesture` that is cancelled by the system never calls `onEnded`; the `@GestureState`
/// still resets, which is the only sign of it.
private struct CancelWatcher: ViewModifier {
  let touching: Bool
  let cancelled: () -> Void

  func body(content: Content) -> some View {
    if #available(iOS 17.0, *) {
      content.onChange(of: touching) { _, now in if !now { cancelled() } }
    } else {
      content.onChange(of: touching) { now in if !now { cancelled() } }
    }
  }
}

/// The bar's outline as the held lens shows it, bent inwards above and below.
private struct BentBarEdge: View {
  let layout: LensLayout
  let bar: CGRect

  var body: some View {
    let curve = BentOutline(centerX: layout.x, midY: layout.midY, width: layout.size.width, height: layout.size.height, bar: bar)
    ZStack {
      // The sliver the edge leaves behind reads as a soft shadow under the bright line.
      curve.stroke(Color.black.opacity(0.16), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        .blur(radius: 0.8)
      curve.stroke(
        LinearGradient(
          colors: [Color.white.opacity(0.42), Color.white.opacity(0.2), Color.white.opacity(0.34)],
          startPoint: .top, endPoint: .bottom),
        style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
      .blur(radius: 0.35)
      // Colour splits only where the edge meets the sides of the lens.
      ZStack {
        curve.stroke(Color(red: 0.3, green: 0.75, blue: 1.0).opacity(0.7), lineWidth: 0.9).offset(x: 0.6)
        curve.stroke(Color(red: 1.0, green: 0.55, blue: 0.2).opacity(0.7), lineWidth: 0.9).offset(x: -0.6)
      }
      .mask(
        ZStack {
          Rectangle().frame(width: layout.band + 6, height: layout.size.height * 2)
            .position(x: layout.x - layout.size.width / 2 + (layout.band + 6) / 2, y: layout.midY)
          Rectangle().frame(width: layout.band + 6, height: layout.size.height * 2)
            .position(x: layout.x + layout.size.width / 2 - (layout.band + 6) / 2, y: layout.midY)
        }
        .blur(radius: 3)
      )
    }
  }
}

/// Recomputed on every frame of the lens's animations, so the curve stays glued to the rim.
private struct BentOutline: Shape {
  var centerX: CGFloat
  var midY: CGFloat
  var width: CGFloat
  var height: CGFloat
  var bar: CGRect

  var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
    get { .init(.init(centerX, midY), .init(width, height)) }
    set {
      centerX = newValue.first.first
      midY = newValue.first.second
      width = newValue.second.first
      height = newValue.second.second
    }
  }

  func path(in rect: CGRect) -> Path {
    var path = Path()
    let lens = CGRect(x: centerX - width / 2, y: midY - height / 2, width: width, height: height)
    for piece in LensPhysics.bentOutline(lens: lens, bar: bar) {
      path.addLines(piece)
    }
    return path
  }
}

/// Rainbow streaks along the top and bottom of the held lens, where a thick glass edge would
/// split light. The streaks are fixed to the bar and the lens is a window onto them, so they
/// change as it moves. They are drawn: SwiftUI cannot sample the Flutter content behind the bar.
private struct LensPrism: View {
  let layout: LensLayout
  let bar: CGRect
  @Environment(\.colorScheme) private var colorScheme

  /// Irregular vertical streaks across the whole bar: hue and strength vary from one to the next.
  private static let streaks: Gradient = {
    let count = 120
    var seed: UInt64 = 0x9E3779B97F4A7C15
    func random() -> Double {
      seed ^= seed << 13
      seed ^= seed >> 7
      seed ^= seed << 17
      return Double(seed % 10_000) / 10_000
    }
    var stops: [Gradient.Stop] = []
    for i in 0..<count {
      let strength = random() < 0.28 ? random() * 0.25 : 0.55 + random() * 0.45
      let color = Color(hue: random(), saturation: 0.65 + random() * 0.35, brightness: 1)
      stops.append(.init(color: color.opacity(strength), location: (Double(i) + 0.5) / Double(count)))
    }
    return Gradient(stops: stops)
  }()

  var body: some View {
    let band = LensPhysics.prismBand
    let width = bar.width + 80
    LinearGradient(gradient: Self.streaks, startPoint: .leading, endPoint: .trailing)
      .frame(width: width, height: bar.height + 60)
      .position(x: bar.midX, y: bar.midY)
      // Only a band just inside the rim...
      .mask(
        Capsule()
          .strokeBorder(Color.black, lineWidth: band)
          .blur(radius: 1.6)
          .frame(width: layout.size.width, height: layout.size.height)
          .position(x: layout.x, y: layout.midY)
      )
      // ...strongest along the top and the bottom, gone at the sides...
      .mask(
        LinearGradient(
          stops: [
            .init(color: .black, location: 0), .init(color: .black.opacity(0.55), location: 0.12),
            .init(color: .clear, location: 0.27), .init(color: .clear, location: 0.73),
            .init(color: .black.opacity(0.55), location: 0.88), .init(color: .black, location: 1),
          ], startPoint: .top, endPoint: .bottom
        )
        .frame(width: layout.size.width, height: layout.size.height)
        .position(x: layout.x, y: layout.midY)
      )
      // ...and never outside the glass.
      .mask(layout.capsule)
      .opacity(colorScheme == .dark ? 0.85 : 0.6)
  }
}

/// Thin bright rim (top brighter) plus an orange / cyan prism glint on the sides.
private struct LensRim: View {
  let strength: CGFloat

  private static let prism = Gradient(stops: [
    .init(color: Color(red: 0.35, green: 0.85, blue: 1.0).opacity(0.9), location: 0.0),
    .init(color: .clear, location: 0.14),
    .init(color: .clear, location: 0.36),
    .init(color: Color(red: 1.0, green: 0.62, blue: 0.25).opacity(0.9), location: 0.5),
    .init(color: .clear, location: 0.64),
    .init(color: .clear, location: 0.86),
    .init(color: Color(red: 0.35, green: 0.85, blue: 1.0).opacity(0.9), location: 1.0),
  ])

  var body: some View {
    ZStack {
      Capsule()
        .strokeBorder(
          LinearGradient(
            colors: [Color.white.opacity(0.85), Color.white.opacity(0.12), Color.white.opacity(0.45)],
            startPoint: .top, endPoint: .bottom),
          lineWidth: 1)
      Capsule()
        .strokeBorder(AngularGradient(gradient: Self.prism, center: .center), lineWidth: 1.5)
        .blur(radius: 0.6)
    }
    .opacity(Double(strength))
  }
}

private struct TabCell: View {
  /// Label margin from each side of the tab cell; small so 5 tabs keep one font size.
  private static let labelInset: CGFloat = 2

  let item: TabItem
  let color: Color
  let showBadge: Bool
  /// Inside the lens: draws the item's active icon when it has one.
  var active: Bool = false
  let textStyle: TabTextStyle

  var body: some View {
    VStack(spacing: 2) {
      icon
        .frame(height: 26)
        .foregroundStyle(showBadge ? Color.clear : color)
        .overlay(alignment: .topTrailing) { if showBadge { badge } }
      Text(item.title)
        .font(textStyle.font)
        .tracking(textStyle.letterSpacing ?? 0)
        .lineLimit(1)
        .truncationMode(.tail)
        .minimumScaleFactor(0.8)
        .foregroundStyle(showBadge ? Color.clear : color)
        // Keep the label inside the resting lens: long titles shrink, then truncate.
        .padding(.horizontal, Self.labelInset)
    }
  }

  @ViewBuilder
  private var icon: some View {
    if let image = (active ? item.selectedIconImage : nil) ?? item.iconImage {
      Image(uiImage: image)
        .renderingMode(.template)
        .resizable()
        .scaledToFit()
        .frame(width: tabIconSize, height: tabIconSize)
    } else {
      Image(systemName: item.symbol)
        .font(.system(size: 20, weight: .semibold))
    }
  }

  @ViewBuilder
  private var badge: some View {
    if let b = item.badge, b > 0 {
      Text(b > 99 ? "99+" : "\(b)")
        .font(.system(size: 11, weight: .bold))
        .foregroundStyle(Color.white)
        .padding(.horizontal, 5)
        .frame(minWidth: 17, minHeight: 17)
        .background(Capsule().fill(Color.red))
        .offset(x: 12, y: -6)
        .fixedSize()
    }
  }
}
