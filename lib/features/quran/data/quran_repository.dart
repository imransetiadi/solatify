import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import '../../../core/database/hive_service.dart';
import '../domain/models/quran_models.dart';
import 'bundled_quran.dart';

class QuranRepository {
  QuranRepository({
    http.Client? client,
    BundledQuran? bundled,
    bool offlineFallback = true,
    Duration requestTimeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _bundled = offlineFallback ? (bundled ?? BundledQuran()) : null,
       _requestTimeout = requestTimeout;
  final http.Client _client;

  /// Bundled Tanzil text, until the full surah is there. Null when the fallback
  /// is turned off.
  final BundledQuran? _bundled;

  /// Without a timeout a captive portal or weak signal could keep the
  /// loading spinner up for minutes before the retry button appears.
  final Duration _requestTimeout;

  static const String _baseUrl = 'https://quran-api-id.vercel.app';

  Future<http.Response> _get(Uri uri) async {
    final streamed = await _client
        .send(http.Request('GET', uri))
        .timeout(_requestTimeout);
    return http.Response.fromStream(streamed).timeout(_requestTimeout);
  }

  Future<T?> _bundledOrNull<T>(Future<T> Function(BundledQuran) load) async {
    final bundled = _bundled;
    if (bundled == null) return null;
    try {
      return await load(bundled);
    } catch (e) {
      debugPrint('Bundled Qur\'an fallback failed: $e');
      return null;
    }
  }

  /// The surah with its verses, from the phone if it was fetched before.
  ///
  /// If not, the server may take long to answer or not answer at all. So the
  /// copy inside the app comes first, for people to begin reading, and the
  /// full surah when it is there. When it cannot be fetched, the copy comes
  /// once more, no longer [Surah.fetching].
  Stream<Surah> readSurah(int number) async* {
    final box = await HiveService.openBoxOnDemand(
      HiveService.quranDetailBoxName,
    );
    final cached = await _cachedSurah(box, number);
    // Older versions did not store English.
    if (cached?.verses?.first.translationEn.isNotEmpty ?? false) {
      yield cached!;
      return;
    }

    final fetching = _fetchSurah(number, box);
    var isOver = false;
    unawaited(
      fetching.then<void>(
        (_) => isOver = true,
        // Told below.
        onError: (Object _) {},
      ),
    );
    final copy = cached ?? await _bundledOrNull((b) => b.surah(number));
    if (copy != null && !isOver) yield copy.copyWith(fetching: true);

    try {
      yield await fetching;
    } catch (e) {
      final failure = QuranLoadException.from(e);
      if (copy == null) throw failure;
      yield copy;
    }
  }

  Future<Surah?> _cachedSurah(Box<dynamic>? box, int number) async {
    final key = number.toString();
    if (box == null || !box.containsKey(key)) return null;
    try {
      final data = box.get(key);
      if (data == null) return null;
      // Large surahs (Al-Baqarah) are hundreds of KB of JSON: decode off
      // the UI isolate so opening them does not stall the transition.
      final surah = Surah.fromJson(
        await compute(_decodeJsonMap, data as String),
      );
      return (surah.verses?.isNotEmpty ?? false) ? surah : null;
    } catch (e) {
      debugPrint('Surah $number cache is corrupt: $e');
      await box.delete(key);
      return null;
    }
  }

  Future<Surah> _fetchSurah(int number, Box<dynamic>? box) async {
    final response = await _get(Uri.parse('$_baseUrl/surah/$number'));
    if (response.statusCode != 200) {
      throw QuranLoadException(
        QuranLoadFailure.server,
        'HTTP ${response.statusCode}',
      );
    }
    final body = await compute(_decodeJsonMap, response.body);
    final rawDetail = body['data'];
    final Map<String, dynamic> detailMap;
    if (rawDetail is Map) {
      detailMap = Map<String, dynamic>.from(rawDetail);
    } else if (rawDetail is List && rawDetail.isNotEmpty) {
      detailMap = Map<String, dynamic>.from(rawDetail.first as Map);
    } else {
      throw QuranLoadException(
        QuranLoadFailure.format,
        'detail is ${rawDetail.runtimeType}',
      );
    }

    final surah = Surah.fromJson(detailMap);
    // An empty surah would otherwise be served from the cache forever,
    // so "Try again" could never fix it.
    if (surah.verses?.isEmpty ?? true) {
      throw const QuranLoadException(QuranLoadFailure.format, 'no verses');
    }
    if (box != null) {
      try {
        await box.put(number.toString(), jsonEncode(surah.toJson()));
      } catch (e) {
        debugPrint('Caching surah $number failed: $e');
      }
    }
    return surah;
  }
}

Map<String, dynamic> _decodeJsonMap(String source) {
  final decoded = jsonDecode(source);
  if (decoded is! Map) {
    throw const QuranLoadException(QuranLoadFailure.format, 'not a map');
  }
  return Map<String, dynamic>.from(decoded);
}

enum QuranLoadFailure { offline, timeout, server, format }

/// Why Quran data could not be loaded; the UI turns [failure] into a
/// localised message (see `quranErrorMessage`).
class QuranLoadException implements Exception {
  const QuranLoadException(this.failure, [this.detail]);

  factory QuranLoadException.from(Object error) {
    if (error is QuranLoadException) return error;
    debugPrint('Quran request failed: $error');
    if (error is TimeoutException) {
      return QuranLoadException(QuranLoadFailure.timeout, '$error');
    }
    if (error is SocketException || error is http.ClientException) {
      return QuranLoadException(QuranLoadFailure.offline, '$error');
    }
    if (error is FormatException) {
      return QuranLoadException(QuranLoadFailure.format, '$error');
    }
    return QuranLoadException(QuranLoadFailure.server, '$error');
  }

  final QuranLoadFailure failure;
  final String? detail;

  @override
  String toString() => 'QuranLoadException(${failure.name}: $detail)';
}
