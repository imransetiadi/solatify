/// Why the phone keeps the adhan quiet although it is on in the app.
enum AdhanProblem {
  /// All notifications of Solatify are off, or were never allowed.
  notificationsOff,

  /// Only the category of the chosen sound is off (Android).
  categoryOff,

  /// Android may not ring at the exact time, so the adhan comes up to an hour
  /// late, without its sound.
  notOnTime,
}
