/// A latitude or longitude as it may be sent to another service: rounded to
/// three decimals, which is at most about 80 m from the real position.
///
/// That is enough to look for places nearby or to name a city, and does not
/// tell which house someone is in. Distances and prayer times are worked out
/// on the phone from the exact position.
double approximateDegrees(double degrees) => (degrees * 1000).round() / 1000;
