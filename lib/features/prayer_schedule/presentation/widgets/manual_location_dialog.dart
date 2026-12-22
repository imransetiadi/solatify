import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';

/// Lets the user choose a city, sets it as the location and returns it, or
/// null when they did not choose one.
Future<OfflineCity?> showManualLocationDialog(BuildContext context) {
  // Resolve the messenger up-front so the confirmation can still be shown
  // after the dialog route has been popped.
  final messenger = ScaffoldMessenger.maybeOf(context);
  return showDialog<OfflineCity>(
    context: context,
    builder: (_) => _ManualLocationDialog(messenger: messenger),
  );
}

class _ManualLocationDialog extends ConsumerStatefulWidget {
  const _ManualLocationDialog({required this.messenger});

  final ScaffoldMessengerState? messenger;

  @override
  ConsumerState<_ManualLocationDialog> createState() =>
      _ManualLocationDialogState();
}

class _ManualLocationDialogState extends ConsumerState<_ManualLocationDialog> {
  /// Height in which the title, the field, a few cities and the button fit.
  static const double _roomForTitle = 480;

  final TextEditingController _controller = TextEditingController();

  /// Keeps the focus when the title above it comes and goes.
  final GlobalKey _bodyKey = GlobalKey();
  String _query = '';
  OfflineCity? _saving;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _select(OfflineCity city) async {
    if (_saving != null) return;
    SolatifyHaptics.selection();
    setState(() => _saving = city);
    try {
      await ref.read(locationProvider.notifier).setManualCity(city);
    } catch (error) {
      debugPrint('Manual location update failed: $error');
    }
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    Navigator.pop(context, city);
    widget.messenger?.showSnackBar(
      SnackBar(
        content: Text(
          l.isEnglish
              ? 'Location changed to ${city.name}, ${city.country}'
              : 'Lokasi diubah ke ${city.name}, ${city.country}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = SolatifyColors.accent(context);
    final muted = SolatifyColors.muted(context);
    final current = ref.read(locationProvider);
    final query = _query.toLowerCase().trim();
    final cities = LocationService.defaultCities.where((city) {
      if (query.isEmpty) return true;
      return city.name.toLowerCase().contains(query) ||
          city.country.toLowerCase().contains(query);
    }).toList();
    final size = MediaQuery.sizeOf(context);
    final free =
        size.height -
        MediaQuery.viewInsetsOf(context).bottom -
        MediaQuery.paddingOf(context).top;
    // A small phone with the keyboard open: the cities found come before a
    // title and a button of their own to close the dialog.
    final tight = free < _roomForTitle;

    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: tight ? SolatifySpacing.xs : SolatifySpacing.xl,
      ),
      semanticLabel: tight ? l.chooseCity : null,
      contentPadding: tight
          ? const EdgeInsets.symmetric(
              horizontal: SolatifySpacing.md,
              vertical: SolatifySpacing.sm,
            )
          : null,
      title: tight ? null : Semantics(header: true, child: Text(l.chooseCity)),
      content: SizedBox(
        key: _bodyKey,
        // Never more than fits: the dialog makes it narrower and lower.
        width: 560,
        height: tight ? free : math.min(520, free * 0.55),
        child: Column(
          children: [
            _withBackButton(
              tight,
              TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l.isEnglish
                      ? 'Search city or province...'
                      : 'Cari kota atau provinsi...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l.isEnglish
                              ? 'Clear search'
                              : 'Hapus pencarian',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            const SizedBox(height: SolatifySpacing.sm),
            Expanded(
              child: AnimatedSwitcher(
                transitionBuilder: SolatifyMotion.fade,
                duration: SolatifyMotion.of(context, SolatifyMotion.fast),
                child: cities.isEmpty
                    ? SingleChildScrollView(
                        key: const ValueKey('no-city'),
                        child: SolatifyStateView.empty(
                          compact: true,
                          icon: Icons.location_off_outlined,
                          title: l.isEnglish
                              ? 'City not found'
                              : 'Kota tidak ditemukan',
                          description: l.isEnglish
                              ? 'Try another city or province name.'
                              : 'Coba nama kota atau provinsi lain.',
                        ),
                      )
                    : ListView.separated(
                        key: const ValueKey('city-list'),
                        itemCount: cities.length,
                        separatorBuilder: (_, _) => Divider(
                          color: SolatifyColors.border(context),
                          height: 1,
                        ),
                        itemBuilder: (context, index) {
                          final city = cities[index];
                          final isCurrent =
                              city.name == current.city &&
                              city.country == current.country;
                          final isSaving = identical(_saving, city);
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            selected: isCurrent,
                            enabled: _saving == null || isSaving,
                            leading: Icon(
                              isCurrent
                                  ? Icons.my_location_rounded
                                  : Icons.location_city_rounded,
                              color: accent,
                            ),
                            title: Text(
                              city.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: SolatifyColors.text(context),
                                fontWeight: isCurrent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              isCurrent
                                  ? '${city.country} • '
                                        '${l.isEnglish ? 'Current' : 'Saat ini'}'
                                  : city.country,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: SolatifyType.caption,
                              ),
                            ),
                            trailing: isSaving
                                ? SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: accent,
                                    ),
                                  )
                                : Icon(
                                    isCurrent
                                        ? Icons.check_circle_rounded
                                        : Icons.chevron_right_rounded,
                                    color: isCurrent ? accent : muted,
                                  ),
                            onTap: () => _select(city),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
      actions: tight
          ? null
          : [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l.cancel),
              ),
            ],
    );
  }

  Widget _withBackButton(bool show, Widget field) {
    return Row(
      children: [
        if (show)
          IconButton(
            tooltip: AppLocalizations.of(context).cancel,
            icon: const BackButtonIcon(),
            onPressed: () => Navigator.pop(context),
          ),
        Expanded(key: const ValueKey('field'), child: field),
      ],
    );
  }
}
