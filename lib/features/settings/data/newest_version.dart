import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:solatify/core/utils/sign_in_page.dart';

/// Where the newest version can be downloaded, with what is new in it.
final Uri downloadPage = Uri.https('solatify.my.id');

/// The version that the download button of the website offers.
///
/// Not asked of GitHub: a release is there some time before the website offers
/// it, and has been there without its APK.
Future<String> fetchNewestVersion({http.Client? client}) async {
  final asked = Uri.https('solatify.my.id', '/version.json');
  final response = await (client?.get(asked) ?? http.get(asked)).timeout(
    const Duration(seconds: 15),
  );
  throwIfSignInPage(response);
  if (response.statusCode != 200) {
    throw http.ClientException('Status ${response.statusCode}', asked);
  }
  final version = switch (jsonDecode(response.body)) {
    {'version': final String version} => version,
    _ => '',
  };
  if (_numbers(version) == null) throw FormatException('Version', version);
  return version;
}

/// Whether [offered] is higher than [own]: 1.10.0 is higher than 1.9.2.
bool isNewerVersion(String offered, {required String own}) {
  final a = _numbers(offered);
  final b = _numbers(own);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

List<int>? _numbers(String version) {
  final match = RegExp(
    r'^(\d{1,4})\.(\d{1,4})\.(\d{1,4})$',
  ).firstMatch(version);
  if (match == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
}
