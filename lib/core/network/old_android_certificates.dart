import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The root certificate "ISRG Root X1" of Let's Encrypt, as it is on
/// https://letsencrypt.org/certs/isrgrootx1.pem. Android's player has its own
/// copy in res/raw, see res/xml/network_security_config.xml.
const isrgRootAsset = 'assets/certificates/isrg_root_x1.pem';

/// Android keeps each root certificate in a file with this kind of name.
const _isrgRootOnAndroid = '/system/etc/security/cacerts/6187b673.0';

/// Android 7.0 is older than this certificate, and without it nothing can be
/// loaded from servers that use Let's Encrypt, such as the one with the
/// recitations. All certificates are still checked.
Future<void> trustLetsEncryptOnOldAndroid({
  @visibleForTesting String rootOnAndroid = _isrgRootOnAndroid,
  @visibleForTesting void Function(Uint8List root)? trust,
}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    if (File(rootOnAndroid).existsSync()) return;
    final root = await rootBundle.load(isrgRootAsset);
    (trust ?? SecurityContext.defaultContext.setTrustedCertificatesBytes)(
      Uint8List.sublistView(root),
    );
  } catch (error) {
    debugPrint('Adding the certificate of Let\'s Encrypt failed: $error');
  }
}
