import 'dart:io';

import 'package:http/http.dart' as http;

/// A public Wi-Fi answered with its own page, as those of hotels and airports
/// do to every request until the user signed in in the browser.
class SignInPageException implements Exception {
  const SignInPageException();
}

/// Only for requests that never get a web page or a redirect from the server
/// itself.
void throwIfSignInPage(http.Response response) {
  final type = response.headers['content-type'] ?? '';
  final status = response.statusCode;
  if (status == 511 ||
      status ~/ 100 == 3 ||
      status == 200 && type.startsWith('text/html')) {
    throw const SignInPageException();
  }
}

/// Over https such a Wi-Fi can only show a wrong certificate.
bool needsWifiSignIn(Object error) =>
    error is SignInPageException || error is HandshakeException;
