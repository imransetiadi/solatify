/// Amiri Quran, bundled so Arabic looks the same on every phone and works
/// offline. System Arabic fonts differ, and many place Qur'an marks wrongly.
///
/// It has one weight: do not ask for bold, the engine would fake it.
const String arabicFontFamily = 'AmiriQuran';

/// For ordinary text: the phone's own font, then Amiri for the Arabic in it,
/// such as surah names in a list.
///
/// 'sans-serif' has to come first. Android before 12 has no family called
/// Roboto, so the engine goes straight to this list, and Amiri also has Latin
/// letters: without it the whole interface is drawn in Amiri.
const List<String> interfaceFontFallback = ['sans-serif', arabicFontFamily];
