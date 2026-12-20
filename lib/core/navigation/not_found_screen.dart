import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/widgets/islamic/islamic_decorations.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';

/// Shown for a link the app does not know (an old notification, a widget
/// tap after an update, a mistyped deep link) instead of the router's
/// unthemed English error page.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: IslamicBackground(
        child: SafeArea(
          child: Center(
            child: SolatifyStateView.empty(
              icon: Icons.explore_off_outlined,
              title: l.pageNotFoundTitle,
              description: l.pageNotFoundMessage,
              actionLabel: l.backToHome,
              actionIcon: Icons.home_outlined,
              onAction: () => context.go(AppRoutes.home),
            ),
          ),
        ),
      ),
    );
  }
}
