import CoreText
import Flutter
import SwiftUI
import UIKit

/// The surface Dart calls over FFI to change a numeric text. Flutter runs Dart
/// on the main thread, so the calls touch SwiftUI state directly.
@objc(RoadwayNumericTextBridge)
public final class RoadwayNumericTextBridge: NSObject {
  private struct WeakView {
    weak var view: NativeNumericTextPlatformView?
  }

  private static var views: [Int64: WeakView] = [:]

  static func register(_ view: NativeNumericTextPlatformView, id: Int64) {
    views = views.filter { $0.value.view != nil }
    views[id] = WeakView(view: view)
  }

  /// `contentTransition(.numericText)` exists since iOS 16.
  @objc public static func isSupported() -> Bool {
    if #available(iOS 16.0, *) { return true }
    return false
  }

  /// Shows a new config, rolling the digits when the text changed. Returns nil
  /// on success, or the reason the config was rejected.
  @objc(updateView:json:)
  public static func update(view id: Int64, json: NSString) -> NSString? {
    guard let view = views[id]?.view else {
      return "Unknown numeric text view \(id)" as NSString
    }
    do {
      view.apply(try NumericTextConfig.decode(json as String))
      return nil
    } catch {
      return "\(error)" as NSString
    }
  }
}

/// The text and its resolved style, as Dart encodes them.
struct NumericTextConfig: Decodable, Equatable {
  let text: String
  /// Decides the direction: digits roll up when it grows.
  let value: Double
  /// Flutter asset key of the font; nil uses the system font.
  let fontAsset: String?
  let fontSize: Double
  let fontWeight: Double
  let letterSpacing: Double
  /// Distance from the top of the view to the text's baseline.
  let baseline: Double
  /// ARGB.
  let color: Int64

  static func decode(_ json: String) throws -> NumericTextConfig {
    try JSONDecoder().decode(NumericTextConfig.self, from: Data(json.utf8))
  }
}

final class NativeNumericTextFactory: NSObject, FlutterPlatformViewFactory {
  private let fonts: NumericTextFonts

  init(registrar: FlutterPluginRegistrar) {
    fonts = NumericTextFonts { registrar.lookupKey(forAsset: $0) }
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let view = NativeNumericTextPlatformView(frame: frame, fonts: fonts)
    RoadwayNumericTextBridge.register(view, id: viewId)
    // The first config arrives with the view so it never shows empty.
    if let json = args as? String, let config = try? NumericTextConfig.decode(json) {
      view.apply(config)
    }
    return view
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStringCodec.sharedInstance()
  }
}

final class NativeNumericTextPlatformView: NSObject, FlutterPlatformView {
  private let container: UIView
  private let fonts: NumericTextFonts
  /// `NumericTextHost`, erased because it needs iOS 16.
  private var host: AnyObject?

  init(frame: CGRect, fonts: NumericTextFonts) {
    container = UIView(frame: frame)
    self.fonts = fonts
    super.init()
    container.backgroundColor = .clear
    // Flutter's own text handles touches and accessibility.
    container.isUserInteractionEnabled = false
    container.accessibilityElementsHidden = true
  }

  func view() -> UIView {
    container
  }

  func apply(_ config: NumericTextConfig) {
    guard #available(iOS 16.0, *) else { return }
    let font = fonts.font(for: config)
    if let host = host as? NumericTextHost {
      host.model.show(config, font: font)
    } else {
      host = NumericTextHost(
        model: NumericTextModel(config: config, font: font),
        in: container
      )
    }
  }
}

/// Loads the fonts bundled with Flutter, at the weight Flutter draws them.
final class NumericTextFonts {
  private let lookupKey: (String) -> String
  private var descriptors: [String: CTFontDescriptor] = [:]

  init(lookupKey: @escaping (String) -> String) {
    self.lookupKey = lookupKey
  }

  func font(for config: NumericTextConfig) -> CTFont {
    let size = CGFloat(config.fontSize)
    guard let asset = config.fontAsset, let base = descriptor(for: asset) else {
      return UIFont.systemFont(
        ofSize: size,
        weight: Self.systemWeight(config.fontWeight)
      ) as CTFont
    }
    let weightAxis = 0x7767_6874  // 'wght'
    let attributes = [
      kCTFontVariationAttribute: [weightAxis: config.fontWeight]
    ] as CFDictionary
    return CTFontCreateWithFontDescriptor(
      CTFontDescriptorCreateCopyWithAttributes(base, attributes),
      size,
      nil
    )
  }

  private func descriptor(for asset: String) -> CTFontDescriptor? {
    if let cached = descriptors[asset] { return cached }
    guard
      let path = Bundle.main.path(forResource: lookupKey(asset), ofType: nil),
      let loaded = CTFontManagerCreateFontDescriptorsFromURL(
        URL(fileURLWithPath: path) as CFURL
      ) as? [CTFontDescriptor],
      let descriptor = loaded.first
    else { return nil }
    descriptors[asset] = descriptor
    return descriptor
  }

  private static func systemWeight(_ weight: Double) -> UIFont.Weight {
    switch weight {
    case ..<450: .regular
    case ..<550: .medium
    case ..<650: .semibold
    default: .bold
    }
  }
}

@available(iOS 16.0, *)
final class NumericTextModel: ObservableObject {
  struct Content {
    var config: NumericTextConfig
    var font: CTFont
    var countsDown = false
  }

  @Published private(set) var content: Content

  init(config: NumericTextConfig, font: CTFont) {
    content = Content(config: config, font: font)
  }

  func show(_ config: NumericTextConfig, font: CTFont) {
    guard config != content.config else { return }
    content = Content(
      config: config,
      font: font,
      countsDown: config.value < content.config.value
    )
  }
}

@available(iOS 16.0, *)
private struct NumericTextView: View {
  @ObservedObject var model: NumericTextModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let config = model.content.config
    Text(verbatim: config.text)
      .font(Font(model.content.font))
      .tracking(CGFloat(config.letterSpacing))
      .foregroundColor(Color(argb: config.color))
      .lineLimit(1)
      // Flutter resizes the view a frame later than the text changes.
      .fixedSize()
      .contentTransition(transition)
      .animation(animation, value: config.text)
      .alignmentGuide(.top) { $0[.firstTextBaseline] - CGFloat(config.baseline) }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .ignoresSafeArea()
  }

  private var transition: ContentTransition {
    if #available(iOS 17.0, *) {
      return .numericText(value: model.content.config.value)
    }
    return .numericText(countsDown: model.content.countsDown)
  }

  private var animation: Animation? {
    if reduceMotion { return nil }
    if #available(iOS 17.0, *) { return .snappy }
    return .spring(response: 0.4, dampingFraction: 0.85)
  }
}

@available(iOS 16.0, *)
private final class NumericTextHost {
  let model: NumericTextModel
  private let controller: UIHostingController<NumericTextView>

  init(model: NumericTextModel, in container: UIView) {
    self.model = model
    controller = UIHostingController(rootView: NumericTextView(model: model))
    if #available(iOS 16.4, *) { controller.safeAreaRegions = [] }
    let view: UIView = controller.view
    view.backgroundColor = .clear
    view.frame = container.bounds
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    container.addSubview(view)
  }
}

private extension Color {
  init(argb: Int64) {
    self.init(
      .sRGB,
      red: Double((argb >> 16) & 0xFF) / 255,
      green: Double((argb >> 8) & 0xFF) / 255,
      blue: Double(argb & 0xFF) / 255,
      opacity: Double((argb >> 24) & 0xFF) / 255
    )
  }
}
