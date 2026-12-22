class HijriEvent {
  const HijriEvent({
    required this.id,
    required this.nameAr,
    required this.nameId,
    required this.gregorianDate,
    required this.hijriYear,
    required this.hijriMonth,
    required this.hijriDay,
    required this.description,
    required this.isImportant,
    this.hasWorship = false,
  });

  final int id;
  final String nameAr;
  final String nameId;
  final DateTime gregorianDate;
  final int hijriYear;
  final int hijriMonth;
  final int hijriDay;
  final String description;
  final bool isImportant;

  /// A day with a fast, a prayer or nights to get ready for. Home announces
  /// these a few days before.
  final bool hasWorship;
}
