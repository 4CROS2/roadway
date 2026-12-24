import Flutter
import UIKit

/// Registers the platform view. Everything else goes through
/// `RoadwayNavigationBridge`, which Dart calls directly over FFI
/// (`package:objective_c`): no method channels and no generated messages.
public class RoadwayNativeNavigationPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    registrar.register(
      NativeNavigationBarFactory(),
      withId: "roadway_native_navigation/navigation_bar"
    )
    registrar.register(
      NativeNumericTextFactory(registrar: registrar),
      withId: "roadway_native_navigation/numeric_text"
    )
    // Dart looks the bridges up by name at runtime; referencing them here keeps
    // the linker from stripping them.
    _ = RoadwayNavigationBridge.self
    _ = RoadwayNumericTextBridge.self
  }

  /// UIKit applies Liquid Glass on iOS 26+ when the app is built with the iOS 26
  /// SDK and has not opted out through `UIDesignRequiresCompatibility`.
  static var supportsLiquidGlass: Bool {
    #if compiler(>=6.2)
    if #available(iOS 26.0, *) {
      let optedOut = Bundle.main.object(
        forInfoDictionaryKey: "UIDesignRequiresCompatibility"
      ) as? Bool ?? false
      return !optedOut
    }
    #endif
    return false
  }
}

/// The surface Dart calls over FFI. Flutter runs Dart on the platform's main
/// thread, so these calls touch UIKit directly and return synchronously.
@objc(RoadwayNavigationBridge)
public final class RoadwayNavigationBridge: NSObject {
  /// Events sent to Dart through the registered callback.
  enum Event: Int64 {
    case itemSelected = 0
    case actionPressed = 1
  }

  /// Signature of the Dart `NativeCallable.listener` each bar reports to.
  typealias Callback = @convention(c) (Int64, Int64) -> Void

  private static var views: [Int64: WeakView] = [:]

  static func register(_ view: NativeNavigationBarPlatformView, id: Int64) {
    views = views.filter { $0.value.view != nil }
    views[id] = WeakView(view: view)
  }

  private static func view(_ id: Int64) -> NativeNavigationBarPlatformView? {
    views[id]?.view
  }

  @objc public static func supportsLiquidGlass() -> Bool {
    RoadwayNativeNavigationPlugin.supportsLiquidGlass
  }

  /// Replaces items, selection and action from a JSON config. Returns nil on
  /// success, or the reason the config was rejected.
  @objc(configureView:json:)
  public static func configure(view id: Int64, json: NSString) -> NSString? {
    guard let view = view(id) else { return "Unknown navigation view \(id)" as NSString }
    do {
      try view.apply(NavigationConfig.decode(json as String))
      return nil
    } catch {
      return "\(error)" as NSString
    }
  }

  @objc(selectInView:index:)
  public static func select(view id: Int64, index: Int64) {
    view(id)?.select(Int(index))
  }

  /// Height the bar needs: 49 points for the classic bar, more for the
  /// floating Liquid Glass bar of iOS 26 or larger Dynamic Type sizes.
  @objc(preferredHeightOfView:)
  public static func preferredHeight(view id: Int64) -> Double {
    view(id)?.preferredHeight() ?? 0
  }

  /// Registers the C function pointer of a Dart `NativeCallable.listener`
  /// that receives `(event, index)`. Zero unregisters it.
  @objc(listenToView:callback:)
  public static func listen(view id: Int64, callback address: Int64) {
    guard let pointer = UnsafeRawPointer(bitPattern: Int(address)) else {
      view(id)?.callback = nil
      return
    }
    view(id)?.callback = unsafeBitCast(pointer, to: Callback.self)
  }
}

private struct WeakView {
  weak var view: NativeNavigationBarPlatformView?
}

/// The bar's configuration, as Dart encodes it.
struct NavigationConfig: Decodable {
  struct Item: Decodable {
    let label: String
    let icon: String?
    /// Base64 PNG, already resized to the bar icon size.
    let image: String?
  }

  struct Action: Decodable {
    let label: String
    let icon: String?
    let image: String?
    /// ARGB; nil uses the accent color.
    let color: Int64?
  }

  let items: [Item]
  let selected: Int
  let action: Action?
  /// "dark" or "light": the app's theme. Absent follows the system.
  let style: String?

  static func decode(_ json: String) throws -> NavigationConfig {
    try JSONDecoder().decode(NavigationConfig.self, from: Data(json.utf8))
  }
}

struct NavigationError: Error, CustomStringConvertible {
  let description: String
}

private final class NativeNavigationBarFactory: NSObject, FlutterPlatformViewFactory {
  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let view = NativeNavigationBarPlatformView(frame: frame)
    RoadwayNavigationBridge.register(view, id: viewId)
    // The first config arrives with the view so it never shows empty.
    if let json = args as? String, let config = try? NavigationConfig.decode(json) {
      try? view.apply(config)
    }
    return view
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStringCodec.sharedInstance()
  }
}

/// Lays out the tab bar and, when present, the circular action button on its
/// trailing side.
private final class NativeNavigationContainerView: UIView {
  static let actionSpacing: CGFloat = 12

  let tabBar: UITabBar

  var actionButton: UIButton? {
    didSet {
      guard oldValue !== actionButton else { return }
      oldValue?.removeFromSuperview()
      if let actionButton { addSubview(actionButton) }
      setNeedsLayout()
    }
  }

  init(frame: CGRect, tabBar: UITabBar) {
    self.tabBar = tabBar
    super.init(frame: frame)
    backgroundColor = .clear
    addSubview(tabBar)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let actionButton else {
      tabBar.frame = bounds
      return
    }

    let size = bounds.height
    let barWidth = max(0, bounds.width - size - Self.actionSpacing)
    let isRightToLeft = effectiveUserInterfaceLayoutDirection == .rightToLeft
    tabBar.frame = CGRect(
      x: isRightToLeft ? bounds.width - barWidth : 0,
      y: 0,
      width: barWidth,
      height: size
    )
    actionButton.frame = CGRect(
      x: isRightToLeft ? 0 : bounds.width - size,
      y: 0,
      width: size,
      height: size
    )
  }
}

final class NativeNavigationBarPlatformView: NSObject, FlutterPlatformView, UITabBarDelegate {
  private static let maxItems = 5

  private let tabBar: UITabBar
  private let containerView: NativeNavigationContainerView
  private var itemCount = 0
  var callback: RoadwayNavigationBridge.Callback?

  init(frame: CGRect) {
    tabBar = UITabBar(frame: frame)
    containerView = NativeNavigationContainerView(frame: frame, tabBar: tabBar)
    super.init()
    containerView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    tabBar.delegate = self
  }

  func view() -> UIView {
    containerView
  }

  func apply(_ config: NavigationConfig) throws {
    let items = config.items
    guard !items.isEmpty, items.count <= Self.maxItems else {
      throw NavigationError(
        description: "Native navigation requires between one and \(Self.maxItems) items."
      )
    }
    guard items.indices.contains(config.selected) else {
      throw NavigationError(description: "The selected navigation item index is invalid.")
    }

    let tabBarItems = try items.enumerated().map { index, item in
      UITabBarItem(
        title: item.label,
        image: try iconImage(symbol: item.icon, base64: item.image),
        tag: index
      )
    }
    let actionButton = try config.action.map(makeActionButton)

    containerView.overrideUserInterfaceStyle = switch config.style {
    case "dark": .dark
    case "light": .light
    default: .unspecified
    }

    tabBar.setItems(tabBarItems, animated: false)
    tabBar.selectedItem = tabBarItems[config.selected]
    itemCount = items.count
    containerView.actionButton = actionButton
  }

  func select(_ index: Int) {
    guard (0..<itemCount).contains(index), tabBar.selectedItem?.tag != index else { return }
    tabBar.selectedItem = tabBar.items?[index]
  }

  func preferredHeight() -> Double {
    let width = containerView.bounds.width > 0
      ? containerView.bounds.width
      : containerView.window?.bounds.width ?? UIScreen.main.bounds.width
    let fitting = tabBar.sizeThatFits(
      CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
    )
    return Double(ceil(fitting.height))
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    callback?(RoadwayNavigationBridge.Event.itemSelected.rawValue, Int64(item.tag))
  }

  private func makeActionButton(_ action: NavigationConfig.Action) throws -> UIButton {
    var configuration = UIButton.Configuration.filled()
    #if compiler(>=6.2)
    if #available(iOS 26.0, *), RoadwayNativeNavigationPlugin.supportsLiquidGlass {
      configuration = .prominentGlass()
    }
    #endif
    configuration.cornerStyle = .capsule
    configuration.image = try iconImage(symbol: action.icon, base64: action.image)
    configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(
      pointSize: 20,
      weight: .semibold
    )
    configuration.baseForegroundColor = .white

    let button = UIButton(
      configuration: configuration,
      primaryAction: UIAction { [weak self] _ in
        self?.callback?(RoadwayNavigationBridge.Event.actionPressed.rawValue, -1)
      }
    )
    if let argb = action.color {
      let color = UIColor(argb: argb)
      button.tintColor = color
      button.configuration?.baseBackgroundColor = color
    }
    button.accessibilityLabel = action.label
    return button
  }
}

private func iconImage(symbol: String?, base64: String?) throws -> UIImage {
  if let base64 {
    guard let data = Data(base64Encoded: base64), let image = UIImage(data: data) else {
      throw NavigationError(description: "The navigation icon image is invalid.")
    }
    return image
      .scaledToFit(size: CGSize(width: 25, height: 25))
      .withRenderingMode(.alwaysTemplate)
  }
  guard let symbol, let image = UIImage(systemName: symbol) else {
    throw NavigationError(description: "A navigation icon is required.")
  }
  return image
}

private extension UIColor {
  convenience init(argb: Int64) {
    self.init(
      red: CGFloat((argb >> 16) & 0xFF) / 255,
      green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255
    )
  }
}

private extension UIImage {
  func scaledToFit(size: CGSize) -> UIImage {
    let scale = min(size.width / self.size.width, size.height / self.size.height)
    let scaledSize = CGSize(
      width: self.size.width * scale,
      height: self.size.height * scale
    )
    let origin = CGPoint(
      x: (size.width - scaledSize.width) / 2,
      y: (size.height - scaledSize.height) / 2
    )
    let renderer = UIGraphicsImageRenderer(size: size)

    return renderer.image { _ in
      self.draw(in: CGRect(origin: origin, size: scaledSize))
    }
  }
}
