import 'dart:io';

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
