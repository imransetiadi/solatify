/// Why the phone keeps the adhan quiet although it is on in the app.
enum AdhanProblem {
  /// All notifications of Solatify are off, or were never allowed.
  notificationsOff,

  /// Only the category of the chosen sound is off (Android).
  categoryOff,

  /// Android may not ring at the exact time, so the adhan comes up to an hour
  /// late, without its sound.
  notOnTime,

  /// "Do not disturb" in its strictest kind, which mutes alarms as well.
  totalSilence,

  /// The adhan uses the volume of alarms, and that is at zero.
  alarmVolumeZero,

  /// Restricted in the background on Android 9 to 11: the notification plays
  /// the adhan by itself, at its own volume and the same one for every prayer.
  softer,

  /// Restricted in the background on Android 12 and 13: Android stops the adhan
  /// after about a minute. From 14 on it plays to its end.
  cutShort,
}
