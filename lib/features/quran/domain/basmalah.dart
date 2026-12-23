/// Whether surah [number] opens with a basmalah that is not one of its verses.
/// In Al-Fatihah it is verse 1, and At-Tawbah has none.
bool opensWithBasmalah(int number) => number != 1 && number != 9;
