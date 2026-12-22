import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Incremented whenever a tracker change could not be saved, so the screen
/// can tell the user (the change itself is rolled back).
final trackerWriteFailureProvider = StateProvider<int>((ref) => 0);
