import 'package:flutter/material.dart';

/// Keeps the text field in use in sight when the keyboard takes most of a low
/// window, such as that of a phone held sideways.
///
/// There a keyboard leaves less than 100 of the 360 pixels of a small phone. A
/// page that shrinks to that shows its title and hides the field below it. So
/// in a low window everything keeps the size it has without the keyboard, and
/// moves up until the field stands at the top. In any other window the pages
/// make room for the keyboard themselves.
class KeyboardPan extends StatefulWidget {
  const KeyboardPan({super.key, required this.child});

  final Widget child;

  /// Windows lower than this are moved. Phones held sideways are 320 to 440
  /// high, small phones held upright more than 500.
  static const double lowWindow = 480;

  /// Between the field and the top of the window, or the status bar.
  static const double _gap = 8;

  @override
  State<KeyboardPan> createState() => _KeyboardPanState();
}

class _KeyboardPanState extends State<KeyboardPan> {
  final _childKey = GlobalKey();

  /// How far the field is from where it should stand while typing.
  double _distance = 0;
  double _top = 0;
  bool _typing = false;
  bool _measuring = false;
  bool _dragged = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_measureAfterLayout);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_measureAfterLayout);
    super.dispose();
  }

  void _measureAfterLayout() {
    if (!_typing || _measuring) return;
    _measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      if (mounted) _measure();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Follows a page that brings the next field into view, but not the finger:
  /// that would hold the page still while it is dragged.
  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification) {
      _dragged = notification.dragDetails != null;
    } else if (notification is ScrollEndNotification && !_dragged) {
      _measureAfterLayout();
    }
    return false;
  }

  void _measure() {
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<State<TextField>>()
        ?.context
        .findRenderObject();
    final child = _childKey.currentContext?.findRenderObject();
    // Without a field the keyboard is on its way out: stay until it is gone.
    if (field is! RenderBox || child is! RenderBox || !field.attached) return;

    final distance =
        field.localToGlobal(Offset.zero, ancestor: child).dy -
        _top -
        KeyboardPan._gap;
    if ((distance - _distance).abs() > 0.5) {
      setState(() => _distance = distance);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    _top = media.viewPadding.top;
    _typing = keyboard > 0 && media.size.height < KeyboardPan.lowWindow;
    if (_typing) {
      _measureAfterLayout();
    } else {
      _distance = 0;
    }

    return MediaQuery(
      data: _typing
          ? media.copyWith(
              viewInsets: media.viewInsets.copyWith(bottom: 0),
              padding: media.padding.copyWith(bottom: media.viewPadding.bottom),
            )
          : media,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: Transform.translate(
          // Never further than the keyboard is high, or a gap would open
          // between the two.
          offset: Offset(0, -_distance.clamp(0, keyboard).toDouble()),
          child: RepaintBoundary(key: _childKey, child: widget.child),
        ),
      ),
    );
  }
}
