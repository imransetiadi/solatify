import 'package:flutter/material.dart';
import 'package:solatify/core/services/time_to_act.dart';

/// Shows [message] at the bottom of the screen with a button, such as "Undo".
/// Without [onAction] there is nothing to do about it and no button.
///
/// It leaves by itself, except while a screen reader is on: who first hears
/// the message and then looks for the button would come too late. It then
/// stays until it is used or closed, or the next message takes its place.
///
/// An offer to undo is about the state just before it. Whatever else changes
/// the same thing takes the message away, see [hideActionMessage].
void showActionMessage(
  BuildContext context, {
  required String message,
  required String actionLabel,
  required VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  final hasButton = onAction != null;
  final stays = hasButton && MediaQuery.accessibleNavigationOf(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: hasButton ? TimeToAct.of(duration) : duration,
        persist: stays,
        showCloseIcon: stays,
        action: hasButton
            ? SnackBarAction(label: actionLabel, onPressed: onAction)
            : null,
      ),
    );
}

/// Takes away an offer that no longer fits.
void hideActionMessage(BuildContext context) =>
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
