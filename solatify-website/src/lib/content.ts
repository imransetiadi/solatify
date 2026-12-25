export type { Locale } from "@/lib/languages";

/**
 * The version this page describes. The download opens when `published` is
 * true: set it only once the APK is attached to the release on GitHub and its
 * checksum is the one in docs/releases. From then on the app, too, tells whoever
 * checks for a newer version about it (src/app/version.json).
 */
export const release: { version: string; published: boolean } = {
  version: "1.12.2",
  published: true
};

const repository = "https://github.com/imransetiadi/solatify";

export const links = {
  apk: `${repository}/releases/download/v${release.version}/solatify-${release.version}.apk`,
  notes: `${repository}/blob/main/docs/releases/v${release.version}.md`,
  source: repository
};

export const localizedContent = {
  en: {
    meta: {
      title: "Solatify: prayer times, adhan, and Qur’an for Android",
      description:
        "Prayer times, the adhan, the whole Qur’an offline, the qibla, and a prayer tracker for Android. In Indonesian and English, free, with no account and no ads.",
      shareTitle: "Solatify: your daily prayer companion"
    },
    labels: {
      home: "Solatify, to the top of the page",
      navigation: "Sections of this page",
      language: "Language",
      theme: { toggle: "Switch between light and dark", light: "Light", dark: "Dark" }
    },
    nav: {
      howItWorks: "How it works",
      features: "Features",
      preview: "Preview",
      download: "Download",
      faq: "FAQ"
    },
    store: {
      installLabel: "Get Solatify",
      label: "Android",
      ready: "Download the APK",
      soon: `Version ${release.version} coming soon`,
      preview: "See the app"
    },
    hero: {
      badge: "Your daily prayer companion",
      title: ["Every prayer on time.", "The whole Qur’an offline."],
      copy: "Prayer times, the adhan, the Qur’an with recitation, the qibla, and a worship tracker in one calm app. In Indonesian and English, with no account, no ads, and no trackers.",
      statsLabel: "Solatify in numbers",
      stats: [
        { value: "30 days", label: "of adhan planned ahead" },
        { value: "114 surahs", label: "without internet" },
        { value: "66,000 places", label: "without internet" }
      ],
      proof: "In our tests, at most 3 minutes from the official timetables of Kemenag, MUIS, JAKIM, and Diyanet, except on Svalbard."
    },
    preview: {
      label: "Solatify on an Android phone",
      title: "Light by day. Dark by night.",
      copy: "Follows the theme of your phone, or the one you choose.",
      lightAlt: "Solatify home screen in the light theme, with the time left until Dhuhr",
      darkAlt: "Solatify home screen in the dark theme, with the time left until Dhuhr"
    },
    howItWorks: {
      eyebrow: "How it works",
      title: "Ready in about a minute.",
      copy: "Three choices, and the first adhan is planned.",
      steps: [
        { number: "01", title: "Choose your place", description: "Use GPS, or pick one of 66,000 towns and districts around the world. Both work without internet." },
        { number: "02", title: "Check the times", description: "Solatify suggests a method for your country. You can move each prayer by a few minutes to match your mosque." },
        { number: "03", title: "Turn on reminders", description: "Choose the adhan, a short beep, or a silent notification, and an extra reminder 5, 10, or 15 minutes before." }
      ]
    },
    featuresSection: {
      eyebrow: "Features",
      title: "Everything essential. Nothing noisy."
    },
    features: [
      {
        icon: "🕌",
        title: "Prayer times for where you are",
        description:
          "19 methods, from Kemenag and JAKIM to Diyanet and Umm al Qura, Hanafi Asr, rules for the short summer nights of the far north, and the times of one more city beside yours."
      },
      {
        icon: "🔔",
        title: "Adhan that keeps coming",
        description:
          "Planned 30 days ahead, also after the phone restarts. Fajr has its own recording with “prayer is better than sleep”."
      },
      {
        icon: "📖",
        title: "The whole Qur’an offline",
        description:
          "Arabic text from Tanzil and the Kemenag translation in Indonesian. Search inside verses, browse by juz, save verses, and plan your khatam."
      },
      {
        icon: "🎧",
        title: "Recitation for listening and hifz",
        description:
          "Mishary Alafasy, verse by verse or whole surahs, also with the screen off. Repeat a passage, set a sleep timer, or keep a surah on the phone."
      },
      {
        icon: "🌙",
        title: "Ramadan and the Hijri calendar",
        description:
          "Countdown to suhoor and iftar, a suhoor reminder, a log of fasts to make up, and the coming Islamic days by the Umm al Qura calendar or the official one of Indonesia, Malaysia, or Singapore."
      },
      {
        icon: "✅",
        title: "Prayer tracker and widget",
        description:
          "Tick a prayer on Home, or tap “Already prayed” in the adhan notification. Streak, calendar, missed prayers, and a widget with all prayer times."
      },
      {
        icon: "🤲",
        title: "Duas and dhikr with sources",
        description:
          "Morning, evening, and after prayer, a counter for 33, 99, 100, or your own number, daily duas, Asmaul Husna, and a prayer guide."
      },
      {
        icon: "🧭",
        title: "Qibla from true north",
        description:
          "A compass that corrects for magnetic north and tells you when to calibrate. No compass in your phone? Find the qibla by the sun."
      },
      {
        icon: "📍",
        title: "Nearby mosques",
        description:
          "Mosques within 5 km from OpenStreetMap, nearest first, with the address and a route in your maps app."
      }
    ],
    notifications: {
      eyebrow: "Adhan",
      title: "The adhan sounds, even when the app is closed.",
      copy:
        "At prayer time Android plays the full adhan once, with the screen off and without internet. It waits its turn when your alarm clock rings and stays silent during a call.",
      points: [
        "Home tells you when notifications are off or your phone holds the adhan back, with a button to fix it.",
        "Turn each prayer on or off by itself. Reminders use a short sound, so they never sound like the adhan.",
        "More reminders if you want them: before the time of a prayer you have not ticked ends, suhoor, which can ring like an alarm on Android, the last third of the night, the fasts of Monday, Thursday, Arafah, Ashura, and the white days, Surah Al Kahf, and dhikr."
      ],
      examplesLabel: "Examples of notifications",
      primaryTime: "Now",
      primaryTitle: "Dhuhr time",
      primaryCopy: "It is time for Dhuhr in Jakarta. Buttons: Stop adhan, Already prayed.",
      reminderLabel: "10 minutes before",
      reminderTitle: "Asr in 10 minutes",
      reminderCopy: "A short sound, so you can finish what you are doing and get ready."
    },
    mosqueSpotlight: {
      eyebrow: "Nearby mosques",
      title: "Find a mosque when you are away from home.",
      copy: "Solatify lists mosques within 5 km from OpenStreetMap, nearest first, with a button that opens the route in your maps app.",
      badge: "Example from central Jakarta",
      mosqueName: "Masjid Al-Falah",
      rows: [
        ["Distance", "319 m"],
        ["Address", "Jalan Dokter Kusuma Atmaja, Menteng"],
        ["Data", "OpenStreetMap"]
      ],
      points: ["Nearest first, within 5 km", "Address and route in one tap", "Your last results stay when you are offline"]
    },
    screenshotsSection: {
      eyebrow: "Preview",
      title: "Real screens from the app."
    },
    screenshots: [
      { name: "home-light", title: "Home", alt: "Home with the time left until Dhuhr and the prayer times of the day" },
      { name: "schedule", title: "Schedule", alt: "Prayer schedule of a day with sunrise and the last third of the night" },
      { name: "reader", title: "Qur’an and recitation", alt: "Surah Al Ikhlas with its Arabic text, translation, and recitation controls" },
      { name: "qibla", title: "Qibla", alt: "Qibla compass with the arrow pointing to the Kaaba" },
      { name: "khatam", title: "Khatam plan", alt: "List of the 30 juz with the progress of a khatam plan" },
      { name: "tracker", title: "Prayer tracker", alt: "Prayer tracker with a calendar of the last 14 days" },
      { name: "dhikr", title: "Dhikr counter", alt: "Dhikr counter at 21 of 33" },
      { name: "reminders", title: "Adhan settings", alt: "Settings for the adhan and reminders of each prayer" }
    ],
    useCasesSection: {
      eyebrow: "Every day",
      title: "At home, on the road, and in Ramadan.",
      copy: "The same app, with what you need at that moment within reach."
    },
    useCases: [
      {
        icon: "🕌",
        title: "At home",
        description: "See the next prayer, hear the adhan, mark the prayer, and carry on where you stopped reading."
      },
      {
        icon: "🧳",
        title: "On the road or on umrah",
        description: "When your phone moves to another time zone, Solatify offers to switch the place. Your times never change behind your back."
      },
      {
        icon: "🌙",
        title: "In Ramadan",
        description: "Home counts down to suhoor and iftar, and your khatam plan tells you which juz comes next."
      }
    ],
    why: {
      eyebrow: "Why Solatify",
      title: "Made for worship, not for your attention.",
      copy:
        "No feed, no ads, no account. Open it, see what you need, and go back to what matters."
    },
    advantages: [
      {
        title: "You stay in control",
        description: "Adhan, reminders, and each prayer are switched on or off by you. Nothing is forced."
      },
      {
        title: "Easy to read for everyone",
        description: "Large text, a dark theme, bigger Arabic script, and labels for screen readers."
      },
      {
        title: "Open source",
        description:
          "The code is on GitHub under the MIT license, together with the sources of the prayer times, texts, and recordings."
      }
    ],
    trust: {
      eyebrow: "Privacy",
      title: "Your worship stays on your phone.",
      copy: "Solatify has no accounts, ads, or trackers. The app itself lists what leaves the phone, when, and to whom, under Settings.",
      items: [
        { title: "Location for one purpose", description: "Prayer times and the qibla are worked out on the phone. For nearby mosques, a location rounded by up to about 80 m goes to an OpenStreetMap search service. Or pick your town by hand." },
        { title: "Records only you see", description: "Prayers, fasts, bookmarks, and settings are stored on your device and not sent to us." },
        { title: "A backup in your hands", description: "Save everything to one file, keep it where you like, and restore it on your next phone." }
      ]
    },
    cta: {
      eyebrow: "Get Solatify",
      title: "Bring Solatify to your phone.",
      ready: `Version ${release.version} for Android 7 and newer, free of charge. iPhone comes later.`,
      soon: `Version ${release.version} is finished and tested. The download opens here as soon as it is published on GitHub. iPhone comes later.`
    },
    faqSection: {
      eyebrow: "FAQ",
      title: "Questions and answers"
    },
    faqs: [
      {
        question: "How do I install Solatify on Android?",
        answer: release.published
          ? `Tap the download button on this page and allow installs from your browser when Android asks. Do you have a 1.0.0 test version? Uninstall it first, because it was signed with another key. This deletes its data. From 1.4.0 on you can install right over it and keep everything.`
          : `Version ${release.version} is not published yet. When it is, the download button on this page opens. Do you have a 1.0.0 test version? You will have to uninstall it first, because it was signed with another key, and its data cannot be moved.`
      },
      {
        question: "Does the adhan play when the app is closed?",
        answer:
          "Yes. The adhan is planned on your phone 30 days ahead and plays with the screen off, without internet, and after a restart. A day before the plan runs out you get a notification; opening the app plans the next 30 days. Some phones hold apps back to save battery. Solatify tells you when your phone restricts it."
      },
      {
        question: "Which calculation methods are there?",
        answer:
          "Kemenag, JAKIM, MUIS, Diyanet, Umm al Qura, Muslim World League, ISNA, Egypt, Karachi, Qatar, Kuwait, the Gulf Region, Tehran, Moonsighting Committee, and the official timetables of Algeria, Tunisia, Kazakhstan, Kyrgyzstan, and Uzbekistan. Asr can follow the Hanafi school, and there are rules for places far north or south."
      },
      {
        question: "How accurate are the prayer times?",
        answer:
          "We compared them with official timetables. Kemenag: 140 times in 7 cities, 121 of them the same minute and the rest one minute apart. MUIS: every day of 2026 within 2 minutes. JAKIM and Diyanet: within 3 minutes in the cities we tested, and up to 8 on Svalbard. If your mosque follows another time, you can move each prayer by a few minutes."
      },
      {
        question: "What works without internet?",
        answer:
          "Prayer times, the adhan, the qibla, the whole Qur’an with its Indonesian translation, dhikr, duas, the Hijri calendar, the tracker, and the choice of your town. You need internet for the mosque search and for recitation you have not saved on the phone."
      },
      {
        question: "Which languages does Solatify have?",
        answer:
          "Indonesian and English, throughout the app. The translation of the Qur’an is in Indonesian for now."
      },
      {
        question: "Can I listen to the Qur’an while I use other apps?",
        answer:
          "Yes. Recitation goes on in the background and with the screen off. It pauses for the adhan and then continues with the same verse."
      },
      {
        question: "Can I get a reminder before prayer?",
        answer:
          "Yes, 5, 10, or 15 minutes before. The reminder uses a short sound and says how many minutes are left."
      },
      {
        question: "Can I move my data to a new phone?",
        answer:
          "Yes. Save a backup file in Settings, then tap “Restore from a backup” on the first page of Solatify on the new phone. It holds your settings, bookmarks, and worship records."
      },
      {
        question: "Is there an iPhone version?",
        answer:
          "Not yet. Android comes first, and iPhone follows later."
      },
      {
        question: "What does Solatify cost?",
        answer:
          "Nothing. Solatify is free, without ads, and its code is open on GitHub."
      }
    ],
    footer: {
      source: "Source code",
      notes: `What is new in ${release.version}`,
      label: "More about Solatify"
    }
  },
  id: {
    meta: {
      title: "Solatify: jadwal salat, adzan, dan Al Qur’an untuk Android",
      description:
        "Jadwal salat, adzan otomatis, Al Qur’an lengkap tanpa internet, arah kiblat, dan tracker salat untuk Android. Berbahasa Indonesia dan Inggris, gratis, tanpa akun dan tanpa iklan.",
      shareTitle: "Solatify: teman ibadah harian"
    },
    labels: {
      home: "Solatify, ke awal halaman",
      navigation: "Bagian halaman ini",
      language: "Bahasa",
      theme: { toggle: "Ganti tema terang atau gelap", light: "Terang", dark: "Gelap" }
    },
    nav: {
      howItWorks: "Cara kerja",
      features: "Fitur",
      preview: "Tampilan",
      download: "Unduh",
      faq: "Tanya jawab"
    },
    store: {
      installLabel: "Dapatkan Solatify",
      label: "Android",
      ready: "Unduh APK",
      soon: `Versi ${release.version} segera terbit`,
      preview: "Lihat tampilannya"
    },
    hero: {
      badge: "Teman ibadah harian",
      title: ["Salat tepat waktu.", "Qur’an lengkap tanpa internet."],
      copy: "Jadwal salat, adzan, Al Qur’an dengan murotal, arah kiblat, dan tracker ibadah dalam satu aplikasi yang tenang. Berbahasa Indonesia dan Inggris, tanpa akun, tanpa iklan, dan tanpa pelacak.",
      statsLabel: "Solatify dalam angka",
      stats: [
        { value: "30 hari", label: "adzan terjadwal" },
        { value: "114 surah", label: "tanpa internet" },
        { value: "66.000 tempat", label: "tanpa internet" }
      ],
      proof: "Dalam pengujian kami, selisihnya paling banyak 3 menit dari jadwal resmi Kemenag, MUIS, JAKIM, dan Diyanet, kecuali di Svalbard."
    },
    preview: {
      label: "Solatify di HP Android",
      title: "Terang di siang hari. Gelap di malam hari.",
      copy: "Mengikuti tema HP, atau tema pilihanmu.",
      lightAlt: "Beranda Solatify dengan tema terang dan sisa waktu menuju Dzuhur",
      darkAlt: "Beranda Solatify dengan tema gelap dan sisa waktu menuju Dzuhur"
    },
    howItWorks: {
      eyebrow: "Cara kerja",
      title: "Siap dipakai dalam sekitar satu menit.",
      copy: "Tiga pilihan, lalu adzan pertama sudah terjadwal.",
      steps: [
        { number: "01", title: "Pilih tempatmu", description: "Pakai GPS, atau pilih satu dari 66.000 kota dan kecamatan di seluruh dunia. Keduanya bisa tanpa internet." },
        { number: "02", title: "Periksa jadwalnya", description: "Solatify menyarankan metode untuk negaramu. Setiap waktu salat bisa digeser beberapa menit agar sama dengan masjidmu." },
        { number: "03", title: "Nyalakan pengingat", description: "Pilih adzan, bunyi pendek, atau notifikasi senyap, dan pengingat tambahan 5, 10, atau 15 menit sebelumnya." }
      ]
    },
    featuresSection: {
      eyebrow: "Fitur",
      title: "Yang penting saja. Tanpa ramai."
    },
    features: [
      {
        icon: "🕌",
        title: "Jadwal salat sesuai tempatmu",
        description:
          "19 metode, dari Kemenag dan JAKIM sampai Diyanet dan Umm al Qura, Ashar mazhab Hanafi, aturan untuk malam musim panas di lintang tinggi, dan jadwal satu kota lain di samping kotamu."
      },
      {
        icon: "🔔",
        title: "Adzan yang terus berbunyi",
        description:
          "Terjadwal 30 hari ke depan, juga setelah HP dinyalakan ulang. Subuh punya rekaman sendiri dengan “ash shalatu khairum minan naum”."
      },
      {
        icon: "📖",
        title: "Al Qur’an lengkap tanpa internet",
        description:
          "Teks Arab Tanzil dan terjemahan Kemenag. Cari di dalam ayat, buka per juz, simpan ayat, dan buat target khatam."
      },
      {
        icon: "🎧",
        title: "Murotal untuk menyimak dan hafalan",
        description:
          "Mishary Alafasy, per ayat atau satu surah, juga saat layar mati. Ulangi beberapa ayat, pasang timer tidur, atau simpan surah di HP."
      },
      {
        icon: "🌙",
        title: "Ramadan dan kalender Hijriah",
        description:
          "Hitung mundur sahur dan berbuka, pengingat sahur, catatan puasa dan qada, serta hari penting Islam menurut kalender Umm al Qura atau kalender resmi Indonesia, Malaysia, atau Singapura."
      },
      {
        icon: "✅",
        title: "Tracker salat dan widget",
        description:
          "Centang salat di Beranda, atau ketuk “Sudah salat” di notifikasi adzan. Ada streak, kalender, utang salat, dan widget semua waktu salat."
      },
      {
        icon: "🤲",
        title: "Doa dan dzikir dengan sumbernya",
        description:
          "Pagi, petang, dan usai salat, penghitung 33, 99, 100, atau angka sendiri, doa harian, Asmaul Husna, dan tuntunan salat."
      },
      {
        icon: "🧭",
        title: "Kiblat dari utara sejati",
        description:
          "Kompas yang mengoreksi utara magnet dan memberi tahu saat perlu dikalibrasi. HP tanpa kompas? Kiblat bisa dicari dengan matahari."
      },
      {
        icon: "📍",
        title: "Masjid terdekat",
        description:
          "Masjid dalam 5 km dari OpenStreetMap, urut dari yang terdekat, dengan alamat dan rute di aplikasi peta."
      }
    ],
    notifications: {
      eyebrow: "Adzan",
      title: "Adzan berbunyi walau aplikasi ditutup.",
      copy:
        "Saat waktu salat masuk, Android memutar adzan penuh satu kali, juga dengan layar mati dan tanpa internet. Adzan bergantian dengan alarm jam dan diam selama kamu menelepon.",
      points: [
        "Beranda memberi tahu bila notifikasi mati atau HP menahan adzan, dengan tombol untuk memperbaikinya.",
        "Setiap waktu salat bisa dinyalakan atau dimatikan sendiri. Pengingat memakai bunyi pendek, jadi tidak terdengar seperti adzan.",
        "Pengingat lain bila kamu mau: sebelum waktu salat yang belum dicentang habis, sahur yang di Android bisa berdering seperti alarm, sepertiga malam terakhir, puasa Senin, Kamis, Arafah, Asyura, dan Ayyamul Bidh, Surah Al Kahfi, dan dzikir."
      ],
      examplesLabel: "Contoh notifikasi",
      primaryTime: "Sekarang",
      primaryTitle: "Waktu Dzuhur",
      primaryCopy: "Telah masuk waktu salat Dzuhur di Jakarta. Tombol: Hentikan adzan, Sudah salat.",
      reminderLabel: "10 menit sebelumnya",
      reminderTitle: "10 menit lagi Ashar",
      reminderCopy: "Bunyi pendek, supaya kamu sempat menyelesaikan pekerjaan dan bersiap."
    },
    mosqueSpotlight: {
      eyebrow: "Masjid terdekat",
      title: "Temukan masjid saat jauh dari rumah.",
      copy: "Solatify menampilkan masjid dalam 5 km dari OpenStreetMap, urut dari yang terdekat, dengan tombol yang membuka rutenya di aplikasi peta.",
      badge: "Contoh di Jakarta Pusat",
      mosqueName: "Masjid Al-Falah",
      rows: [
        ["Jarak", "319 m"],
        ["Alamat", "Jalan Dokter Kusuma Atmaja, Menteng"],
        ["Data", "OpenStreetMap"]
      ],
      points: ["Urut dari yang terdekat, dalam 5 km", "Alamat dan rute sekali ketuk", "Hasil terakhir tetap ada tanpa internet"]
    },
    screenshotsSection: {
      eyebrow: "Tampilan",
      title: "Layar asli dari aplikasinya."
    },
    screenshots: [
      { name: "home-light", title: "Beranda", alt: "Beranda dengan sisa waktu menuju Dzuhur dan jadwal salat hari itu" },
      { name: "schedule", title: "Jadwal", alt: "Jadwal salat satu hari dengan waktu terbit dan sepertiga malam terakhir" },
      { name: "reader", title: "Al Qur’an dan murotal", alt: "Surah Al Ikhlas dengan teks Arab, terjemahan, dan tombol murotal" },
      { name: "qibla", title: "Kiblat", alt: "Kompas kiblat dengan panah yang menunjuk ke Ka’bah" },
      { name: "khatam", title: "Target khatam", alt: "Daftar 30 juz dengan kemajuan target khatam" },
      { name: "tracker", title: "Tracker salat", alt: "Tracker salat dengan kalender 14 hari terakhir" },
      { name: "dhikr", title: "Penghitung dzikir", alt: "Penghitung dzikir di angka 21 dari 33" },
      { name: "reminders", title: "Pengaturan adzan", alt: "Pengaturan adzan dan pengingat untuk tiap waktu salat" }
    ],
    useCasesSection: {
      eyebrow: "Setiap hari",
      title: "Di rumah, di perjalanan, dan di bulan Ramadan.",
      copy: "Aplikasi yang sama, dengan yang kamu butuhkan saat itu di dekatmu."
    },
    useCases: [
      {
        icon: "🕌",
        title: "Di rumah",
        description: "Lihat salat berikutnya, dengar adzannya, tandai salatmu, dan lanjutkan bacaan dari ayat terakhir."
      },
      {
        icon: "🧳",
        title: "Di perjalanan atau umrah",
        description: "Saat HP berpindah zona waktu, Solatify menawarkan untuk mengganti tempat. Jadwalmu tidak pernah berubah tanpa sepengetahuanmu."
      },
      {
        icon: "🌙",
        title: "Di bulan Ramadan",
        description: "Beranda menghitung mundur sahur dan berbuka, dan target khatam memberi tahu juz berikutnya."
      }
    ],
    why: {
      eyebrow: "Kenapa Solatify",
      title: "Dibuat untuk ibadah, bukan untuk merebut perhatianmu.",
      copy:
        "Tanpa linimasa, tanpa iklan, tanpa akun. Buka, lihat yang kamu perlukan, lalu kembali ke yang penting."
    },
    advantages: [
      {
        title: "Kamu yang memegang kendali",
        description: "Adzan, pengingat, dan tiap waktu salat kamu nyalakan atau matikan sendiri. Tidak ada yang dipaksakan."
      },
      {
        title: "Mudah dibaca siapa saja",
        description: "Mendukung teks besar, tema gelap, tulisan Arab yang bisa diperbesar, dan pembaca layar."
      },
      {
        title: "Kode terbuka",
        description:
          "Kodenya ada di GitHub dengan lisensi MIT, lengkap dengan sumber jadwal salat, teks, dan rekamannya."
      }
    ],
    trust: {
      eyebrow: "Privasi",
      title: "Catatan ibadahmu tetap di HP.",
      copy: "Solatify tidak memakai akun, iklan, atau pelacak. Di Pengaturan tertulis data apa yang keluar dari HP, kapan, dan ke mana.",
      items: [
        { title: "Lokasi untuk satu tujuan", description: "Jadwal salat dan kiblat dihitung di HP. Untuk mencari masjid, lokasi yang dibulatkan sampai sekitar 80 m dikirim ke layanan pencarian OpenStreetMap. Kamu juga bisa memilih kota sendiri." },
        { title: "Catatan hanya untukmu", description: "Catatan salat, puasa, penanda ayat, dan pengaturan disimpan di HP dan tidak dikirim kepada kami." },
        { title: "Cadangan di tanganmu", description: "Simpan semuanya dalam satu file, taruh di tempat yang kamu mau, lalu pulihkan di HP berikutnya." }
      ]
    },
    cta: {
      eyebrow: "Dapatkan Solatify",
      title: "Pasang Solatify di HP kamu.",
      ready: `Versi ${release.version} untuk Android 7 ke atas, gratis. Versi iPhone menyusul.`,
      soon: `Versi ${release.version} sudah selesai dan diuji. Tombol unduh terbuka di sini begitu versinya terbit di GitHub. Versi iPhone menyusul.`
    },
    faqSection: {
      eyebrow: "Tanya jawab",
      title: "Pertanyaan yang sering muncul"
    },
    faqs: [
      {
        question: "Bagaimana cara memasang Solatify di Android?",
        answer: release.published
          ? `Ketuk tombol unduh di halaman ini, lalu izinkan pemasangan dari browser saat Android memintanya. Masih punya versi uji 1.0.0? Hapus dulu, karena kunci tanda tangannya berbeda. Datanya ikut terhapus. Mulai 1.4.0, versi baru bisa langsung dipasang di atasnya dan data tetap ada.`
          : `Versi ${release.version} belum terbit. Begitu terbit, tombol unduh di halaman ini terbuka. Masih punya versi uji 1.0.0? Versi itu nanti harus dihapus dulu karena kunci tanda tangannya berbeda, dan datanya tidak bisa dipindahkan.`
      },
      {
        question: "Apakah adzan berbunyi saat aplikasi ditutup?",
        answer:
          "Ya. Adzan dijadwalkan di HP untuk 30 hari ke depan dan berbunyi dengan layar mati, tanpa internet, dan setelah HP dinyalakan ulang. Sehari sebelum jadwalnya habis muncul notifikasi, dan membuka aplikasi menjadwalkan 30 hari berikutnya. Sebagian HP menahan aplikasi untuk menghemat baterai. Solatify memberi tahu bila HP membatasinya."
      },
      {
        question: "Metode perhitungan apa saja yang tersedia?",
        answer:
          "Kemenag, JAKIM, MUIS, Diyanet, Umm al Qura, Muslim World League, ISNA, Mesir, Karachi, Qatar, Kuwait, kawasan Teluk, Teheran, Moonsighting Committee, serta jadwal resmi Aljazair, Tunisia, Kazakhstan, Kirgizstan, dan Uzbekistan. Ashar bisa mengikuti mazhab Hanafi, dan ada aturan untuk tempat yang jauh di utara atau selatan."
      },
      {
        question: "Seberapa akurat jadwal salatnya?",
        answer:
          "Kami membandingkannya dengan jadwal resmi. Kemenag: 140 waktu di 7 kota, 121 di antaranya sama sampai ke menitnya dan sisanya berselisih 1 menit. MUIS: setiap hari di tahun 2026, selisih paling banyak 2 menit. JAKIM dan Diyanet: paling banyak 3 menit di kota yang kami uji, dan sampai 8 menit di Svalbard. Bila masjidmu memakai waktu lain, setiap waktu salat bisa digeser beberapa menit."
      },
      {
        question: "Apa saja yang bisa dipakai tanpa internet?",
        answer:
          "Jadwal salat, adzan, kiblat, seluruh Al Qur’an dengan terjemahannya, dzikir, doa, kalender Hijriah, tracker, dan pilihan kota. Internet hanya perlu untuk mencari masjid dan memutar murotal yang belum disimpan di HP."
      },
      {
        question: "Solatify tersedia dalam bahasa apa?",
        answer:
          "Bahasa Indonesia dan Inggris, di seluruh aplikasi. Terjemahan Al Qur’an untuk sekarang berbahasa Indonesia."
      },
      {
        question: "Apakah murotal tetap berjalan saat memakai aplikasi lain?",
        answer:
          "Ya. Murotal berjalan di latar belakang dan saat layar mati. Murotal berhenti sejenak saat adzan, lalu lanjut di ayat yang sama."
      },
      {
        question: "Bisakah saya diingatkan sebelum waktu salat?",
        answer:
          "Bisa, 5, 10, atau 15 menit sebelumnya. Pengingat memakai bunyi pendek dan menyebut sisa menitnya."
      },
      {
        question: "Bisakah data saya dipindahkan ke HP baru?",
        answer:
          "Bisa. Simpan file cadangan dari Pengaturan, lalu ketuk “Pulihkan dari cadangan” di halaman pertama Solatify di HP baru. Isinya pengaturan, penanda ayat, dan catatan ibadahmu."
      },
      {
        question: "Apakah ada versi iPhone?",
        answer:
          "Belum. Android lebih dulu, dan versi iPhone menyusul."
      },
      {
        question: "Berapa harga Solatify?",
        answer:
          "Gratis. Tidak ada iklan, dan kodenya terbuka di GitHub."
      }
    ],
    footer: {
      source: "Kode sumber",
      notes: `Yang baru di ${release.version}`,
      label: "Lebih lanjut tentang Solatify"
    }
  }
};
