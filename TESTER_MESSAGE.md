# Solatify Tester Message Template

Template ini bisa di-copy ke WhatsApp, Telegram, atau chat internal untuk membagikan APK ke tester.

## Versi Singkat

```text
Assalamu'alaikum 👋

Aku lagi testing Solatify 1.12.1. Kalau berkenan, tolong bantu coba APK ini ya.

Download APK:
https://github.com/imransetiadi/solatify/releases/tag/v1.12.1

Pilih file: solatify-1.12.1.apk
Kalau punya versi 1.0.0 (rc5 atau lebih lama), uninstall dulu ya (datanya ikut terhapus). Dari 1.4.0 ke atas bisa langsung dipasang.

Yang dicek cepat:
1. App bisa dibuka tanpa crash
2. Lokasi dan jadwal salat muncul benar
3. Countdown salat jalan
4. Test notification di Settings muncul
5. Qibla/kompas jalan, juga saat HP dipegang tegak, atau fallback aman
6. Masjid terdekat muncul cepat dan urut dari yang terdekat
7. Jadwal salat Kemenag sama dengan jadwal resmi Kemenag di kotamu (selisih paling banyak 1 menit)
8. Android widget tampil di home screen

Kalau ada bug, kirim:
- Info dari Pengaturan > Versi (paling bawah, ketuk untuk menyalin)
- Fitur yang bermasalah
- Langkah reproduksi
- Screenshot/video kalau ada

Makasih banyak 🙏
```

## Versi Lengkap

```text
Assalamu'alaikum 👋

Aku lagi testing Solatify 1.12.1 sebelum rilis lebih luas. Untuk sekarang belum lewat Play Store, jadi install manual dari APK GitHub Release.

Download:
https://github.com/imransetiadi/solatify/releases/tag/v1.12.1

File yang di-download:
solatify-1.12.1.apk

Sudah pasang versi sebelumnya (rc5 atau lebih lama)? Uninstall dulu ya, baru install yang ini. Data di versi lama ikut terhapus. Ini cuma sekali, versi berikutnya bisa langsung dipasang di atasnya.

Cara install:
1. Buka link dari HP Android
2. Download solatify-1.12.1.apk
3. Kalau Android minta izin install dari browser/file manager, izinkan dulu
4. Install APK
5. Buka Solatify dari launcher
6. Izinkan lokasi dan notifikasi kalau diminta

Checklist yang perlu dites:
- App bisa dibuka tanpa crash
- Home menampilkan lokasi, jadwal salat, dan countdown
- Halaman jadwal salat tampil normal
- Settings > test notification berhasil muncul
- Toggle adzan/reminder bisa diubah dan tersimpan setelah app restart
- Qibla/kompas bergerak saat HP diputar dan tetap benar saat HP dipegang tegak, atau fallback tampil aman
- Quran/konten islami bisa dibuka tanpa crash
- Tracker bisa dicentang
- Masjid terdekat muncul dalam beberapa detik, urut dari yang terdekat, tanpa tempat ibadah lain
- Android widget bisa ditambahkan ke home screen dan menampilkan waktu salat

Format laporan bug:
Device:
Android version:
Solatify version: 1.12.1 (20)
Fitur yang dites:
Langkah reproduksi:
Hasil yang terjadi:
Hasil yang diharapkan:
Screenshot/video:
Catatan tambahan:

Contoh:
Device: Redmi Note 13
Android version: Android 14
Solatify version: 1.12.1 (20)
Fitur yang dites: Settings > Test notification
Langkah reproduksi: Tap Settings, lalu tap Test Notification
Hasil yang terjadi: Notifikasi tidak muncul
Hasil yang diharapkan: Notifikasi test Solatify muncul
Screenshot/video: terlampir
Catatan tambahan: Izin notifikasi sudah aktif

Makasih banyak sudah bantu test 🙏
```

## Link Pendukung

- Release: https://github.com/imransetiadi/solatify/releases/tag/v1.12.1
- Panduan tester lengkap: `RELEASE_TESTING.md`
