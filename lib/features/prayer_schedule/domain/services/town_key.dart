import 'package:solatify/core/utils/search_text.dart';

/// Latin letters with their marks, by the letters they are typed as. On a
/// phone "Köln" is often typed as "koln" and "Şanlıurfa" as "sanliurfa".
const _letters = {
  'a': 'àáâãäåāăąəǝạảấầẩậắằẵặẫ',
  'ae': 'æ',
  'c': 'çćĉċč',
  'd': 'ðďđḍḏḑ',
  'e': 'èéêëēĕėęěẽếềểễệẹẻ',
  'g': 'ĝğġģ',
  'h': 'ĥħḥḩẖ',
  'i': 'ìíîïĩīĭįıḯỉị',
  'j': 'ĵ',
  'k': 'ķḳḵ',
  'l': 'ĺļľł',
  'n': 'ñńņňŋṅ',
  'o': 'òóôõöøōŏőơọỏốồổỗộớờởỡợ',
  'oe': 'œ',
  'r': 'ŕŗřṟ',
  's': 'śŝşšſșṣ',
  'ss': 'ß',
  't': 'ţťŧțṭṯ',
  'th': 'þ',
  'u': 'ùúûüũūŭůűųưụủứừửữự',
  'w': 'ŵ',
  'y': 'ýÿŷỳỷỹỵ',
  'z': 'źżžẕ',
};

final Map<String, String> _plain = {
  for (final MapEntry(key: plain, value: marked) in _letters.entries)
    for (final letter in marked.split('')) letter: plain,
};
final _marked = RegExp('[${_letters.values.join()}]');
final _combiningMarks = RegExp('[\u0300-\u036f]');

/// The name of a place as it is compared: small letters, no marks, and one
/// space where there was a hyphen or anything else.
String townKey(String name) => SearchText.words(
  name
      .toLowerCase()
      .replaceAll(_combiningMarks, '')
      .replaceAllMapped(_marked, (match) => _plain[match[0]]!),
).join(' ');
