# Solatify

<p align="center">
  <img src="assets/images/solatify_logo.svg" width="120" alt="Solatify Logo">
</p>
<p align="center">
  <b>Pendamping Ibadah Harian Muslim yang modern, presisi, ringan, dan responsif.</b>
</p>
<p align="center">
  <a href="https://solatify.my.id">solatify.my.id</a> ·
  <a href="docs/releases/v1.12.1.md">Yang baru di 1.12.1</a> ·
  <a href="https://github.com/imransetiadi/solatify/releases">Semua rilis</a>
</p>
<p align="center">
  <img src="solatify-website/public/screenshots/id/home-light.jpg" width="190" alt="Beranda dengan sisa waktu menuju Dzuhur dan jadwal salat hari itu">
  <img src="solatify-website/public/screenshots/id/reader.jpg" width="190" alt="Surah Al-Ikhlas dengan teks Arab, terjemahan, dan murotal">
  <img src="solatify-website/public/screenshots/id/qibla.jpg" width="190" alt="Kompas kiblat yang menghadap Ka'bah">
  <img src="solatify-website/public/screenshots/id/tracker.jpg" width="190" alt="Tracker salat dengan kalender 14 hari terakhir, tema gelap">
</p>

---

**Solatify** adalah aplikasi Flutter untuk ibadah harian: jadwal salat, adzan otomatis, Al-Qur'an dengan murotal, kiblat, masjid terdekat, doa dan dzikir, kalender Hijriah, tracker ibadah, dan widget layar utama. Berbahasa Indonesia dan Inggris, tanpa akun, iklan, atau pelacak. Hampir semuanya berjalan tanpa internet.

*Solatify is a free, open source prayer app for Android in Indonesian and English: prayer times with 19 calculation methods, automatic adhan, the whole Qur'an offline with recitation, qibla, duas and dhikr, a prayer tracker, and a home screen widget. No accounts, ads, or trackers. More in English at [solatify.my.id](https://solatify.my.id).*

## 📥 Unduh

| Platform | Status |
|---|---|
| Android 7 ke atas | [Unduh APK 1.12.1](https://github.com/imransetiadi/solatify/releases/download/v1.12.1/solatify-1.12.1.apk) · [catatan rilis dan checksum](docs/releases/v1.12.1.md) |
| iOS | Menyusul |

> **Sebelum memasang:** masih punya versi uji `1.0.0` (rc5 atau sebelumnya)? Hapus dulu, karena versi itu ditandatangani dengan kunci lain. Datanya ikut terhapus. Di atas 1.4.0 atau yang lebih baru, 1.12.1 bisa langsung dipasang dan data tetap ada. Cara memasang ada di [RELEASE_TESTING.md](RELEASE_TESTING.md).

Catatan tiap versi: [1.12.1](docs/releases/v1.12.1.md) · [1.11.0](docs/releases/v1.11.0.md) · [1.10.0](docs/releases/v1.10.0.md) · [1.9.0](docs/releases/v1.9.0.md) · [1.8.0](docs/releases/v1.8.0.md) · [1.7.0](docs/releases/v1.7.0.md) · [1.6.0](docs/releases/v1.6.0.md) · [1.5.0](docs/releases/v1.5.0.md) · [1.4.0](docs/releases/v1.4.0.md)

## ✨ Fitur Utama

- 🕋 **Jadwal salat**: 19 metode, antara lain Kemenag, JAKIM, MUIS, Diyanet, Umm al-Qura, Muslim World League, dan ISNA, dengan saran metode menurut negara, jadwal satu kota lain di samping kotamu, Ashar mazhab Hanafi, dan aturan untuk lintang tinggi. Metode Kemenag sudah termasuk ihtiyat resmi. Setiap waktu bisa digeser beberapa menit untuk menyamakan dengan masjid setempat ([aturannya](docs/prayer-time-corrections.md)). Tersedia waktu terbit, sepertiga malam terakhir, dan jadwal sebulan yang bisa dibagikan.
- 🌍 **Tempat di seluruh dunia**: 66.709 kota dan kecamatan bisa dicari tanpa internet, atau pakai GPS. Saat HP berpindah zona waktu, misalnya ketika umrah, Beranda menawarkan untuk mengganti lokasi, dan jadwal tidak pernah berubah sendiri.
- 🔔 **Adzan otomatis**: dijadwalkan di HP **30 hari ke depan** di Android, dan berbunyi dengan layar mati, tanpa internet, dan setelah HP dinyalakan ulang. Subuh punya rekaman sendiri. Adzan bergantian dengan alarm jam, diam selama telepon, dan Beranda memberi tahu bila ada pengaturan HP yang menahannya. Tiap waktu salat bisa dimatikan sendiri, dengan pilihan adzan, bunyi pendek, atau senyap.
- ⏰ **Pengingat lain**: 5, 10, atau 15 menit sebelum salat, sebelum waktu salat habis bila salatnya belum dicentang, sahur selama Ramadan (di Android bisa berdering seperti alarm), sepertiga malam terakhir, puasa Senin dan Kamis, Arafah, Tasua, Asyura, dan Ayyamul Bidh, Surah Al-Kahf, target khatam, serta dzikir pagi dan petang.
- 📖 **Al-Qur'an tanpa internet**: teks Arab Tanzil dan terjemahan Kemenag ada di dalam aplikasi. Cari surah, isi ayat, atau nomor seperti "2:255", buka per juz, tandai ayat, lihat tanda sajdah, dan buat target khatam.
- 🎧 **Murotal** Mishary Rashid Alafasy per ayat atau satu surah, juga di latar belakang dan saat layar mati. Bisa mengulang beberapa ayat untuk hafalan, berhenti dengan timer tidur, lanjut ke surah berikutnya, dan disimpan di HP. Murotal berhenti sejenak saat adzan, lalu lanjut di ayat yang sama.
- 🌙 **Ramadan dan kalender Hijriah**: hitung mundur sahur dan berbuka di Beranda, catatan puasa dan qada, serta hari besar Islam menurut Umm al-Qura atau kalender resmi Indonesia, Malaysia, dan Singapura. Tanggalnya juga bisa digeser bila penetapannya berbeda.
- 📈 **Tracker ibadah**: salat bisa dicentang langsung di Beranda atau dari tombol "Sudah salat" di notifikasi adzan. Ada kalender ke bulan mana pun, streak, utang salat, hari haid dan nifas yang tidak dihitung terlewat, dan kebiasaan buatan sendiri.
- 🤲 **Doa, dzikir, dan tuntunan salat**: dzikir pagi, petang, dan usai salat, penghitung dengan sasaran sendiri, doa harian dengan sumbernya, Asmaul Husna, tips islami, dan urutan salat dengan bacaan Arab, latin, dan arti.
- 🧭 **Kiblat**: kompas yang mengacu ke utara sejati di Android, dengan petunjuk kalibrasi. Di HP tanpa kompas, kiblat bisa dicari dengan bantuan matahari.
- 🕌 **Masjid terdekat**: dalam 5 km dari data OpenStreetMap lewat [Photon](https://photon.komoot.io), dengan Overpass sebagai cadangan, lengkap dengan alamat dan rute di aplikasi peta. Hasil terakhir tetap ada saat offline.
- 📱 **Widget layar utama** dengan salat berikutnya dan hitung mundurnya. Widget Android juga memuat semua waktu salat.
- 🔒 **Data tetap di HP**: Pengaturan menjelaskan data apa yang keluar dari HP, kapan, dan ke mana. Cadangan disimpan dalam satu file, dan HP baru bisa memulihkannya di langkah pertama.
- 🎨 **Mudah dibaca**: tema terang dan gelap, tulisan Arab yang bisa diperbesar, dukungan teks besar dan pembaca layar, serta tata letak untuk HP dan tablet.

## 🛠 Arsitektur & Teknologi

- **Flutter + Dart** untuk aplikasi lintas platform Android dan iOS.
- **Riverpod** untuk state management yang eksplisit dan testable.
- **Photon** (OpenStreetMap) untuk pencarian masjid terdekat, dengan Overpass sebagai cadangan.
- **Teks Al-Qur'an** dari [Tanzil](https://tanzil.net) dan **daftar kota** dari [GeoNames](https://www.geonames.org) (CC BY 4.0), keduanya disertakan di dalam aplikasi. Sumber rekaman adzan ada di [docs/adhan-recordings.md](docs/adhan-recordings.md).
- **Hive** untuk cache lokal jadwal, pengaturan, tracker, data Al-Qur'an, dan hasil pencarian masjid. Box data pengguna dicadangkan, bukan dihapus, bila gagal dibuka.
- **GoRouter** untuk navigasi deklaratif, dengan konstanta rute di `AppRoutes`.
- **Clean Architecture** per fitur: `data`, `domain`, dan `presentation`.
- **Notification domain planner** memisahkan perencanaan jadwal adzan/reminder dari provider UI agar flow notifikasi lebih testable.
- **flutter_local_notifications** dan alarm native Android untuk notifikasi salat dan adzan.
- **just_audio + just_audio_background** untuk murotal di latar belakang dengan kontrol media sistem.
- **`packages/adhan` dan `packages/audio_service`** adalah salinan paket aslinya dengan perbaikan yang dijelaskan di `README_SOLATIFY.md` masing-masing.
- **hijri** untuk konversi tanggal Hijriah (Umm al-Qura).
- **Kanal native** (`solatify/compass`, widget, pengaturan) di `AppDelegate` dan `MainActivity` untuk kompas, widget layar utama, dan izin.

## ⚡ Performa & Responsiveness

- Konfigurasi performa terpusat di `lib/core/performance/performance_tuning.dart`.
- Budget cold start, warm resume, frame build/raster, dan aset dijaga lewat test agar baseline tidak drift diam-diam.
- Countdown waktu salat memakai tick 1 detik tanpa inisialisasi database zona waktu per detik, dan hanya berjalan saat layar Beranda tampil.
- Widget layar utama menerima jadwal sekali saat berubah, bukan teks hitung mundur setiap detik; hitung mundurnya dijalankan oleh sistem.
- Cache detail surah dibuka saat pertama dibutuhkan, bukan saat startup.
- Scheduler notifikasi memakai sync plan sehingga hanya membatalkan/menjadwalkan ulang alarm yang berubah; sync penuh saat start, resume, dan perubahan pengaturan.
- List panjang memakai builder/lazy rendering pada fitur konten utama.
- Empty, loading, error, dan permission states memakai pola visual `SolatifyStateView`.
- Layar konten/detail memakai `SolatifyScreenScaffold` untuk AppBar, background islami, responsive center, dan padding yang konsisten.

## 🔔 Catatan Notifikasi

Notifikasi salat mendukung kontrol granular di Settings:

- Toggle per waktu salat untuk mengaktifkan hanya Subuh, Magrib, atau kombinasi lain. Waktu salat yang dimatikan langsung dibatalkan dari jadwal sistem.
- Pengingat 5, 10, atau 15 menit sebelum waktu salat, dan pengingat lain seperti sahur dan sepertiga malam terakhir.
- Suara adzan, beep pendek, atau senyap.
- Verifikasi izin setelah kembali dari Settings dan reschedule otomatis saat izin berubah.
- Pusat Kesehatan Notifikasi di Settings untuk cek izin, pending schedule, riwayat terakhir, kirim test notifikasi, dan reschedule manual.

Untuk Android, notifikasi salat memakai channel "Waktu salat dengan adzan" (`prayer_times_adhan_channel`), "Waktu salat dan pengingat dengan bunyi singkat" (`prayer_times_beep_channel`), dan "Waktu salat tanpa suara" (`prayer_times_silent_channel`) dengan alarm native. Nama channel mengikuti bahasa aplikasi. Untuk mencobanya:

1. Install build terbaru dan buka aplikasi minimal sekali.
2. Berikan izin notifikasi (`POST_NOTIFICATIONS`) pada Android 13+.
3. Izin alarm tepat waktu menyala sendiri saat aplikasi dipasang (Android 13+: `USE_EXACT_ALARM`, Android 12: `SCHEDULE_EXACT_ALARM`). Bila izin notifikasi atau alarm dimatikan di pengaturan HP, Beranda menampilkan peringatan dengan tombol untuk memperbaikinya.
4. Pastikan channel notifikasi yang dipilih aktif di system notification settings.
5. Tunggu waktu salat berikutnya untuk memverifikasi notifikasi real prayer-time.

## ✅ QA & Kesiapan Build

Status versi `1.12.1`:

- `flutter analyze` tanpa error dan peringatan, dan 2.470 tes otomatis lulus.
- APK dan AAB ditandatangani dengan kunci rilis. APK-nya dicoba di emulator Android 14 (pemasangan baru) dan Android 11 (pembaruan dari 1.11.0), termasuk adzan pada menitnya dengan layar mati. Sebelumnya, perubahannya dicoba satu per satu di emulator Android 7.0 sampai 16.
- Jadwal salat dibandingkan dengan jadwal resmi: Kemenag, 121 dari 140 waktu sama persis dan sisanya selisih 1 menit ([detail](docs/prayer-time-corrections.md)); MUIS, setiap hari di tahun 2026 dengan selisih paling banyak 2 menit; JAKIM dan Diyanet, paling banyak 3 menit di kota yang diuji, kecuali Svalbard sampai 8 menit ([tesnya](test/official_timetables_test.dart), [Diyanet di Eropa](test/diyanet_north_timetable_test.dart)).

Belum dicoba di HP sungguhan: mendengar adzannya lewat speaker, penghemat baterai bawaan merek HP, telepon dan Bluetooth sungguhan, serta GPS dan kompas. Versi ini juga belum dibangun untuk iPhone. Dokumen QA lain ada di `docs/qa/`, dan catatan pengembangan di `docs/DEVELOPMENT_NOTES.md`.

## 💻 Memulai

1. **Clone repository**
   ```bash
   git clone https://github.com/imransetiadi/solatify.git
   cd solatify
   ```

2. **Install dependensi**
   ```bash
   flutter pub get
   ```

3. **Jalankan aplikasi**
   ```bash
   flutter run
   ```

## 🧪 Testing & Build

```bash
flutter test --no-pub          # unit dan widget test
flutter analyze --no-pub       # static analysis
flutter build apk --release    # APK Android
flutter build appbundle --release
flutter build ios --release    # butuh signing Apple Developer
```

Build release Android memakai `android/key.properties` bila tersedia; tanpa file itu Gradle memakai debug key dan menampilkan peringatan. Panduan lengkap ada di [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).

## 🌐 Website

Landing page ada di folder [`solatify-website/`](solatify-website/) (Next.js) dan tayang di [solatify.my.id](https://solatify.my.id). Setiap push ke `main` otomatis di-deploy oleh Vercel. Versi yang dijelaskan dan tombol unduhnya diatur lewat `release` di [`src/lib/content.ts`](solatify-website/src/lib/content.ts).

## 📜 Lisensi

MIT
