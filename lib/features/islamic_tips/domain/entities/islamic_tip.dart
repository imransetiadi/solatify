/// The days on which a tip can be followed. All tips are in the list at any
/// time; this is about the tip of the day.
enum TipSeason {
  always,

  /// Thursday, to be ready for it, and Friday.
  friday,

  /// The first nine days of Dhu al-Hijjah; the ninth is the day of Arafah.
  arafah;

  bool includes(
    DateTime day, {
    required int hijriMonth,
    required int hijriDay,
  }) => switch (this) {
    always => true,
    friday =>
      day.weekday == DateTime.thursday || day.weekday == DateTime.friday,
    arafah => hijriMonth == 12 && hijriDay <= 9,
  };
}

class IslamicTip {
  const IslamicTip({
    required this.id,
    required this.title,
    required this.content,
    required this.reference,
    required this.category,
    this.season = TipSeason.always,
  });

  final int id;
  final String title;
  final String content;
  final String reference;
  final String category;
  final TipSeason season;
}
