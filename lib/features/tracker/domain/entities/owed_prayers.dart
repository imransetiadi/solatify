/// Missed prayers someone still wants to make up, by prayer. The numbers are
/// theirs: a prayer that is not marked in the tracker is often only not
/// marked, so the app never counts one by itself.
class OwedPrayers {
  const OwedPrayers([this._counts = const {}]);

  factory OwedPrayers.fromJson(Object? json) {
    if (json is! Map) return const OwedPrayers();
    return OwedPrayers(
      _valid({
        for (final MapEntry(:key, :value) in json.entries)
          if (key is String && value is int) key: value,
      }),
    );
  }

  /// A hundred years; only keeps typing errors in check.
  static const int maxOwed = 36500;

  final Map<String, int> _counts;

  int of(String prayer) => _counts[prayer] ?? 0;

  int get total => _counts.values.fold(0, (sum, count) => sum + count);

  OwedPrayers withCount(String prayer, int count) =>
      OwedPrayers(_valid({..._counts, prayer: count}));

  Map<String, int> toJson() => {..._counts};

  static Map<String, int> _valid(Map<String, int> counts) => {
    for (final MapEntry(:key, :value) in counts.entries)
      if (value > 0) key: value.clamp(0, maxOwed),
  };
}
