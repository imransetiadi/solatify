/// Which way a phone points, however it is held.
///
/// Flat or leaning it is the way of its top edge. Upright, that edge points at
/// the sky, and a little past upright at whoever holds the phone: the opposite
/// way. From there on the back of the phone counts, which faces what the user
/// faces.
class HeldPhone {
  bool _isUpright = false;

  /// [top] and [back] are the directions of the top edge and the back.
  /// [raised] is how far the top edge is raised: 0 degrees flat, 90 upright,
  /// more when the screen looks down.
  double heading({
    required double top,
    required double back,
    required double raised,
  }) {
    // Two limits, so that the needle does not jump to and fro at one of them.
    _isUpright = _isUpright
        ? raised > 60 && raised < 150
        : raised > 70 && raised < 140;
    return _isUpright ? back : top;
  }
}
