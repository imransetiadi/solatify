import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/kept_texts.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/town.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/other_city_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';

/// Lets the user choose a city, sets it as the location and returns it, or
/// null when they did not choose one.
Future<OfflineCity?> showManualLocationDialog(BuildContext context) async {
  // Resolve the messenger up-front so the confirmation can still be shown
  // after the dialog route has been popped.
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l = AppLocalizations.of(context);
  final city = await showDialog<OfflineCity>(
    context: context,
    builder: (_) => _CityDialog(
      title: l.chooseCity,
      keptName: 'city',
      current: (ref) => ref.read(locationProvider),
      save: (ref, city) =>
          ref.read(locationProvider.notifier).setManualCity(city),
    ),
  );
  if (city != null) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          l.isEnglish
              ? 'Location changed to ${city.name}, ${city.country}'
              : 'Lokasi diubah ke ${city.name}, ${city.country}',
        ),
      ),
    );
  }
  return city;
}

/// Lets the user choose the city whose times are shown beside those of their
/// own, see [otherCityProvider].
Future<void> showOtherCityDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => _CityDialog(
    title: AppLocalizations.of(context).chooseOtherCity,
    keptName: 'other city',
    current: (ref) => ref.read(otherCityProvider),
    save: (ref, city) => ref.read(otherCityProvider.notifier).choose(city),
  ),
);

class _CityDialog extends ConsumerStatefulWidget {
  const _CityDialog({
    required this.title,
    required this.keptName,
    required this.current,
    required this.save,
  });

  final String title;

  /// See [KeepsTexts.keptName].
  final String keptName;

  /// The city that is chosen now, marked in the list.
  final LocationEntity? Function(WidgetRef ref) current;

  /// Returns whether the city is the chosen one from now on.
  final Future<bool> Function(WidgetRef ref, OfflineCity city) save;

  @override
  ConsumerState<_CityDialog> createState() => _CityDialogState();
}

class _CityDialogState extends ConsumerState<_CityDialog>
    with KeepsTexts<_CityDialog> {
  @override
  String get keptName => widget.keptName;

  @override
  List<TextEditingController> get keptFields => [_controller];

  @override
  void onTextsFilledIn() => _query = _controller.text;

  /// Height in which the title, the field, a few cities and the button fit.
  static const double _roomForTitle = 480;

  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  /// Keeps the focus when the title above it comes and goes.
  final GlobalKey _bodyKey = GlobalKey();
  String _query = '';
  Town? _saving;

  /// What [_towns] is the answer to.
  (TownSearch, String)? _asked;
  List<Town> _towns = const [];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<Town> _find(TownSearch search) {
    final asked = (search, _query.trim());
    if (asked != _asked) {
      _asked = asked;
      _towns = asked.$2.isEmpty
          ? search.nearestFirst(PrayerTimezoneService.deviceTimezone)
          : search.find(asked.$2);
    }
    return _towns;
  }

  void _ask(String query) {
    setState(() => _query = query);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  Future<void> _select(Town town) async {
    if (_saving != null) return;
    SolatifyHaptics.selection();
    setState(() => _saving = town);
    final isEnglish = AppLocalizations.of(context).isEnglish;
    final city = OfflineCity(
      name: town.label(isEnglish: isEnglish),
      country: town.area(isEnglish: isEnglish),
      latitude: town.latitude,
      longitude: town.longitude,
      timezoneName: town.timezoneName,
    );
    final isChanged = await widget.save(ref, city);
    if (!mounted) return;
    Navigator.pop(context, isChanged ? city : null);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = SolatifyColors.accent(context);
    final muted = SolatifyColors.muted(context);
    final current = widget.current(ref);
    final search = ref.watch(townSearchProvider).valueOrNull;
    final towns = search == null ? null : _find(search);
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
      semanticLabel: widget.title,
      contentPadding: tight
          ? const EdgeInsets.symmetric(
              horizontal: SolatifySpacing.md,
              vertical: SolatifySpacing.sm,
            )
          : null,
      title: tight ? null : Semantics(header: true, child: Text(widget.title)),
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
                  hintMaxLines: 2,
                  // What is typed takes one line, level with the icon.
                  maintainHintSize: false,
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
                            _ask('');
                          },
                        ),
                ),
                onChanged: _ask,
              ),
            ),
            const SizedBox(height: SolatifySpacing.sm),
            Expanded(
              child: AnimatedSwitcher(
                transitionBuilder: SolatifyMotion.fade,
                duration: SolatifyMotion.of(context, SolatifyMotion.fast),
                child: towns == null
                    ? const Center(
                        key: ValueKey('loading'),
                        child: CircularProgressIndicator(),
                      )
                    : towns.isEmpty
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
                        controller: _scrollController,
                        itemCount: towns.length + 1,
                        separatorBuilder: (_, _) => Divider(
                          color: SolatifyColors.border(context),
                          height: 1,
                        ),
                        itemBuilder: (context, index) {
                          if (index == towns.length) {
                            return Padding(
                              padding: const EdgeInsets.all(SolatifySpacing.sm),
                              child: Text(
                                '${l.isEnglish ? 'Places' : 'Data kota'}: '
                                '${BundledTowns.attribution}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: SolatifyType.caption,
                                ),
                              ),
                            );
                          }
                          final town = towns[index];
                          final area = town.area(isEnglish: l.isEnglish);
                          final name = town.label(isEnglish: l.isEnglish);
                          // By name for a place chosen from an older list.
                          final isCurrent =
                              current != null &&
                              ((name == current.city &&
                                      area == current.country) ||
                                  (town.latitude == current.latitude &&
                                      town.longitude == current.longitude));
                          final isSaving = identical(_saving, town);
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
                              name,
                              style: TextStyle(
                                color: SolatifyColors.text(context),
                                fontWeight: isCurrent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              isCurrent
                                  ? '$area • '
                                        '${l.isEnglish ? 'Current' : 'Saat ini'}'
                                  : area,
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
                            onTap: () => _select(town),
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
