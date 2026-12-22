import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// Opens the share sheet of the phone, where the text can be sent or copied.
/// Where there is none, such as most desktop browsers, the text is copied.
class ShareTextButton extends StatefulWidget {
  const ShareTextButton({
    super.key,
    required this.text,
    required this.tooltip,
    this.label,
    this.color,
  });

  /// Each a paragraph of its own; empty ones are left out.
  final List<String> text;
  final String tooltip;

  /// Next to the icon, or null for only the icon.
  final String? label;
  final Color? color;

  static String join(List<String> paragraphs) => paragraphs
      .map((paragraph) => paragraph.trim())
      .where((paragraph) => paragraph.isNotEmpty)
      .join('\n\n');

  @override
  State<ShareTextButton> createState() => _ShareTextButtonState();
}

class _ShareTextButtonState extends State<ShareTextButton> {
  /// Also shown on the button, because a bottom sheet covers the snack bar.
  bool _copied = false;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      _copied ? Icons.check_rounded : Icons.adaptive.share,
      size: widget.label == null ? 22 : SolatifyIconSize.inline,
      color: widget.color,
    );
    final tooltip = _copied
        ? AppLocalizations.of(context).textCopied
        : widget.tooltip;
    if (widget.label case final label?) {
      return Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: TextButton.icon(
          onPressed: _share,
          icon: icon,
          label: Text(label, semanticsLabel: tooltip),
        ),
      );
    }
    return IconButton(onPressed: _share, tooltip: tooltip, icon: icon);
  }

  Future<void> _share() async {
    SolatifyHaptics.selection();
    final messenger = ScaffoldMessenger.of(context);
    final copiedText = AppLocalizations.of(context).textCopied;
    final text = ShareTextButton.join(widget.text);
    // On an iPad the sheet points at the button.
    final box = context.findRenderObject()! as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
          mailToFallbackEnabled: false,
        ),
      );
    } catch (error) {
      debugPrint('No share sheet: $error');
      await Clipboard.setData(ClipboardData(text: text));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(copiedText)));
      if (!mounted) return;
      setState(() => _copied = true);
      _copiedTimer?.cancel();
      _copiedTimer = Timer(
        const Duration(seconds: 3),
        () => setState(() => _copied = false),
      );
    }
  }
}
