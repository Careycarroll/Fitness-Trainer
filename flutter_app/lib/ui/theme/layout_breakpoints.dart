import 'package:flutter/widgets.dart';

/// Material 3-inspired window size classes combining width, height, and aspect ratio.
enum AppLayoutClass {
  /// Standard phone portrait (or narrow tall window).
  portrait,

  /// Phone in landscape, horizontal split-screen, or short wide window.
  /// Plenty of horizontal width, constrained vertical height (< 500 dp).
  shortLandscape,

  /// Full tablet (portrait/landscape >= 840 wide) or macOS desktop (>= 500 tall).
  wideTabletOrDesktop,
}

abstract final class LayoutBreakpoints {
  static const double wideWidth = 840;
  static const double shortHeight = 500;
  static const double shortLandscapeMinWidth = 560;

  static AppLayoutClass of(BuildContext context) =>
      fromSize(MediaQuery.sizeOf(context));

  static AppLayoutClass fromSize(Size size) {
    final isLandscape = size.width > size.height;
    final ratio = size.height > 0 ? size.width / size.height : 1.0;

    if (isLandscape &&
        size.width >= shortLandscapeMinWidth &&
        (size.height < shortHeight || (ratio >= 1.8 && size.height < 540))) {
      return AppLayoutClass.shortLandscape;
    }
    if (size.width >= wideWidth && size.height >= shortHeight) {
      return AppLayoutClass.wideTabletOrDesktop;
    }
    return AppLayoutClass.portrait;
  }

  static bool isShortLandscape(BuildContext context) =>
      of(context) == AppLayoutClass.shortLandscape;

  static bool isWide(BuildContext context) =>
      of(context) == AppLayoutClass.wideTabletOrDesktop;

  /// Compact AppBar height in short landscape (reclaims ~12 dp).
  static double? appBarHeight(BuildContext context) =>
      isShortLandscape(context) ? 44.0 : null;
}
