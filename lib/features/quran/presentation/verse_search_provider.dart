import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/verse_search.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Prepared when the first search needs it, then kept.
final verseSearchProvider = FutureProvider<VerseSearch>(
  (ref) => BundledQuran().verseSearch(),
);

/// The text of any verse, for the list of saved ones.
final verseLookupProvider =
    FutureProvider<VerseText? Function(int surah, int verse)>(
      (ref) => BundledQuran().verseLookup(),
    );

/// The verses asked for by their place, such as "2:255"; empty when the search
/// field holds no place or the surah has no such verse.
final versesAtPlaceProvider = FutureProvider.autoDispose<List<VerseText>>((
  ref,
) async {
  final place = ref.watch(versePlaceProvider);
  if (place == null) return const [];
  final search = await ref.watch(verseSearchProvider.future);
  return [
    for (final surah in place.surahs)
      ...search.verses.where(
        (verse) => verse.surah == surah.number && verse.verse == place.verse,
      ),
  ];
});

/// Long enough to wait for the next letter, too short to be noticed.
const Duration _typingPause = Duration(milliseconds: 250);

/// The verses with the words in the search field.
final verseHitsProvider = FutureProvider.autoDispose<List<VerseText>>((
  ref,
) async {
  final query = ref.watch(surahSearchQueryProvider);
  // The package has no English translation.
  final inTranslation = ref.watch(
    settingsProvider.select((settings) => settings.language != 'en'),
  );
  if (!VerseSearch.canSearch(query)) return const [];

  var changed = false;
  ref.onDispose(() => changed = true);
  await Future<void>.delayed(_typingPause);
  if (changed) return const [];
  final search = await ref.watch(verseSearchProvider.future);
  return search.find(query, inTranslation: inTranslation);
});
