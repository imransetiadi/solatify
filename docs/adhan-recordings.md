# Adhan recordings

Every adhan recording in the app, where it comes from, its licence and what was
changed. The same credit is in the app under Settings, "Adhan recordings"
(`adhan_recordings_screen.dart`). Change both when a recording changes.

## Fajr

| | |
|---|---|
| Voice | Ahmed Khalaf, own recording |
| Source | [github.com/nandxorandor/Athan](https://github.com/nandxorandor/Athan), `app/src/main/assets/athan/fajr/Developer_Athan-3_Fajr.mp3` at commit `ad2bf17` |
| Licence | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), stated in `LICENSE` and `README.md` of that repository (read 2026-12-23). Its other adhan files are not free to use: they belong to IslamWeb |
| Changes | Silence at both ends cut, rumble below 70 Hz removed, hiss reduced, loudness raised from -29 to -14.5 LUFS (that of the other recording) |
| SHA-256 of the source | `18b43fca35558ed05de0cbf8fcf468fd606e17cacb688bfed065e45787f56378` |
| SHA-256 in the app | `001d59094ae56981de4c87d052cde2f60273af96c4713a0c89c05d382de72ca8` |

Files: `android/app/src/main/res/raw/adhan_fajr.mp3`, the same file as
`ios/Runner/adhan_fajr.mp3`, and its first 28.9 seconds as
`ios/Runner/adhan_fajr_short.caf` for the iPhone notification (at most 30
seconds).

The 14 lines were checked with a speech recogniser (faster-whisper): "as-salatu
khayrun minan-nawm" comes twice, at 1:14 and 1:19, after "hayya 'alal-falah".

Made with:

```sh
ffmpeg -ss 0.45 -to 99.4 -i Developer_Athan-3_Fajr.mp3 \
  -af "highpass=f=70,volume=14dB,afftdn=nr=12:nf=-30" step1.wav
# then loudnorm in two passes (I=-14.5, TP=-1.5) and a fade of 0.4 s at the end
```

Fajr must never use the other recording and the other prayers must never use
this one: only the adhan for Fajr has this line.

## The other prayers

`android/app/src/main/res/raw/adhan.mp3`, the same file as
`ios/Runner/adhan.mp3`, and its opening as `ios/Runner/adhan_short.caf`.
Source: islamcan.com, in the app since June 2026 (`4eeee28`).
SHA-256 `bf443115a1c50d56176f29569cf210fbce018dd34f4e7c2f48f46340e4632f75`.
