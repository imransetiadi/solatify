/// Reminders beside the prayer times. All are off until chosen. New ones go
/// to the end: the ID of a notification counts from here.
enum ExtraReminder {
  morningDhikr('zikir_pagi'),
  eveningDhikr('zikir_petang'),
  kahf('al_kahf'),
  voluntaryFast('puasa_senin_kamis'),

  /// Only while there is a target to finish the Qur'an.
  khatam('khatam'),

  /// At the time chosen in `SettingsState.lastThirdReminderMinutes`.
  lastThird('sepertiga_malam'),

  /// Arafah, Tasua and Ashura.
  yearlyFasts('puasa_arafah_asyura'),

  /// The 13th, 14th and 15th of a Hijri month.
  whiteDaysFast('puasa_ayyamul_bidh'),

  /// `SettingsState.prayerEndsReminderMinutes` before the time of a prayer
  /// ends that is not ticked in the tracker.
  prayerEnds('belum_salat');

  const ExtraReminder(this.key);

  /// How the choice is stored.
  final String key;

  /// The reminders in a stored list; anything unknown is left out.
  static Set<ExtraReminder> fromStored(Object? stored) => {
    if (stored is Iterable)
      for (final reminder in values)
        if (stored.contains(reminder.key)) reminder,
  };
}
