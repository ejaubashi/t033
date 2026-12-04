#if canImport(UIKit) && canImport(SwiftUI)
  import SwiftUI
  import UIKit

  public enum LayerTheme {
    public static let background = dynamic(light: 0xF5F5F7, dark: 0x101114)
    public static let surface = dynamic(light: 0xFFFFFF, dark: 0x1B1C21)
    public static let elevated = dynamic(light: 0xE9E9EF, dark: 0x25262B)
    public static let text = dynamic(light: 0x17181C, dark: 0xF5F5F7)
    public static let secondary = dynamic(light: 0x5C5D67, dark: 0xA1A1AA)
    public static let accent = dynamic(light: 0x5547A5, dark: 0xC9C4F1)
    public static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x161225)
    public static let divider = dynamic(light: 0xD6D6DF, dark: 0x3A3B44)

    public enum Space {
      public static let small: CGFloat = 8
      public static let medium: CGFloat = 16
      public static let large: CGFloat = 24
      public static let section: CGFloat = 32
    }

    public static let cornerRadius: CGFloat = 12

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
      Color(
        uiColor: UIColor { traits in
          let value = traits.userInterfaceStyle == .dark ? dark : light
          return UIColor(
            red: CGFloat((value >> 16) & 255) / 255,
            green: CGFloat((value >> 8) & 255) / 255,
            blue: CGFloat(value & 255) / 255, alpha: 1)
        })
    }
  }

  public struct LayerPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
      configuration.label
        .font(.headline)
        .frame(maxWidth: .infinity, minHeight: 48)
        .padding(.horizontal, LayerTheme.Space.medium)
        .foregroundStyle(LayerTheme.onAccent)
        .background(
          LayerTheme.accent.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45),
          in: RoundedRectangle(cornerRadius: LayerTheme.cornerRadius))
    }
  }

  public struct LayerSurface<Content: View>: View {
    private let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
      content
        .padding(LayerTheme.Space.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LayerTheme.surface, in: RoundedRectangle(cornerRadius: LayerTheme.cornerRadius))
    }
  }

  public struct LayerEmptyState: View {
    private let title: String
    private let symbol: String
    private let message: String

    public init(_ title: String, symbol: String, message: String) {
      self.title = title
      self.symbol = symbol
      self.message = message
    }

    public var body: some View {
      ContentUnavailableView {
        Label(title, systemImage: symbol)
      } description: {
        Text(message)
      }
      .foregroundStyle(LayerTheme.secondary)
      .padding(.vertical, LayerTheme.Space.section)
    }
  }

  public struct LayerNotice: View {
    private let message: String
    private let symbol: String
    public init(_ message: String, symbol: String = "info.circle") {
      self.message = message
      self.symbol = symbol
    }
    public var body: some View {
      Label(message, systemImage: symbol)
        .font(.subheadline)
        .foregroundStyle(LayerTheme.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
  }
#endif
