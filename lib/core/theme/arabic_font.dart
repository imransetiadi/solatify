/// Amiri Quran, bundled so Arabic looks the same on every phone and works
/// offline. System Arabic fonts differ, and many place Qur'an marks wrongly.
///
/// It has one weight: do not ask for bold, the engine would fake it.
///
/// Give each text in it `locale: const Locale('ar')`. The font has other forms
/// for Malay, and the engine counts Indonesian as Malay: an Arabic comma then
/// looks like a small meem. Screen readers also choose their voice by it.
const String arabicFontFamily = 'AmiriQuran';

/// For ordinary text: the phone's own font, then Amiri for the Arabic in it,
/// such as surah names in a list.
///
/// 'sans-serif' has to come first. Android before 12 has no family called
/// Roboto, so the engine goes straight to this list, and Amiri also has Latin
/// letters: without it the whole interface is drawn in Amiri.
const List<String> interfaceFontFallback = ['sans-serif', arabicFontFamily];

/// Room to leave under the last line of Arabic in a box, for text drawn at
/// [fontSize] with a line height of 2: the marks below a letter with a tail,
/// as in the last word of the Basmalah, reach further down than the line.
double roomBelowArabic(double fontSize) => fontSize * 0.45;
