import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/widgets/action_message.dart';
import 'package:solatify/features/quran/presentation/quran_error_message.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/islamic/islamic_decorations.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/juz.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/verse_place.dart';
import 'package:solatify/features/quran/domain/verse_search.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/recitation_provider.dart';
import 'package:solatify/features/quran/presentation/verse_search_provider.dart';
import 'package:solatify/features/quran/presentation/widgets/kept_recitations_card.dart';
import 'package:solatify/features/quran/presentation/widgets/khatam_card.dart';
import 'package:solatify/features/quran/presentation/widgets/recitation_button.dart';
import 'package:solatify/features/quran/presentation/widgets/verse_hit_card.dart';

class QuranHomeScreen extends ConsumerStatefulWidget {
  const QuranHomeScreen({super.key});

  @override
  ConsumerState<QuranHomeScreen> createState() => _QuranHomeScreenState();
}

class _QuranHomeScreenState extends ConsumerState<QuranHomeScreen>
    with SingleTickerProviderStateMixin, RestorationMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// Of the cards above the tabs. Moving it also moves every list to its
  /// start.
  final ScrollController _cardsController = ScrollController();

  /// Keeps the keyboard when the phone is turned.
  final _fieldKey = GlobalKey();
  bool? _wasShort;

  /// For when Android ends the app in the background.
  final RestorableInt _keptTab = RestorableInt(0);
  final RestorableString _keptSearch = RestorableString('');

  @override
  String get restorationId => 'quran';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_keptTab, 'tab');
    registerForRestoration(_keptSearch, 'search');
    _tabController.index = _keptTab.value;
    final kept = _keptSearch.value;
    if (kept.isEmpty || _searchController.text.isNotEmpty) {
      _keptSearch.value = _searchController.text;
      return;
    }
    _searchController.text = kept;
    // The provider cannot change while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateQuery(kept);
    });
  }

  Color get _textColor => SolatifyColors.text(context);
  Color get _textSecondary => SolatifyColors.muted(context);
  Color get _accentColor => SolatifyColors.accent(context);
  Color get _tileAccentBg => SolatifyColors.accentSoft(context);
  Color get _tileAccentBorder => _accentColor.withValues(
    alpha: Theme.of(context).brightness == Brightness.dark ? 0.30 : 0.22,
  );

  AppLocalizations get _l => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(() => _keptTab.value = _tabController.index);
    // Keep the field in sync with a query that survived navigation.
    final existingQuery = ref.read(surahSearchQueryProvider);
    if (existingQuery.isNotEmpty) {
      _searchController.text = existingQuery;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToResults());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The phone was turned: the cards came or went above the results.
    final isShort = ResponsiveLayout.isShort(context);
    if (isShort != _wasShort && _searchController.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToResults());
    }
    _wasShort = isShort;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _cardsController.dispose();
    _keptTab.dispose();
    _keptSearch.dispose();
    super.dispose();
  }

  void _updateQuery(String value) {
    _keptSearch.value = value;
    ref.read(surahSearchQueryProvider.notifier).state = value;
    // The results are in the surah list.
    if (value.isNotEmpty && _tabController.index != 0) {
      _tabController.animateTo(0);
    }
    setState(() {});
    _scrollToResults();
  }

  /// With the keyboard open there is no room for the cards and the results,
  /// so the cards are only there without a query. On a short screen the search
  /// field, which must stay in view, scrolls with them: they are left out.
  void _scrollToResults() {
    if (!mounted || !_cardsController.hasClients) return;
    final offset =
        _searchController.text.isEmpty || ResponsiveLayout.isShort(context)
        ? 0.0
        : _cardsController.position.maxScrollExtent;
    final duration = SolatifyMotion.of(context, SolatifyMotion.medium);
    if (duration == Duration.zero) {
      _cardsController.jumpTo(offset);
    } else {
      _cardsController.animateTo(
        offset,
        duration: duration,
        curve: SolatifyMotion.curve,
      );
    }
  }

  void _clearSearch() {
    SolatifyHaptics.selection();
    _searchController.clear();
    _updateQuery('');
  }

  void _openSurah(int surahNumber, {int? scrollTo}) {
    SolatifyHaptics.selection();
    _searchFocusNode.unfocus();
    context.push(AppRoutes.quranSurah(surahNumber, scrollTo: scrollTo));
  }

  /// Opens the part to read where the reader left off in it, or at its
  /// start.
  void _openPart(List<int> part) {
    final QuranBookmarksState(:lastReadSurah, :lastReadVerse) = ref.read(
      quranBookmarksProvider,
    );
    if (lastReadSurah != null &&
        lastReadVerse != null &&
        part.contains(juzOf(lastReadSurah, lastReadVerse))) {
      _openSurah(lastReadSurah, scrollTo: lastReadVerse);
    } else {
      final start = juzStarts[part.first - 1];
      _openSurah(start.surah, scrollTo: start.verse);
    }
  }

  void _showDownloadFailure() {
    final isFull =
        ref.read(recitationsProvider).failure == RecitationFailure.space;
    showActionMessage(
      context,
      message: isFull ? _l.recitationHasNoRoom : _l.recitationBrokenOff,
      duration: const Duration(seconds: 6),
      actionLabel: _l.retry,
      onAction: isFull ? null : ref.read(recitationsProvider.notifier).goOn,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(recitationsProvider.select((s) => s.failureCount), (_, _) {
      _showDownloadFailure();
    });
    final searchListAsync = ref.watch(filteredSurahListProvider);
    final bookmarksState = ref.watch(quranBookmarksProvider);
    final pagePadding = ResponsiveLayout.pagePadding(context);
    final isShort = ResponsiveLayout.isShort(context);
    final searchField = Padding(
      key: _fieldKey,
      padding: pagePadding.copyWith(
        top: ResponsiveLayout.pageTopGap,
        bottom: SolatifySpacing.sm,
      ),
      child: _buildSearchField(),
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: _textColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        title: const Text(
          'Al-Qur\'an',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: IslamicBackground(
        child: SafeArea(
          child: ResponsiveCenter(
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
                children: [
                  // The keyboard may leave less than the height of the field.
                  if (!isShort)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight,
                      ),
                      child: SingleChildScrollView(
                        primary: false,
                        child: searchField,
                      ),
                    ),
                  Expanded(
                    child: NestedScrollView(
                      restorationId: 'cards',
                      controller: _cardsController,
                      headerSliverBuilder: (context, innerBoxIsScrolled) => [
                        if (isShort) SliverToBoxAdapter(child: searchField),
                        if (!isShort || _searchController.text.isEmpty)
                          SliverPadding(
                            padding: pagePadding.copyWith(
                              top: SolatifySpacing.xs,
                              bottom: ResponsiveLayout.itemGap,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: _buildCards(bookmarksState),
                            ),
                          ),
                      ],
                      // Not a Column: while the cards are in view there may
                      // be less room than the tabs need.
                      body: Stack(
                        children: [
                          Positioned.fill(
                            top: _tabsHeight,
                            child: TabBarView(
                              controller: _tabController,
                              children: [
                                _buildSurahListTab(searchListAsync),
                                _buildJuzTab(),
                                _buildBookmarksTab(bookmarksState),
                              ],
                            ),
                          ),
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: _tabsHeight,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: pagePadding.horizontal / 2,
                                vertical: 4,
                              ),
                              child: _buildTabs(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 48 px to tap, with 4 px above and below.
  static const double _tabsHeight = 56;

  Widget _buildCards(QuranBookmarksState bookmarksState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Continue reading shortcut
        AnimatedSwitcher(
          transitionBuilder: SolatifyMotion.fade,
          duration: SolatifyMotion.of(context, SolatifyMotion.medium),
          switchInCurve: SolatifyMotion.curve,
          child: bookmarksState.lastReadSurah != null
              ? _buildLastReadCard(bookmarksState)
              : const SizedBox.shrink(),
        ),
        KhatamCard(onOpenPart: _openPart),
      ],
    );
  }

  Widget _buildTabs() {
    return TabBar(
      controller: _tabController,
      indicatorColor: _accentColor,
      labelColor: _textColor,
      unselectedLabelColor: _textSecondary,
      labelStyle: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: SolatifyType.body,
      ),
      unselectedLabelStyle: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: SolatifyType.body,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: SolatifySpacing.xs),
      onTap: (_) => SolatifyHaptics.selection(),
      tabs: [
        for (final label in [
          _l.isEnglish ? 'Surahs' : 'Surah',
          'Juz',
          _l.isEnglish ? 'Saved' : 'Tersimpan',
        ])
          Tab(
            height: SolatifyTapTarget.min,
            // Never cut off on a small phone with large text.
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
          ),
      ],
    );
  }

  Widget _buildSearchField() {
    final hasQuery = _searchController.text.isNotEmpty;
    final radius = BorderRadius.circular(SolatifyRadius.md);

    return TextField(
      controller: _searchController,
      focusNode: _searchFocusNode,
      textInputAction: TextInputAction.search,
      style: TextStyle(color: _textColor, fontSize: SolatifyType.body),
      onTapOutside: (_) => _searchFocusNode.unfocus(),
      decoration: InputDecoration(
        hintText: _l.searchQuran,
        hintMaxLines: 2,
        // What is typed takes one line, level with the icon.
        maintainHintSize: false,
        hintStyle: TextStyle(
          color: SolatifyColors.muted(context),
          fontSize: SolatifyType.body,
        ),
        prefixIcon: Icon(Icons.search, color: _accentColor),
        suffixIcon: hasQuery
            ? IconButton(
                icon: Icon(Icons.clear, color: _textSecondary),
                tooltip: _l.isEnglish ? 'Clear search' : 'Hapus pencarian',
                onPressed: _clearSearch,
              )
            : null,
        filled: true,
        fillColor: SolatifyColors.softSurface(context),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: SolatifySpacing.lg,
          vertical: SolatifySpacing.md,
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: SolatifyColors.border(context)),
          borderRadius: radius,
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: _accentColor, width: 1.5),
          borderRadius: radius,
        ),
      ),
      onChanged: _updateQuery,
      onSubmitted: (_) => _searchFocusNode.unfocus(),
    );
  }

  Widget _buildLastReadCard(QuranBookmarksState state) {
    final surahName = state.lastReadSurahName ?? 'Surah ${state.lastReadSurah}';
    final verse = state.lastReadVerse;
    final title = _l.isEnglish ? 'Continue reading' : 'Terakhir Dibaca';
    final verseLabel = verse == null
        ? null
        : (_l.isEnglish ? 'Verse $verse' : 'Ayat $verse');

    return Padding(
      key: const ValueKey('quran-last-read-card'),
      padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
      child: GlassContainer(
        borderRadius: SolatifyRadius.md,
        padding: SolatifySpacing.compactCard,
        borderColor: _tileAccentBorder,
        semanticLabel:
            '$title: Surah $surahName${verseLabel == null ? '' : ', $verseLabel'}',
        onTap: () => _openSurah(state.lastReadSurah!, scrollTo: verse),
        child: ExcludeSemantics(
          child: Row(
            children: [
              Container(
                width: SolatifyIconSize.heroBox,
                height: SolatifyIconSize.heroBox,
                decoration: BoxDecoration(
                  color: _tileAccentBg,
                  borderRadius: SolatifyRadius.icon,
                ),
                child: Icon(
                  Icons.auto_stories_rounded,
                  color: _accentColor,
                  size: SolatifyIconSize.heroIcon,
                ),
              ),
              const SizedBox(width: SolatifySpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: TextStyle(
                        color: _accentColor,
                        fontSize: SolatifyType.eyebrow,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Surah $surahName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _textColor,
                        fontSize: SolatifyType.cardTitle,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (verseLabel != null)
                      Text(
                        verseLabel,
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: SolatifyType.caption,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: SolatifySpacing.sm),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: _textSecondary,
                size: SolatifyIconSize.inline,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Wraps a state view so it stays centered but can scroll on short
  /// viewports or large text scales instead of overflowing.
  Widget _scrollableState(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: ResponsiveLayout.pagePadding(
          context,
        ).copyWith(top: SolatifySpacing.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - SolatifySpacing.bottomNav)
                .clamp(0, double.infinity)
                .toDouble(),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }

  Widget _buildSurahListTab(AsyncValue<List<Surah>> searchListAsync) {
    return searchListAsync.when(
      loading: () => _scrollableState(
        SolatifyStateView.loading(
          title: _l.isEnglish ? 'Loading surahs' : 'Memuat daftar Surah',
          description: _l.isEnglish
              ? 'Preparing the list of 114 surahs.'
              : 'Menyiapkan daftar 114 Surah.',
        ),
      ),
      error: (err, stack) => _scrollableState(
        SolatifyStateView.error(
          title: _l.isEnglish
              ? 'Failed to load the Qur\'an'
              : 'Gagal Memuat Al-Qur\'an',
          description: quranErrorMessage(err, isEnglish: _l.isEnglish),
          actionLabel: _l.isEnglish ? 'Try again' : 'Coba Lagi',
          onAction: () {
            SolatifyHaptics.light();
            ref.invalidate(surahListProvider);
          },
        ),
      ),
      data: (list) {
        final query = _searchController.text.trim();
        final hits = ref.watch(verseHitsProvider);
        final canSearch = VerseSearch.canSearch(query);
        // Still the last ones while the next are looked for.
        final verses = canSearch
            ? hits.valueOrNull ?? const <VerseText>[]
            : const <VerseText>[];
        final place = ref.watch(versePlaceProvider);
        final atPlace = ref.watch(versesAtPlaceProvider);
        final asked = place == null
            ? const <VerseText>[]
            : atPlace.valueOrNull ?? const <VerseText>[];
        final searching =
            (canSearch && hits.isLoading) ||
            (place != null && atPlace.isLoading);
        if (list.isEmpty && asked.isEmpty && verses.isEmpty && !searching) {
          final surah = place?.surahs.first;
          final lacksVerse = surah != null && !surah.hasVerse(place!.verse);
          return _scrollableState(
            SolatifyStateView.empty(
              icon: Icons.search_off_rounded,
              title: lacksVerse
                  ? _l.surahHasVerses(surah.name, surah.numberOfVerses)
                  : _l.nothingFound,
              description: query.isEmpty
                  ? (_l.isEnglish
                        ? 'The surah list is empty right now.'
                        : 'Daftar Surah sedang kosong.')
                  : lacksVerse
                  ? _l.surahLacksVerse(place.verse)
                  : _l.nothingFoundFor(query),
              actionLabel: query.isEmpty
                  ? null
                  : (_l.isEnglish ? 'Clear search' : 'Hapus pencarian'),
              actionIcon: Icons.close_rounded,
              onAction: query.isEmpty ? null : _clearSearch,
            ),
          );
        }

        Widget hitCard(VerseText hit, {required String words}) => VerseHitCard(
          hit: hit,
          surahName: _surahName(hit.surah),
          query: words,
          onTap: () => _openSurah(hit.surah, scrollTo: hit.verse),
        );

        final items = <Widget Function()>[
          if (asked.isNotEmpty) () => _buildVersesHeading(_l.goToVerse),
          for (final hit in asked) () => hitCard(hit, words: ''),
          for (final surah in list) () => _buildSurahCard(surah),
          if (verses.isNotEmpty)
            () => _buildVersesHeading(_l.versesFound(verses.length))
          else if (searching)
            () => _buildVersesHeading(_l.searchingVerses),
          for (final hit in verses) () => hitCard(hit, words: query),
          if (asked.isNotEmpty || verses.isNotEmpty) _buildVersesSource,
        ];
        return ListView.builder(
          restorationId: 'surahs',
          physics: const BouncingScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: ResponsiveLayout.pagePadding(
            context,
          ).copyWith(top: SolatifySpacing.md, bottom: 80),
          itemCount: items.length,
          itemBuilder: (context, index) => items[index](),
        );
      },
    );
  }

  String _surahName(int number) =>
      ref
          .read(surahListProvider)
          .valueOrNull
          ?.where((surah) => surah.number == number)
          .firstOrNull
          ?.name ??
      '$number';

  Widget _buildVersesHeading(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: SolatifySpacing.sm),
      child: Semantics(
        header: true,
        liveRegion: true,
        child: Text(
          text,
          style: TextStyle(
            color: _textColor,
            fontSize: SolatifyType.sectionTitle,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  /// Tanzil's terms require its source to be clearly indicated.
  Widget _buildVersesSource() {
    return Padding(
      padding: const EdgeInsets.only(top: SolatifySpacing.sm),
      child: Text(
        _l.isEnglish ? BundledQuran.attributionEn : BundledQuran.attributionId,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: _textSecondary,
          fontSize: SolatifyType.eyebrow,
          height: 1.5,
        ),
      ),
    );
  }

  /// The surah list for a tab that needs the names in it.
  Widget _withSurahs(Widget Function(List<Surah> surahs) builder) {
    return ref
        .watch(surahListProvider)
        .when(
          loading: () => _scrollableState(
            SolatifyStateView.loading(
              title: _l.isEnglish ? 'Loading surahs' : 'Memuat daftar Surah',
              description: _l.isEnglish
                  ? 'Preparing the list of 114 surahs.'
                  : 'Menyiapkan daftar 114 Surah.',
            ),
          ),
          error: (err, stack) => _scrollableState(
            SolatifyStateView.error(
              title: _l.isEnglish
                  ? 'Something went wrong'
                  : 'Terjadi kesalahan',
              description: quranErrorMessage(err, isEnglish: _l.isEnglish),
              actionLabel: _l.isEnglish ? 'Try again' : 'Coba Lagi',
              onAction: () {
                SolatifyHaptics.light();
                ref.invalidate(surahListProvider);
              },
            ),
          ),
          data: builder,
        );
  }

  Widget _buildJuzTab() {
    return _withSurahs((surahs) {
      final byNumber = {for (final surah in surahs) surah.number: surah};
      String name(VerseRef ref) =>
          byNumber[ref.surah]?.name ?? 'Surah ${ref.surah}';
      final plan = ref.watch(khatamPlanProvider);
      return ListView.builder(
        restorationId: 'juz',
        physics: const BouncingScrollPhysics(),
        padding: ResponsiveLayout.pagePadding(
          context,
        ).copyWith(top: SolatifySpacing.md, bottom: 80),
        itemCount: juzStarts.length + 1,
        itemBuilder: (context, position) {
          if (position == 0) {
            return plan == null
                ? const Padding(
                    padding: EdgeInsets.only(bottom: SolatifySpacing.sm),
                    child: KhatamStartTile(),
                  )
                : const SizedBox.shrink();
          }
          final index = position - 1;
          final start = juzStarts[index];
          final end = juzEnd(
            index + 1,
            (surah) => byNumber[surah]?.numberOfVerses ?? 1,
          );
          final range =
              '${name(start)} ${start.verse} – ${name(end)} ${end.verse}';
          return Padding(
            padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
            child: GlassContainer(
              opacity: 0.92,
              borderRadius: SolatifyRadius.md,
              padding: ResponsiveLayout.listCardPadding,
              semanticLabel: 'Juz ${index + 1}, $range',
              onTap: () => _openSurah(start.surah, scrollTo: start.verse),
              child: Row(
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          _numberBadge(index + 1),
                          const SizedBox(width: SolatifySpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Juz ${index + 1}',
                                  style: TextStyle(
                                    color: _textColor,
                                    fontSize: SolatifyType.cardTitle,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  range,
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontSize: SolatifyType.caption,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: SolatifySpacing.sm),
                  if (plan == null)
                    ExcludeSemantics(
                      child: Icon(
                        Icons.chevron_right_rounded,
                        color: _accentColor,
                        size: SolatifyIconSize.heroIcon,
                      ),
                    )
                  else
                    Checkbox(
                      semanticLabel: _l.khatamJuzDone(index + 1),
                      value: plan.finished.containsKey(index + 1),
                      activeColor: _accentColor,
                      onChanged: (_) {
                        SolatifyHaptics.selection();
                        ref
                            .read(khatamPlanProvider.notifier)
                            .set(plan.toggle(index + 1, DateTime.now()));
                      },
                    ),
                ],
              ),
            ),
          );
        },
      );
    });
  }

  Widget _buildBookmarksTab(QuranBookmarksState bookmarksState) {
    return _withSurahs((allSurahs) {
      final bookmarkedKeys = bookmarksState.bookmarkedKeys.toList();
      // Parse + filter valid bookmark keys (skip malformed/legacy keys to
      // avoid a crash on int.parse). Centralized + unit-tested helper.
      final parsedBookmarks = QuranBookmarksNotifier.parseSortedBookmarkKeys(
        bookmarkedKeys,
      );

      final hasRecitations = ref.watch(
        recitationsProvider.select((s) => s.bySurah.isNotEmpty),
      );
      if (parsedBookmarks.isEmpty && !hasRecitations) {
        return _scrollableState(
          SolatifyStateView.empty(
            icon: Icons.bookmark_outline_rounded,
            title: _l.isEnglish ? 'No saved verses yet' : 'Belum Ada Penanda',
            description: _l.isEnglish
                ? 'Tap the star on any verse to save it here.'
                : 'Ayat yang kamu tandai atau simpan akan muncul di tab ini.',
          ),
        );
      }

      final verseAt = ref.watch(verseLookupProvider).valueOrNull;
      final showSource = parsedBookmarks.isNotEmpty && verseAt != null;
      return ListView.builder(
        restorationId: 'saved',
        physics: const BouncingScrollPhysics(),
        padding: ResponsiveLayout.pagePadding(
          context,
        ).copyWith(top: SolatifySpacing.md, bottom: 96),
        itemCount:
            parsedBookmarks.length +
            (hasRecitations ? 1 : 0) +
            (showSource ? 1 : 0),
        itemBuilder: (context, position) {
          if (hasRecitations && position == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
              child: KeptRecitationsCard(
                surahs: allSurahs,
                isOpen: parsedBookmarks.isEmpty,
                onOpenSurah: _openSurah,
              ),
            );
          }
          final index = position - (hasRecitations ? 1 : 0);
          if (index == parsedBookmarks.length) return _buildVersesSource();
          final surahNum = parsedBookmarks[index][0];
          final verseNum = parsedBookmarks[index][1];

          final surah = allSurahs.firstWhere(
            (s) => s.number == surahNum,
            orElse: () => Surah(
              number: surahNum,
              name: 'Surah',
              translation: '',
              numberOfVerses: 0,
              revelation: '',
            ),
          );
          return _buildBookmarkCard(
            surah,
            surahNum,
            verseNum,
            verseAt?.call(surahNum, verseNum),
          );
        },
      );
    });
  }

  void _removeSaved(String surahName, int surah, int verse) {
    SolatifyHaptics.light();
    final notifier = ref.read(quranBookmarksProvider.notifier);
    notifier.toggleBookmark(surah, verse);
    showActionMessage(
      context,
      message: _l.savedVerseRemoved(surahName, verse),
      actionLabel: _l.undo,
      onAction: () {
        // It may have been saved again in the reader.
        if (notifier.isBookmarked(surah, verse)) return;
        notifier.toggleBookmark(surah, verse);
      },
    );
  }

  Widget _buildBookmarkCard(
    Surah surah,
    int surahNum,
    int verseNum,
    VerseText? text,
  ) {
    final verseLabel = _l.isEnglish ? 'Verse $verseNum' : 'Ayat $verseNum';

    return Padding(
      key: ValueKey('quran-bookmark-$surahNum:$verseNum'),
      padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
      child: GlassContainer(
        borderRadius: SolatifyRadius.md,
        padding: const EdgeInsets.fromLTRB(
          SolatifySpacing.md,
          SolatifySpacing.xs,
          SolatifySpacing.xs,
          SolatifySpacing.xs,
        ),
        semanticLabel: [
          _l.isEnglish
              ? 'Open Surah ${surah.name}, $verseLabel'
              : 'Buka Surah ${surah.name}, $verseLabel',
          if (text != null) _l.isEnglish ? text.arabic : text.translation,
        ].join('. '),
        onTap: () => _openSurah(surahNum, scrollTo: verseNum),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(child: _numberBadge(surah.number)),
                const SizedBox(width: SolatifySpacing.md),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          surah.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _textColor,
                            fontWeight: FontWeight.bold,
                            fontSize: SolatifyType.cardTitle,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          verseLabel,
                          style: TextStyle(
                            color: _accentColor,
                            fontSize: SolatifyType.caption,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _l.isEnglish
                      ? 'Remove saved verse'
                      : 'Hapus dari simpanan',
                  constraints: const BoxConstraints(
                    minWidth: SolatifyTapTarget.min,
                    minHeight: SolatifyTapTarget.min,
                  ),
                  icon: Icon(
                    Icons.bookmark_remove_outlined,
                    color: _textSecondary,
                    size: SolatifyIconSize.cardIcon + 2,
                  ),
                  onPressed: () => _removeSaved(surah.name, surahNum, verseNum),
                ),
                ExcludeSemantics(
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: _accentColor,
                    size: SolatifyIconSize.heroIcon,
                  ),
                ),
              ],
            ),
            if (text != null)
              Padding(
                padding: const EdgeInsets.only(
                  top: SolatifySpacing.xs,
                  right: SolatifySpacing.sm,
                  bottom: SolatifySpacing.xs,
                ),
                child: ExcludeSemantics(child: VerseExcerpt(verse: text)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _numberBadge(int number) {
    return Container(
      width: SolatifyIconSize.cardBox + 4,
      height: SolatifyIconSize.cardBox + 4,
      decoration: BoxDecoration(
        color: _tileAccentBg,
        borderRadius: SolatifyRadius.icon,
        border: Border.all(color: _tileAccentBorder),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            number.toString(),
            style: TextStyle(
              color: _accentColor,
              fontWeight: FontWeight.w800,
              fontSize: SolatifyType.body,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSurahCard(Surah surah) {
    final versesLabel = _l.isEnglish
        ? '${surah.numberOfVerses} verses'
        : '${surah.numberOfVerses} ayat';
    final semanticParts = <String>[
      'Surah ${surah.name}',
      if (surah.translation.isNotEmpty)
        surah.localizedTranslation(isEnglish: _l.isEnglish),
      versesLabel,
      if (surah.revelation.isNotEmpty) surah.revelation,
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
      child: GlassContainer(
        opacity: 0.92,
        borderRadius: SolatifyRadius.md,
        padding: ResponsiveLayout.listCardPadding,
        semanticLabel: '${surah.number}. ${semanticParts.join(', ')}',
        onTap: () => _openSurah(surah.number),
        child: Row(
          children: [
            ExcludeSemantics(child: _numberBadge(surah.number)),
            const SizedBox(width: SolatifySpacing.md),
            Expanded(
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      surah.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _textColor,
                        fontSize: SolatifyType.cardTitle,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (surah.translation.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        surah.localizedTranslation(isEnglish: _l.isEnglish),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: SolatifyType.caption,
                          height: 1.3,
                        ),
                      ),
                    ],
                    const SizedBox(height: SolatifySpacing.xs),
                    Wrap(
                      spacing: SolatifySpacing.xs,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (surah.revelation.isNotEmpty) ...[
                          Text(
                            surah.revelation.toUpperCase(),
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: SolatifyType.eyebrow,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                          Icon(
                            Icons.fiber_manual_record,
                            size: 4,
                            color: SolatifyColors.subtle(context),
                          ),
                        ],
                        Text(
                          versesLabel.toUpperCase(),
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: SolatifyType.eyebrow,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: SolatifySpacing.xs),
            // A browser has no place for the files.
            if (!kIsWeb) RecitationButton(surah: surah),
          ],
        ),
      ),
    );
  }
}
