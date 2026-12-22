import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/verse_search.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Prepared when the first search needs it, then kept.
final verseSearchProvider = FutureProvider<VerseSearch>(
  (ref) => BundledQuran().verseSearch(),
);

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
