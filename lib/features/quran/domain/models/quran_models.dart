class Surah {
  Surah({
    required this.number,
    required this.name,
    required this.translation,
    this.translationEn = '',
    required this.numberOfVerses,
    required this.revelation,
    this.verses,
    this.bundled = false,
    this.fetching = false,
  });

  factory Surah.fromJson(Map<String, dynamic> json) {
    final rawVerses = json['verses'] ?? json['ayat'];
    List<Verse>? parsedVerses;
    if (rawVerses != null) {
      if (rawVerses is List) {
        parsedVerses = rawVerses
            .map((v) => Verse.fromJson(Map<String, dynamic>.from(v)))
            .toList();
      } else if (rawVerses is Map) {
        parsedVerses = rawVerses.entries
            .map((e) => Verse.fromJson(Map<String, dynamic>.from(e.value)))
            .toList();
      }
    }

    final int num = json['number'] ?? json['nomor'] ?? 0;

    // name parsing:
    String nm = '';
    final nameData = json['name'];
    if (nameData is String) {
      nm = nameData;
    } else if (nameData is Map) {
      nm =
          nameData['transliteration']?['id'] ??
          nameData['transliteration']?['en'] ??
          nameData['short'] ??
          '';
    }

    // translation parsing (both languages; the cache stores them as
    // `translation` + `translationEn`):
    String trans = '';
    String transEn = json['translationEn'] is String
        ? json['translationEn'] as String
        : '';
    final transData =
        json['translation'] ??
        (nameData is Map ? nameData['translation'] : null);
    if (transData is String) {
      trans = transData;
    } else if (transData is Map) {
      trans = transData['id'] ?? transData['en'] ?? '';
      transEn = transData['en'] ?? transEn;
    }

    // revelation parsing:
    String rev = '';
    final revData =
        json['revelation'] ?? json['tempatTurun'] ?? json['tempat_turun'];
    if (revData is String) {
      rev = revData;
    } else if (revData is Map) {
      rev = revData['id'] ?? revData['en'] ?? '';
    }

    return Surah(
      number: num,
      name: nm,
      translation: trans,
      translationEn: transEn,
      numberOfVerses:
          json['numberOfVerses'] ??
          json['jumlahAyat'] ??
          json['jumlah_ayat'] ??
          0,
      revelation: rev,
      verses: parsedVerses,
    );
  }
  final int number;
  final String name;
  final String translation;

  /// English meaning of the surah name; empty for caches made before it
  /// was stored.
  final String translationEn;

  String localizedTranslation({required bool isEnglish}) =>
      isEnglish && translationEn.isNotEmpty ? translationEn : translation;
  final int numberOfVerses;
  final String revelation; // Makkiyah / Madaniyah
  final List<Verse>? verses;

  /// Served from the bundled Tanzil text instead of the online API. Tanzil's
  /// verse 1 then already carries the Basmalah, and its source must be shown.
  final bool bundled;

  /// The full surah has been asked for and is not there yet.
  final bool fetching;

  Surah copyWith({
    int? number,
    String? name,
    String? translation,
    int? numberOfVerses,
    String? revelation,
    List<Verse>? verses,
    bool? fetching,
  }) {
    return Surah(
      number: number ?? this.number,
      name: name ?? this.name,
      translation: translation ?? this.translation,
      translationEn: translationEn,
      numberOfVerses: numberOfVerses ?? this.numberOfVerses,
      revelation: revelation ?? this.revelation,
      verses: verses ?? this.verses,
      bundled: bundled,
      fetching: fetching ?? this.fetching,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'number': number,
      'name': name,
      'translation': translation,
      'translationEn': translationEn,
      'numberOfVerses': numberOfVerses,
      'revelation': revelation,
      'verses': verses?.map((v) => v.toJson()).toList(),
    };
  }
}

class Verse {
  Verse({
    required this.number,
    required this.arabic,
    required this.latin,
    required this.translation,
    this.translationEn = '',
    required this.audioUrl,
  });

  factory Verse.fromJson(Map<String, dynamic> json) {
    int num = 0;
    final numData = json['number'];
    if (numData is int) {
      num = numData;
    } else if (numData is Map) {
      num = numData['inSurah'] ?? numData['inQuran'] ?? 0;
    } else if (json['nomorAyat'] != null) {
      num = json['nomorAyat'] as int;
    }

    String ar = '';
    final textData = json['text'] ?? json['teksArab'] ?? json['teks_arab'];
    if (textData is String) {
      ar = textData;
    } else if (textData is Map) {
      ar = textData['arab'] ?? '';
    } else if (json['arabic'] != null) {
      ar = json['arabic'] as String;
    }

    String lat = json['latin'] ?? '';
    if (lat.isEmpty) {
      if (textData is Map) {
        final transData = textData['transliteration'];
        if (transData is Map) {
          lat = transData['id'] ?? transData['en'] ?? '';
        } else if (transData is String) {
          lat = transData;
        }
      }
    }

    String tr = '';
    String trEn = json['translationEn'] is String
        ? json['translationEn'] as String
        : '';
    final transData =
        json['translation'] ?? json['teksIndonesia'] ?? json['teks_indonesia'];
    if (transData is String) {
      tr = transData;
    } else if (transData is Map) {
      tr = transData['id'] ?? transData['en'] ?? '';
      trEn = transData['en'] ?? trEn;
    }

    String aud = '';
    final audioData = json['audio'];
    if (audioData is String) {
      aud = audioData;
    } else if (audioData is Map) {
      final secondary = audioData['secondary'];
      final candidates = <String>[
        if (audioData['primary'] is String) audioData['primary'] as String,
        if (secondary is List) ...secondary.whereType<String>(),
        ...audioData.values.whereType<String>(),
      ].where((url) => url.isNotEmpty).toList();
      // Prefer a URL that is not on a known-dead host; fall back to the first.
      aud = candidates.firstWhere(
        (url) => !_isDeadAudioHost(url),
        orElse: () => candidates.isEmpty ? '' : candidates.first,
      );
    } else if (json['audioUrl'] is String) {
      aud = json['audioUrl'] as String;
    }

    return Verse(
      number: num,
      arabic: ar,
      latin: lat,
      translation: tr,
      translationEn: trEn,
      // Also repairs URLs from older caches that point at a dead host.
      audioUrl: normalizeQuranAudioUrl(aud),
    );
  }

  static const _deadAudioHost = 'cdn.alquran.cloud';

  static bool _isDeadAudioHost(String url) =>
      Uri.tryParse(url)?.host == _deadAudioHost;

  /// `cdn.alquran.cloud` no longer resolves (no DNS record), so audio from it
  /// never loads. The same recitations are served by `cdn.islamic.network`
  /// under the same reciter id and global ayah number:
  ///   https://cdn.alquran.cloud/media/audio/ayah/ar.alafasy/1
  ///   -> https://cdn.islamic.network/quran/audio/128/ar.alafasy/1.mp3
  static String normalizeQuranAudioUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host != _deadAudioHost) return url;

    final segments = uri.pathSegments;
    final ayahIndex = segments.indexOf('ayah');
    if (ayahIndex < 0 || segments.length < ayahIndex + 3) return url;

    final reciter = segments[ayahIndex + 1];
    final ayahNumber = segments[ayahIndex + 2];
    if (int.tryParse(ayahNumber) == null) return url;

    return 'https://cdn.islamic.network/quran/audio/128/$reciter/$ayahNumber.mp3';
  }

  /// Mishary Alafasy's recitation of the ayah numbered [globalAyah] (1..6236)
  /// through the whole Qur'an: the same files the online surahs use.
  static String recitationUrl(int globalAyah) =>
      'https://cdn.islamic.network/quran/audio/128/ar.alafasy/$globalAyah.mp3';

  final int number;
  final String arabic;
  final String latin;
  final String translation;

  /// English translation; empty for caches made before it was stored.
  final String translationEn;
  final String audioUrl;

  String localizedTranslation({required bool isEnglish}) =>
      isEnglish && translationEn.isNotEmpty ? translationEn : translation;

  Map<String, dynamic> toJson() {
    return {
      'number': number,
      'arabic': arabic,
      'latin': latin,
      'translation': translation,
      'translationEn': translationEn,
      'audioUrl': audioUrl,
    };
  }
}
