import 'dart:convert';
import 'dart:io';

// Comes with other packages.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/network/old_android_certificates.dart';

/// Android 7.0 lacks the root certificate that the recitation server needs.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const android = 'android/app/src/main';
  String read(String path) => File(path).readAsStringSync();

  test('it is the root certificate of Let\'s Encrypt', () {
    final pem = read(isrgRootAsset);
    final der = base64.decode(
      pem
          .split('\n')
          .where((line) => line.isNotEmpty && !line.startsWith('-----'))
          .join(),
    );
    // The fingerprint that Mozilla, Google and others publish for it.
    expect(
      '${sha256.convert(der)}',
      '96bcec06264976f37460779acf28c5a7cfe8a3c0aae11a8ffcee05c0bddf08c6',
    );
    expect(read('$android/res/raw/isrg_root_x1.pem'), pem);
  });

  test('the player trusts it besides those of the phone', () {
    expect(
      read('$android/AndroidManifest.xml'),
      contains('android:networkSecurityConfig="@xml/network_security_config"'),
    );
    final old = read('$android/res/xml/network_security_config.xml');
    expect(old, contains('<certificates src="system" />'));
    expect(old, contains('<certificates src="@raw/isrg_root_x1" />'));
    // The usual rules stay: no user certificates, nothing about cleartext.
    expect(old, isNot(contains('src="user"')));
    expect(old, isNot(contains('cleartextTrafficPermitted')));
    expect(
      read('$android/res/xml-v26/network_security_config.xml'),
      endsWith('<network-security-config />\n'),
    );
  });

  test('is added only where Android lacks it', () async {
    final folder = Directory.systemTemp.createTempSync('cacerts');
    addTearDown(() => folder.deleteSync(recursive: true));
    final root = File('${folder.path}/6187b673.0');
    final trusted = <Uint8List>[];
    Future<void> trust() => trustLetsEncryptOnOldAndroid(
      rootOnAndroid: root.path,
      trust: trusted.add,
    );

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await trust();
    expect(trusted, isEmpty);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await trust();
    expect(utf8.decode(trusted.single), read(isrgRootAsset));

    root.createSync();
    await trust();
    expect(trusted, hasLength(1));
  });

  test('Dart can read it', () {
    expect(
      () => SecurityContext(
        withTrustedRoots: false,
      ).setTrustedCertificatesBytes(File(isrgRootAsset).readAsBytesSync()),
      returnsNormally,
    );
  });
}
