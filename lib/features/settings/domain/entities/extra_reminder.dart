/// Reminders beside the prayer times. All are off until chosen.
enum ExtraReminder {
  morningDhikr('zikir_pagi'),
  eveningDhikr('zikir_petang'),
  kahf('al_kahf'),
  voluntaryFast('puasa_senin_kamis'),

  /// Only while there is a target to finish the Qur'an.
  khatam('khatam'),

  /// At the time chosen in `SettingsState.lastThirdReminderMinutes`.
  lastThird('sepertiga_malam');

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
