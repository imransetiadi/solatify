import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_provider.dart';

void main() {
  test('morning and evening both include Bismillahilladzi, 3 times', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    for (final list in [
      container.read(morningDhikrProvider),
      container.read(eveningDhikrProvider),
    ]) {
      final bismillah = list.where(
        (d) => d.arabicText.contains('لَا يَضُرُّ مَعَ اسْمِهِ'),
      );
      expect(bismillah, hasLength(1));
      expect(bismillah.single.count, 3);
      // Saved progress is keyed by id, so ids must stay unique per list.
      expect(list.map((d) => d.id).toSet(), hasLength(list.length));
    }
  });
}
