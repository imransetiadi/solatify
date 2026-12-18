# Offline behaviour audit

Audited 2026-12-18 from the source (not on devices). "Works offline" means
no network is needed once the app is installed.

| Feature | Offline? | Basis |
|---|---|---|
| Prayer times, countdown, Qibla bearing | Yes | Calculated on device with `adhan`; no network call in `prayer_calculation_service.dart` |
| Adhan notifications | Yes | Scheduled locally; adhan audio ships in `android/app/src/main/res/raw/adhan.mp3` |
| Hijri calendar, dhikr, duas, asmaul husna, tips, prayer guide | Yes | Local data sources |
| Qibla compass | Yes | Device sensor |
| Qur'an text | Only after first read | Fetched per surah from `https://quran-api-id.vercel.app` and cached in Hive (`quran_repository.dart`). A surah never opened online cannot be read offline |
| Qur'an audio | No | Streamed with `just_audio` |
| Nearby mosques | Last result only | Overpass API; cached results reused near the same place (`mosque_local_data_source.dart`) |
| City search / geocoding | No | Network |

## Findings

1. **The Qur'an depends on one third-party host** and on prior online reads.
   Users with little or no connectivity (travel, rural areas, expensive data)
   cannot read an unopened surah, and if that host goes away the Qur'an
   feature breaks for everyone who has not cached it.
2. The failure is handled (typed `offline` / `timeout` errors, stale cache
   served when available), so this is a coverage gap, not a crash.

## Suggested next steps (need owner decisions)

- Offer "Download all for offline" for the Qur'an text, or bundle it. This
  needs a **sourced, licensed Arabic text and translation** (for example a
  Tanzil edition with its attribution terms, and the translation the Indonesian
  Ministry of Religious Affairs publishes). Choosing the source and verifying
  the text is a religious-content decision for the owner; it is not made here.
- Decide whether audio should be downloadable per surah (storage cost, reciter
  licence).
