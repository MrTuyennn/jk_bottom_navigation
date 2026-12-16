import IOSurface
import Metal
import QuartzCore
import SwiftUI
import UIKit

/// Refracts the real Flutter content behind the bar through the held lens.
///
/// Flutter renders into a `FlutterMetalLayer`, whose `contents` is the IOSurface of the last frame.
/// While the lens is up, that surface is bound as a Metal texture (no copy) and drawn back inside
/// the lens: bent and split into a spectrum near the rim, nearly straight and a little soft in the
/// middle. It is opaque, so the bar's own glass doesn't show through as a grey patch.
///
/// This relies on how the Flutter engine presents its frames, not on a Flutter API. If the surface
/// can't be found or read, `LensRefractionState.available` stays false and the bar draws
/// `LensPrism` instead.
@MainActor
final class LensRefractionState: ObservableObject {
  @Published var available = false
  /// Where the lens is, in the coordinates of the refraction view. Written on every animation frame.
  var lens = CGRect.zero
}

/// Hands the lens rect to the renderer. `Animatable`, so `body` runs with the interpolated rect on
/// every frame of a spring, not just with its end value.
struct LensRectReporter: View, Animatable {
  var x: CGFloat
  var size: CGSize
  let midY: CGFloat
  /// Origin of the refraction view in the coordinates of `x` and `midY`.
  let origin: CGPoint
  let state: LensRefractionState

  var animatableData: AnimatablePair<CGFloat, CGSize.AnimatableData> {
    get { AnimatablePair(x, size.animatableData) }
    set {
      x = newValue.first
      size.animatableData = newValue.second
    }
  }

  var body: some View {
    state.lens = CGRect(
      x: x - size.width / 2 - origin.x, y: midY - size.height / 2 - origin.y,
      width: size.width, height: size.height)
    return Color.clear.frame(width: 0, height: 0)
  }
}

struct LensRefractionView: UIViewRepresentable {
  let state: LensRefractionState
  let active: Bool

  func makeUIView(context: Context) -> LensRefractionUIView { LensRefractionUIView(state: state) }

  func updateUIView(_ view: LensRefractionUIView, context: Context) { view.setActive(active) }

  static func dismantleUIView(_ view: LensRefractionUIView, coordinator: ()) { view.stop() }
}

final class LensRefractionUIView: UIView {
  override class var layerClass: AnyClass { CAMetalLayer.self }
  private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

  private let state: LensRefractionState
  private var link: CADisplayLink?
  private var active = false
  /// Keep drawing until this moment, so the lens can fade out with live content.
  private var drawUntil: CFTimeInterval = 0
  private weak var flutterLayer: CALayer?
  private var textures: [IOSurfaceID: MTLTexture] = [:]

  init(state: LensRefractionState) {
    self.state = state
    super.init(frame: .zero)
    isUserInteractionEnabled = false
    backgroundColor = .clear
    metalLayer.isOpaque = false
    metalLayer.pixelFormat = .bgra8Unorm
    metalLayer.framebufferOnly = true
    metalLayer.device = LensRefractionRenderer.shared?.device
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  func setActive(_ value: Bool) {
    guard value != active else { return }
    active = value
    if value {
      start()
    } else {
      drawUntil = CACurrentMediaTime() + 0.6
    }
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    guard window != nil else { return stop() }
    LensRefractionRenderer.shared?.prepare()
    probe()
  }

  /// Finds out once whether there is a readable Flutter frame, so the fallback isn't drawn for nothing.
  private func probe(attempt: Int = 0) {
    guard window != nil, !state.available else { return }
    if let renderer = LensRefractionRenderer.shared, renderer.ready,
      let surface = flutterSurface(), texture(for: surface) != nil
    {
      state.available = true
    } else if attempt < 20 {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
        self?.probe(attempt: attempt + 1)
      }
    }
  }

  private func start() {
    guard link == nil, window != nil else { return }
    let link = CADisplayLink(target: DisplayLinkTarget(self), selector: #selector(DisplayLinkTarget.tick))
    link.add(to: .main, forMode: .common)
    self.link = link
  }

  func stop() {
    link?.invalidate()
    link = nil
    textures.removeAll()
  }

  fileprivate func tick() {
    if !active && CACurrentMediaTime() > drawUntil { return stop() }
    guard let renderer = LensRefractionRenderer.shared, renderer.ready,
      let surface = flutterSurface(), let texture = texture(for: surface),
      let flutter = flutterLayer,
      bounds.width > 0, bounds.height > 0, state.lens.width > 0, state.lens.height > 0
    else { return }

    let scale = window?.screen.scale ?? 3
    let drawableSize = CGSize(width: bounds.width * scale, height: bounds.height * scale)
    if metalLayer.drawableSize != drawableSize {
      metalLayer.contentsScale = scale
      metalLayer.drawableSize = drawableSize
    }

    // Where this view is on the Flutter frame right now, including the bar's press animation.
    let me = layer.presentation() ?? layer
    let target = flutter.presentation() ?? flutter
    let onFrame = me.convert(me.bounds, to: target)
    guard onFrame.width > 0, onFrame.height > 0 else { return }

    var uniforms = LensRefractionRenderer.Uniforms(
      viewSize: SIMD2(Float(bounds.width), Float(bounds.height)),
      frameOrigin: SIMD2(Float(onFrame.minX), Float(onFrame.minY)),
      frameScale: SIMD2(Float(onFrame.width / bounds.width), Float(onFrame.height / bounds.height)),
      flutterSize: SIMD2(Float(flutter.bounds.width), Float(flutter.bounds.height)),
      lensOrigin: SIMD2(Float(state.lens.minX), Float(state.lens.minY)),
      lensSize: SIMD2(Float(state.lens.width), Float(state.lens.height)),
      band: Float(LensPhysics.refractionBand),
      spread: Float(LensPhysics.refractionSpread))
    renderer.draw(texture, into: metalLayer, uniforms: &uniforms)
  }

  private func flutterSurface() -> IOSurfaceRef? {
    if flutterLayer == nil {
      var view = superview
      while let v = view {
        if Self.surface(of: v.layer) != nil {
          flutterLayer = v.layer
          break
        }
        view = v.superview
      }
    }
    return flutterLayer.flatMap(Self.surface(of:))
  }

  private static func surface(of layer: CALayer) -> IOSurfaceRef? {
    guard let contents = layer.contents else { return nil }
    let object = contents as CFTypeRef
    guard CFGetTypeID(object) == IOSurfaceGetTypeID() else { return nil }
    return unsafeBitCast(object, to: IOSurfaceRef.self)
  }

  private func texture(for surface: IOSurfaceRef) -> MTLTexture? {
    let id = IOSurfaceGetID(surface)
    if let cached = textures[id], cached.width == IOSurfaceGetWidth(surface),
      cached.height == IOSurfaceGetHeight(surface)
    {
      return cached
    }
    guard let device = LensRefractionRenderer.shared?.device,
      let format = Self.pixelFormat(IOSurfaceGetPixelFormat(surface))
    else { return nil }
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: format, width: IOSurfaceGetWidth(surface), height: IOSurfaceGetHeight(surface),
      mipmapped: false)
    descriptor.usage = .shaderRead
    guard let texture = device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0) else {
      return nil
    }
    // Flutter cycles through a few surfaces; a resize or rotation replaces them all.
    if textures.count > 8 { textures.removeAll() }
    textures[id] = texture
    return texture
  }

  private static func pixelFormat(_ code: OSType) -> MTLPixelFormat? {
    func fourCC(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }
    switch code {
    case fourCC("BGRA"): return .bgra8Unorm
    case fourCC("RGBA"): return .rgba8Unorm
    case fourCC("RGhA"): return .rgba16Float
    #if !targetEnvironment(simulator)
      case fourCC("w40a"): return .bgra10_xr  // wide gamut, what Flutter uses on recent iPhones
      case fourCC("w30r"): return .bgr10_xr
    #endif
    default: return nil
    }
  }
}

/// `CADisplayLink` retains its target; this keeps it from retaining the view.
private final class DisplayLinkTarget: NSObject {
  weak var view: LensRefractionUIView?
  init(_ view: LensRefractionUIView) { self.view = view }
  @MainActor @objc func tick(_ link: CADisplayLink) {
    guard let view else { return link.invalidate() }
    view.tick()
  }
}

@MainActor
final class LensRefractionRenderer {
  static let shared = LensRefractionRenderer()

  /// Mirrors `Uniforms` in the shader source below. Points, unless noted.
  struct Uniforms {
    var viewSize: SIMD2<Float>
    var frameOrigin: SIMD2<Float>
    var frameScale: SIMD2<Float>
    var flutterSize: SIMD2<Float>
    var lensOrigin: SIMD2<Float>
    var lensSize: SIMD2<Float>
    var band: Float
    var spread: Float
  }

  let device: MTLDevice
  private let queue: MTLCommandQueue
  private var pipeline: MTLRenderPipelineState?
  private var preparing = false

  var ready: Bool { pipeline != nil }

  private init?() {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
      return nil
    }
    self.device = device
    self.queue = queue
  }

  /// Compiles the shader off the main thread. It is kept as source, so the plugin needs no
  /// `.metal` resource under either SwiftPM or CocoaPods.
  func prepare() {
    guard pipeline == nil, !preparing else { return }
    preparing = true
    let device = self.device
    device.makeLibrary(source: Self.source, options: nil) { library, _ in
      guard let library, let vertex = library.makeFunction(name: "lens_vertex"),
        let fragment = library.makeFunction(name: "lens_fragment")
      else { return }
      let descriptor = MTLRenderPipelineDescriptor()
      descriptor.vertexFunction = vertex
      descriptor.fragmentFunction = fragment
      descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
      let state = try? device.makeRenderPipelineState(descriptor: descriptor)
      DispatchQueue.main.async { [weak self] in self?.pipeline = state }
    }
  }

  func draw(_ texture: MTLTexture, into layer: CAMetalLayer, uniforms: inout Uniforms) {
    guard let pipeline, let drawable = layer.nextDrawable(),
      let commands = queue.makeCommandBuffer()
    else { return }
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = drawable.texture
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
    pass.colorAttachments[0].storeAction = .store
    guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
    encoder.setRenderPipelineState(pipeline)
    encoder.setFragmentTexture(texture, index: 0)
    encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.endEncoding()
    commands.present(drawable)
    commands.commit()
  }

  static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms {
      float2 viewSize, frameOrigin, frameScale, flutterSize, lensOrigin, lensSize;
      float band, spread;
    };

    struct VertexOut {
      float4 position [[position]];
      float2 uv;
    };

    vertex VertexOut lens_vertex(uint id [[vertex_id]]) {
      float2 uv = float2((id << 1) & 2, id & 2);
      VertexOut out;
      out.position = float4(uv * float2(2, -2) + float2(-1, 1), 0, 1);
      out.uv = uv;
      return out;
    }

    // Weight of each channel at position w of the spectrum (0 red ... 1 violet).
    static float3 spectrum(float w) {
      float3 c = saturate(1.0 - abs(float3(w) - float3(0.08, 0.5, 0.9)) * 2.4);
      c.r += 0.35 * saturate(1.0 - abs(w - 1.0) * 5.0);
      return c;
    }

    fragment float4 lens_fragment(VertexOut in [[stage_in]],
                                  texture2d<float> frame [[texture(0)]],
                                  constant Uniforms &u [[buffer(0)]]) {
      constexpr sampler s(address::clamp_to_edge, filter::linear);
      float2 p = in.uv * u.viewSize;
      float2 half_size = u.lensSize * 0.5;
      float2 centre = u.lensOrigin + half_size;
      float2 q = p - centre;
      float r = half_size.y;
      float2 v = float2(max(abs(q.x) - (half_size.x - r), 0.0), abs(q.y));
      float len = length(v);
      float depth = r - len;
      if (depth <= 0.0) return float4(0);

      float2 sgn = float2(q.x < 0 ? -1 : 1, q.y < 0 ? -1 : 1);
      float2 n = len > 1e-4 ? sgn * v / len : float2(0, sgn.y);
      float2 tangent = float2(-n.y, n.x);
      float2 to_uv = u.frameScale / u.flutterSize;
      float2 base = u.frameOrigin / u.flutterSize;

      // Middle of the lens: the page, very slightly magnified. Fully opaque, or the grey of the
      // bar's glass shows through; a little soft, so text on the page doesn't fight the tab label.
      float2 straight = centre + q / 1.06;
      float3 middle = 0;
      const int taps = 16;
      for (int i = 0; i < taps; i++) {
        float angle = float(i) * 2.39996;
        float2 offset = float2(cos(angle), sin(angle)) * 3.0 * sqrt((float(i) + 0.5) / float(taps));
        middle += frame.sample(s, base + (straight + offset) * to_uv).rgb;
      }
      middle /= float(taps);

      float t = saturate(depth / u.band);
      float3 colour = middle;
      if (t < 1.0) {
        // Near the rim a thin slice of the page is stretched over the whole band. Each
        // wavelength takes its slice from a little further out, which opens up the spectrum.
        float3 sum = 0, weight = 0;
        const int samples = 12;
        for (int i = 0; i < samples; i++) {
          float w = float(i) / float(samples - 1);
          float from = -u.spread * (0.3 + w);
          float t2 = t * t, t3 = t2 * t;
          float source_depth = (2*t3 - 3*t2 + 1) * from + (t3 - 2*t2 + t) * 0.12 * u.band
                             + (-2*t3 + 3*t2) * u.band + (t3 - t2) * u.band;
          float2 at = p + n * (depth - source_depth) + tangent * (w - 0.5) * 3.0 * (1.0 - t);
          float3 k = spectrum(w);
          sum += frame.sample(s, base + at * to_uv).rgb * k;
          weight += k;
        }
        // No saturation boost: a rim more vivid than the page makes the middle look grey.
        float3 split = sum / weight;
        colour = mix(split, middle, smoothstep(0.7, 1.0, t));
      }

      float alpha = smoothstep(0.0, 0.8, depth);
      return float4(colour * alpha, alpha);
    }
    """
}
