# Bundled Qur'an text (offline fallback)

- `tanzil_quran_uthmani.txt`: Tanzil Quran Text (Uthmani, v1.1), Tanzil Project,
  <https://tanzil.net>. License: Creative Commons Attribution 3.0. Included
  verbatim, with its notice, and must not be changed. The first verse of each
  surah (except 1 and 9) carries the Basmalah as Tanzil distributes it.
- `tanzil_translation_id_indonesian.txt`: Indonesian translation by the
  Indonesian Ministry of Religious Affairs (Kemenag), as distributed by
  Tanzil (`id.indonesian`, last update June 4, 2010). Tanzil provides its
  translations for non-commercial use; other use needs permission from the
  translator or publisher.
- `surah_index.json`: surah names, meanings, revelation place and verse counts,
  taken from the same API the app already uses online.
- The start of each juz (`lib/features/quran/domain/juz.dart`) and the verses
  of prostration (`lib/features/quran/domain/sajdah.dart`) come from Tanzil's Quran Metadata 1.0, Creative Commons Attribution 3.0.

Do not edit the two Tanzil files. Update them by downloading again from
tanzil.net and checking `test/bundled_quran_test.dart`.
