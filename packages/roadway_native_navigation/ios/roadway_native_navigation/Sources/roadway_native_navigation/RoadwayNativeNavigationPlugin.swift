import Flutter
import UIKit

public class RoadwayNativeNavigationPlugin: NSObject, FlutterPlugin, NavigationCapabilitiesHostApi {
  public static func register(with registrar: FlutterPluginRegistrar) {
    registrar.register(
      NativeNavigationBarFactory(messenger: registrar.messenger()),
      withId: "roadway_native_navigation/navigation_bar"
    )
    NavigationCapabilitiesHostApiSetup.setUp(
      binaryMessenger: registrar.messenger(),
      api: RoadwayNativeNavigationPlugin()
    )
  }

  func getCapabilities() throws -> NavigationCapabilities {
    NavigationCapabilities(liquidGlass: Self.supportsLiquidGlass, material3Expressive: false)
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

/// Decodes the creation params with the Pigeon codec, as a `NavigationBarConfig`.
private final class NativeNavigationBarFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    guard let config = args as? NavigationBarConfig else {
      preconditionFailure("Native navigation received invalid creation parameters.")
    }
    return NativeNavigationBarPlatformView(
      frame: frame,
      viewId: viewId,
      config: config,
      messenger: messenger
    )
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    NavigationBarHostApiSetup.codec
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

/// Forwards host API calls without retaining the view, so the engine can release
/// it; the view then unregisters the handlers in `deinit`.
private final class WeakNavigationBarHostApi: NavigationBarHostApi {
  weak var target: NativeNavigationBarPlatformView?

  init(_ target: NativeNavigationBarPlatformView) {
    self.target = target
  }

  func setConfig(config: NavigationBarConfig) throws {
    try target?.setConfig(config: config)
  }

  func setSelectedIndex(index: Int64) throws {
    try target?.setSelectedIndex(index: index)
  }

  func getPreferredHeight() throws -> Double {
    try target?.getPreferredHeight() ?? 0
  }
}

private final class NativeNavigationBarPlatformView: NSObject, FlutterPlatformView, UITabBarDelegate,
  NavigationBarHostApi
{
  private static let maxItems = 5

  private let tabBar: UITabBar
  private let containerView: NativeNavigationContainerView
  private let messenger: FlutterBinaryMessenger
  private let channelSuffix: String
  private let flutterApi: NavigationBarFlutterApi
  private var itemCount = 0

  init(
    frame: CGRect,
    viewId: Int64,
    config: NavigationBarConfig,
    messenger: FlutterBinaryMessenger
  ) {
    tabBar = UITabBar(frame: frame)
    containerView = NativeNavigationContainerView(frame: frame, tabBar: tabBar)
    self.messenger = messenger
    channelSuffix = String(viewId)
    flutterApi = NavigationBarFlutterApi(binaryMessenger: messenger, messageChannelSuffix: channelSuffix)
    super.init()

    containerView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    tabBar.delegate = self
    do {
      try setConfig(config: config)
    } catch {
      preconditionFailure("Native navigation received invalid creation parameters: \(error)")
    }
    NavigationBarHostApiSetup.setUp(
      binaryMessenger: messenger,
      api: WeakNavigationBarHostApi(self),
      messageChannelSuffix: channelSuffix
    )
  }

  deinit {
    NavigationBarHostApiSetup.setUp(
      binaryMessenger: messenger,
      api: nil,
      messageChannelSuffix: channelSuffix
    )
  }

  func view() -> UIView {
    containerView
  }

  /// Replaces the tab bar items, selection and action.
  func setConfig(config: NavigationBarConfig) throws {
    let items = config.items
    guard !items.isEmpty, items.count <= Self.maxItems else {
      throw NativeNavigationError(
        code: "invalid-items",
        message: "Native navigation requires between one and \(Self.maxItems) items.",
        details: nil
      )
    }
    guard items.indices.contains(Int(config.selectedIndex)) else {
      throw NativeNavigationError(
        code: "invalid-items",
        message: "The selected native navigation item index is invalid.",
        details: nil
      )
    }

    let tabBarItems = try items.enumerated().map { index, item in
      UITabBarItem(
        title: item.label,
        image: try iconImage(icon: item.icon, bytes: item.iconBytes),
        tag: index
      )
    }
    let actionButton = try config.action.map(makeActionButton)

    tabBar.setItems(tabBarItems, animated: false)
    tabBar.selectedItem = tabBarItems[Int(config.selectedIndex)]
    itemCount = items.count
    containerView.actionButton = actionButton
  }

  func setSelectedIndex(index: Int64) throws {
    guard (0..<Int64(itemCount)).contains(index) else {
      throw NativeNavigationError(
        code: "invalid-selection",
        message: "The native navigation item index is invalid.",
        details: nil
      )
    }
    if tabBar.selectedItem?.tag != Int(index) {
      tabBar.selectedItem = tabBar.items?[Int(index)]
    }
  }

  /// Height the tab bar needs: 49 points for the classic bar, more for the
  /// floating Liquid Glass bar of iOS 26 or larger Dynamic Type sizes.
  func getPreferredHeight() throws -> Double {
    let width = containerView.bounds.width > 0
      ? containerView.bounds.width
      : containerView.window?.bounds.width ?? UIScreen.main.bounds.width
    let fitting = tabBar.sizeThatFits(
      CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
    )
    return Double(ceil(fitting.height))
  }

  private func makeActionButton(_ action: NavigationActionData) throws -> UIButton {
    var configuration = UIButton.Configuration.filled()
    #if compiler(>=6.2)
    if #available(iOS 26.0, *), RoadwayNativeNavigationPlugin.supportsLiquidGlass {
      configuration = .prominentGlass()
    }
    #endif
    configuration.cornerStyle = .capsule
    configuration.image = try iconImage(icon: action.icon, bytes: action.iconBytes)
    configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(
      pointSize: 20,
      weight: .semibold
    )
    configuration.baseForegroundColor = .white

    let button = UIButton(
      configuration: configuration,
      primaryAction: UIAction { [weak self] _ in
        self?.notifyFlutter { try await $0.onActionPressed() }
      }
    )
    if let argb = action.backgroundColor {
      let color = UIColor(argb: argb)
      button.tintColor = color
      button.configuration?.baseBackgroundColor = color
    }
    button.accessibilityLabel = action.label
    return button
  }

  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    let index = Int64(item.tag)
    notifyFlutter { try await $0.onItemSelected(index: index) }
  }

  private func notifyFlutter(
    _ call: @escaping @MainActor (NavigationBarFlutterApi) async throws -> Void
  ) {
    let flutterApi = flutterApi
    Task { @MainActor in
      do {
        try await call(flutterApi)
      } catch {
        NSLog("Flutter rejected a native navigation event: %@", String(describing: error))
      }
    }
  }
}

private func iconImage(icon: NavigationIconData?, bytes: FlutterStandardTypedData?) throws -> UIImage {
  if let bytes {
    guard let image = UIImage(data: bytes.data) else {
      throw NativeNavigationError(
        code: "invalid-items",
        message: "The native navigation image bytes are invalid.",
        details: nil
      )
    }
    return image
      .scaledToFit(size: CGSize(width: 25, height: 25))
      .withRenderingMode(.alwaysTemplate)
  }

  guard let icon, let image = UIImage(systemName: icon.systemName) else {
    throw NativeNavigationError(
      code: "invalid-items",
      message: "A native navigation icon is required.",
      details: nil
    )
  }
  return image
}

private extension NavigationIconData {
  var systemName: String {
    switch self {
    case .home: "house"
    case .search: "magnifyingglass"
    case .favorites: "star"
    case .profile: "person"
    case .add: "plus"
    case .chart: "chart.bar"
    case .group: "person.2"
    }
  }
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
