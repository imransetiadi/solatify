import 'dart:async';

import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';

/// Lets the suhoor reminder ring like an alarm clock. Ramadan can be months
/// away, so the user can hear it here first.
class SuhoorRinging extends StatefulWidget {
  const SuhoorRinging({
    super.key,
    required this.rings,
    required this.onChanged,
  });

  final bool rings;
  final Future<void> Function(bool rings) onChanged;

  @override
  State<SuhoorRinging> createState() => _SuhoorRingingState();
}

class _SuhoorRingingState extends State<SuhoorRinging> {
  bool _trying = false;

  @override
  void dispose() {
    if (_trying) unawaited(NotificationService().stopRinging());
    super.dispose();
  }

  Future<void> _try() async {
    SolatifyHaptics.selection();
    if (_trying) return NotificationService().stopRinging();

    final l = AppLocalizations.of(context);
    setState(() => _trying = true);
    await NotificationService().tryRinging(
      title: l.ringTrialTitle,
      body: l.ringTrialBody,
      isEnglish: l.isEnglish,
    );
    if (mounted) setState(() => _trying = false);
  }

  void _change(bool rings) {
    SolatifyHaptics.light();
    if (_trying) unawaited(NotificationService().stopRinging());
    unawaited(widget.onChanged(rings));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(
            l.suhoorRings,
            style: TextStyle(
              color: SolatifyColors.text(context),
              fontSize: SolatifyType.body,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            l.suhoorRingsDescription,
            style: TextStyle(
              color: SolatifyColors.muted(context),
              fontSize: SolatifyType.caption,
              height: 1.4,
            ),
          ),
          value: widget.rings,
          onChanged: _change,
        ),
        if (widget.rings)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, SolatifyTapTarget.min),
            ),
            onPressed: _try,
            icon: Icon(
              _trying ? Icons.stop_rounded : Icons.play_arrow_rounded,
              size: 20,
            ),
            label: Text(_trying ? l.stopRinging : l.tryRinging),
          ),
      ],
    );
  }
}
