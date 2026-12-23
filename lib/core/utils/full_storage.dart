import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Whether [error] says that the phone has no room left to write.
bool isStorageFull(Object error) =>
    error is FileSystemException &&
    const {
      _noSpace,
      _overQuotaAndroid,
      _overQuotaIos,
    }.contains(error.osError?.errorCode);

const _noSpace = 28; // ENOSPC
const _overQuotaAndroid = 122; // EDQUOT
const _overQuotaIos = 69; // EDQUOT

/// Whether [bytes] more fit on the phone, tried by writing them for a moment.
/// For what fails without saying why.
Future<bool> hasRoomFor(int bytes) async {
  File? file;
  try {
    file = File('${(await getTemporaryDirectory()).path}/room_for_more');
    await file.writeAsBytes(Uint8List(bytes));
    return true;
  } catch (error) {
    return !isStorageFull(error);
  } finally {
    try {
      await file?.delete();
    } catch (error) {
      debugPrint('Could not delete the file that tried the room: $error');
    }
  }
}
