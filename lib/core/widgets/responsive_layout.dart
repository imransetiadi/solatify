import 'package:flutter/material.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

class AppBreakpoints {
  static const double compact = 600;
  static const double medium = 840;
  static const double maxContentWidth = 760;

  /// Below this height a page has no room for a part that stands still.
  static const double short = 480;
}

class ResponsiveLayout {
  static double itemGapFor(BuildContext context) =>
      isCompact(context) ? 10 : 12;
  static const double itemGap = 12;
  static const double sectionGap = 22;
  static const double pageTopGap = 12;
  static const double bottomSafeGap = SolatifySpacing.bottomNav;
  static const EdgeInsets cardPadding = SolatifySpacing.card;
  static const EdgeInsets listCardPadding = EdgeInsets.symmetric(
    horizontal: 15,
    vertical: 13,
  );

  static bool isCompact(BuildContext context) {
    return MediaQuery.sizeOf(context).width < AppBreakpoints.compact;
  }

  static bool isMediumOrLarger(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= AppBreakpoints.compact;
  }

  /// A phone on its side, or half of a split screen. The keyboard does not
  /// count: the size of the screen stays the same while it is open.
  static bool isShort(BuildContext context) {
    return MediaQuery.sizeOf(context).height < AppBreakpoints.short;
  }

  /// A third of a tablet or an unfolded phone, narrower than any phone.
  static bool isNarrow(BuildContext context) {
    return MediaQuery.sizeOf(context).width < 300;
  }

  /// Whether the menu stands at the side instead of at the bottom. On a small
  /// phone on its side the bar would take a third of the page.
  static bool usesNavigationRail(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return isMediumOrLarger(context) ||
        isShort(context) && size.width > size.height && size.width >= 480;
  }

  static EdgeInsets pagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width < 360
        ? 14.0
        : width < AppBreakpoints.compact
        ? 17.0
        : 26.0;
    return EdgeInsets.symmetric(
      horizontal: horizontal,
      vertical: itemGapFor(context),
    );
  }
}

class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = AppBreakpoints.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
