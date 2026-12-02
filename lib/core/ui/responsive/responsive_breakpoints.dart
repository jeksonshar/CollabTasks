/// Shared presentation constraints for responsive UI decisions.
///
/// These values describe available window width, not device categories.
abstract final class ResponsiveBreakpoints {
  /// Toolbar actions collapse into an overflow menu below this width.
  static const double compactActions = 320;

  /// Primary navigation changes from a bottom bar to a rail at this width.
  static const double navigationRail = 480;

  /// Existing maximum width for form content.
  static const double formContentMaxWidth = 420;

  /// Existing maximum width for readable/editor content.
  static const double readableContentMaxWidth = 700;
}
