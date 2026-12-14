/// Shared layout measurements used across MoveZo screens.
abstract final class MovezoLayout {
  /// Canonical left and right page gutter from the MoveZo Figma layouts.
  static const double pageHorizontalPadding = 25.0;

  /// Every action button, and the smaller one used inside cards. The driver
  /// app uses the same values (`DesignMetrics`).
  static const double buttonHeight = 45.0;
  static const double compactButtonHeight = 36.0;
  static const double buttonRadius = 10.0;
}
