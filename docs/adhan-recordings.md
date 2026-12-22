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
| Changes | Silence at both ends cut, rumble below 70 Hz removed, hiss reduced, loudness raised from -29 to -14.5 LUFS (that of the recording used for the other prayers until 1.3.0) |
| SHA-256 of the source | `18b43fca35558ed05de0cbf8fcf468fd606e17cacb688bfed065e45787f56378` |
| Size in the app | 792433 bytes |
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

| | |
|---|---|
| Voice | Ahmed Khalaf, own recording |
| Source | [github.com/nandxorandor/Athan](https://github.com/nandxorandor/Athan), `app/src/main/assets/athan/developer/Developer_Athan-2.mp3` at commit `ad2bf17` |
| Licence | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), as for Fajr |
| Changes | First complete adhan of the file only (0:00.9 to 1:28.2; a second one follows that is cut off), hiss reduced, loudness raised to -15 LUFS, that of the recording for Fajr |
| SHA-256 of the source | `0fb1127d6fea0d8552999c10798fd19624c0815128d49e420f650ef5bdd79acb` |
| Size in the app | 699072 bytes |
| SHA-256 in the app | `bcc797d0777c720ebb12182400e0ff2b9aad6de3489392d6aa424e82e9a6ad06` |

Files: `android/app/src/main/res/raw/adhan.mp3`, the same file as
`ios/Runner/adhan.mp3`, and its first 28.1 seconds, up to a pause, as
`ios/Runner/adhan_short.caf` for the iPhone notification.

Every line of the adhan was found by the speech recogniser, in order and the
right number of times, and the line for Fajr was not.

Chosen by the owner by ear on 2026-12-23 out of three recordings.

## No longer in the app

Until 1.3.0 every prayer used a recording from islamcan.com (SHA-256
`bf443115a1c50d56176f29569cf210fbce018dd34f4e7c2f48f46340e4632f75`). It was
taken out because that site says nothing about using its audio.
