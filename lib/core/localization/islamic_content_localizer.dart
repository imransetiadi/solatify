import 'package:solatify/core/localization/app_localizations.dart';

extension IslamicContentLocalizer on AppLocalizations {
  String tr(String text) {
    if (!isEnglish) return text;
    return _translations[text] ?? text;
  }

  String trCategory(String text) => tr(text);

  String versesCount(int count) => isEnglish ? '$count verses' : '$count AYAT';
  String verseLabel(int number) => isEnglish ? 'Verse $number' : 'Ayat $number';
  String readCount(int count) =>
      isEnglish ? 'Read ${count}x' : 'Dibaca ${count}x';
}

const Map<String, String> _translations = {
  // Quran
  'Baca dan renungkan firman Allah SWT':
      'Read and reflect on the words of Allah SWT',
  'Daftar Surah': 'Surah List',
  'Tandai & Simpan': 'Bookmarks & Saved',
  'Terakhir Dibaca': 'Last Read',
  'Gagal Memuat Al-Qur\'an': 'Failed to Load the Qur\'an',
  'Coba Lagi': 'Try Again',
  'Surah tidak ditemukan.': 'No surah found.',
  'Belum Ada Penanda': 'No Bookmarks Yet',
  'Ayat yang Anda tandai atau simpan akan muncul di tab ini.':
      'Verses you bookmark or save will appear in this tab.',

  // Menu/content
  '99 nama indah Allah': '99 beautiful names of Allah',
  'Doa Harian': 'Daily Duas',
  'Kumpulan doa sehari-hari': 'A collection of daily supplications',
  'Kalender Hijriah': 'Hijri Calendar',
  'Tanggal dan peristiwa Islam': 'Islamic dates and events',
  'Dzikir pagi dan petang': 'Morning and evening dhikr',
  'Tuntunan Salat': 'Prayer Guide',
  'Tata cara dan bacaan salat': 'Prayer steps and recitations',
  'Tips Islami': 'Islamic Tips',
  'Nasihat dan amalan ringan': 'Advice and light daily deeds',
  'Tidak ada tips saat ini.': 'No tips available right now.',
  'Gagal memuat tips islami.': 'Failed to load Islamic tips.',
  'Gagal memuat data doa': 'Failed to load duas',
  'Tidak ada event Hijriah mendatang.': 'No upcoming Hijri events.',
  'Gagal memuat event Hijriah': 'Failed to load Hijri events',

  // Categories
  'Ibadah': 'Worship',
  'Doa': 'Dua',
  'Akhlaq': 'Character',
  'Amal': 'Good Deeds',
  'Edukasi': 'Education',
  'Al-Quran': 'Qur\'an',
  'pagi': 'morning',
  'malam': 'night',
  'sebelum_makan': 'before eating',
  'sesudah_makan': 'after eating',
  'sebelum_tidur': 'before sleep',
  'bangun_tidur': 'after waking up',
  'kamar_mandi': 'bathroom',
  'ketakutan': 'fear',
  'sakit': 'illness',

  // Duas
  'Doa Pagi': 'Morning Dua',
  'Doa Malam': 'Evening Dua',
  'Doa Sebelum Makan': 'Dua Before Eating',
  'Doa Sesudah Makan': 'Dua After Eating',
  'Doa Sebelum Tidur': 'Dua Before Sleep',
  'Doa Bangun dari Tidur': 'Dua After Waking Up',
  'Doa Masuk Kamar Mandi': 'Dua Entering the Bathroom',
  'Doa Keluar Kamar Mandi': 'Dua Leaving the Bathroom',
  'Doa Ketika Takut': 'Dua When Afraid',
  'Doa Ketika Sakit': 'Dua When Sick',
  'Doa Rezeki': 'Dua for Sustenance',
  'Doa Perjalanan': 'Travel Dua',
  'Kami memasuki pagi dan segala kerajaan milik Allah.':
      'We enter the morning and all dominion belongs to Allah.',
  'Kami memasuki malam dan segala kerajaan milik Allah.':
      'We enter the evening and all dominion belongs to Allah.',
  'Dengan nama Allah dan atas berkah Allah.':
      'In the name of Allah and with Allah\'s blessing.',
  'Segala puji bagi Allah yang telah memberi kami makan.':
      'All praise is for Allah who has fed us.',
  'Ya Allah, dengan nama-Mu aku mati dan hidup.':
      'O Allah, in Your name I die and live.',
  'Segala puji bagi Allah yang telah menghidupkan kami.':
      'All praise is for Allah who gave us life again.',
  'Ya Allah, aku berlindung dari jin kotor.':
      'O Allah, I seek refuge in You from impure jinn.',
  'Aku memohon ampunan-Mu.': 'I seek Your forgiveness.',
  'Tidak ada tuhan selain Allah.': 'There is no god but Allah.',
  'Hilangkanlah penyakit, Tuhan manusia.':
      'Remove the illness, Lord of mankind.',
  'Ya Allah, aku meminta petunjuk.': 'O Allah, I ask You for guidance.',

  // Hijri events
  // Keys must match the event data exactly (hijri_calendar_local_data_source).
  'Asyura (10 Muharram)': 'Ashura (10 Muharram)',
  'Maulid Nabi Muhammad (12 Rabiul Awal)':
      'Birth of Prophet Muhammad (12 Rabi al-Awwal)',
  'Bulan Ramadhan': 'Month of Ramadan',
  'Hari Raya Idul Fitri': 'Eid al-Fitr',
  'Hari Raya Idul Adha': 'Eid al-Adha',
  'Tahun Baru Hijriah (1 Muharram)': 'Hijri New Year (1 Muharram)',
  'Isra dan Miraj (27 Rajab)': 'Isra and Mi\'raj (27 Rajab)',
  '10 Malam Terakhir Ramadhan': 'The Last Ten Nights of Ramadan',
  'Tasua (9 Muharram)': 'Tasu\'a (9 Muharram)',
  'Hari Arafah (9 Dzulhijjah)': 'Day of Arafah (9 Dhul Hijjah)',
  'Hari ke-9 Muharram, sehari sebelum Asyura. Banyak umat Islam berpuasa Tasua dan Asyura.':
      'The 9th of Muharram, the day before Ashura. Many Muslims fast on Tasu\'a and Ashura.',
  'Hari ke-9 Dzulhijjah, hari wukuf di Arafah bagi jamaah haji. Bagi yang tidak berhaji, puasa Arafah sangat dianjurkan.':
      'The 9th of Dhul Hijjah, the day of standing at Arafah for pilgrims. For those not performing Hajj, fasting on this day is highly recommended.',
  'Hari ke-10 Muharram adalah hari bersejarah dalam Islam. Musa as. dan pengikutnya diselamatkan dari Firaun pada hari ini.':
      'The 10th of Muharram is a historic day in Islam: Prophet Musa and his followers were saved from Pharaoh on this day.',
  'Peringatan kelahiran Nabi Muhammad SAW. Tanggal 12 Rabiul Awal adalah pendapat yang masyhur.':
      'Commemoration of the birth of Prophet Muhammad. 12 Rabi al-Awwal is the widely held date.',
  'Bulan suci Ramadhan, bulan puasa dan ibadah yang sangat utama dalam Islam.':
      'The holy month of Ramadan, a month of fasting and major worship in Islam.',
  'Perayaan akhir bulan Ramadhan dengan sholat Id dan berkumpul bersama keluarga.':
      'Celebration at the end of Ramadan with Eid prayer and family gatherings.',
  'Hari pesta korban untuk memperingati kesediaan Nabi Ibrahim menyembelih anaknya.':
      'The day of sacrifice commemorating Prophet Ibrahim\'s willingness to sacrifice his son.',
  'Pergantian tahun Hijriah, peringatan dari hijrah Nabi Muhammad dari Makkah ke Madinah.':
      'The beginning of the Hijri year, remembering the Prophet\'s migration from Makkah to Madinah.',
  'Peristiwa perjalanan malam Nabi Muhammad dari Masjidil Haram ke Masjidil Aqsa (QS. Al-Isra: 1) dan naik ke langit. Tanggal 27 Rajab adalah pendapat yang masyhur; para ulama berbeda pendapat tentang tanggal pastinya.':
      'The night journey of Prophet Muhammad from Masjid al-Haram to Masjid al-Aqsa (Qur\'an 17:1) and his ascension to the heavens. 27 Rajab is the widely held date; scholars differ on the exact date.',
  'Sepuluh malam terakhir Ramadhan dimulai sejak Magrib hari ini. Lailatul Qadr, malam diturunkannya Al-Qur\'an (QS. Al-Qadr: 1), dicari pada malam-malam ganjilnya (HR. Al-Bukhari 2017). Tanggal pastinya tidak ditetapkan.':
      'The last ten nights of Ramadan begin at Maghrib today. Laylat al-Qadr, the night the Qur\'an was revealed (Qur\'an 97:1), is sought in their odd nights (Sahih al-Bukhari 2017). Its exact date is not fixed.',

  // Tips
  'Keutamaan Shalat Dhuha': 'The Virtue of Duha Prayer',
  'Shalat Dhuha adalah sedekah bagi setiap persendian tubuh manusia.':
      'Duha prayer is charity for every joint of the human body.',
  'Adab Berdoa': 'Etiquette of Dua',
  'Mulailah doa dengan memuji Allah dan bersholawat kepada Nabi Muhammad SAW.':
      'Begin dua by praising Allah and sending blessings upon Prophet Muhammad.',
  'Menahan Amarah': 'Controlling Anger',
  'Orang kuat adalah orang yang mampu mengendalikan dirinya ketika marah.':
      'The strong person is the one who controls themselves when angry.',
  'Keutamaan Tersenyum': 'The Virtue of Smiling',
  'Senyummu di hadapan saudaramu adalah sedekah.':
      'Your smile to your brother is charity.',
  'Sedekah Tersembunyi': 'Hidden Charity',
  'Sedekah tersembunyi menjaga keikhlasan dan menguatkan hubungan dengan Allah.':
      'Hidden charity protects sincerity and strengthens your relationship with Allah.',
  'Pentingnya Shalat Malam': 'The Importance of Night Prayer',
  'Shalat malam adalah kebiasaan orang saleh dan sarana mendekat kepada Allah.':
      'Night prayer is the habit of the righteous and a means of drawing closer to Allah.',
  'Membaca Al-Quran': 'Reading the Qur\'an',
  'Setiap huruf Al-Quran bernilai kebaikan yang dilipatgandakan.':
      'Every letter of the Qur\'an brings multiplied reward.',
  // Duas (continued)
  'Doa-Doa Harian': 'Daily Duas',
  'Doa Kesusahan': 'Dua in Distress',
  'Doa Lupa': 'Dua When Forgetting',
  'Doa Sebelum Belajar': 'Dua Before Studying',
  'Doa Mensyukuri Nikmat': 'Dua of Gratitude for Blessings',
  'Doa Marah': 'Dua When Angry',
  'Doa Rumah': 'Dua Entering the Home',
  'Doa Kebaikan': 'Dua for Goodness',
  'Maha Suci Dia yang menundukkan kendaraan ini.':
      'Glory be to Him who has subjected this [vehicle] to us.',
  'Tidak ada tuhan selain Engkau, Maha Suci.':
      'There is no god but You, glory be to You.',
  'Wahai Yang Hidup, dengan rahmat-Mu aku minta.':
      'O Ever-Living, by Your mercy I ask.',
  'Ya Allah, aku meminta pemahaman agama.':
      'O Allah, I ask You for understanding of the religion.',
  'Pujian bagi Allah, pujian yang banyak.':
      'Praise be to Allah, abundant praise.',
  'Aku berlindung kepada Allah dari setan.':
      'I seek refuge in Allah from Satan.',
  'Dengan nama Allah kami masuk.': 'In the name of Allah we enter.',
  'Ya Allah, aku meminta petunjuk dan takwa.':
      'O Allah, I ask You for guidance and piety.',

  // Tips (continued)
  'Dzikir': 'Dhikr',
  'Puasa Sunnah': 'Voluntary Fasting',
  'Puasa sunnah melatih kesabaran, keikhlasan, dan pengendalian diri.':
      'Voluntary fasting trains patience, sincerity and self-control.',
  'Adab Berbicara': 'Etiquette of Speech',
  'Ucapkan perkataan baik atau pilih diam bila tidak membawa manfaat.':
      'Speak good words, or stay silent when speech brings no benefit.',
  'Pentingnya Sedekah': 'The Importance of Charity',
  'Sedekah tidak mengurangi harta, justru membuka pintu keberkahan.':
      'Charity does not decrease wealth; it opens the door to blessings.',
  'Menjaga Pandangan': 'Lowering the Gaze',
  'Menjaga pandangan membantu menjaga hati dari hal yang melemahkan iman.':
      'Lowering the gaze helps guard the heart from what weakens faith.',
  'Keutamaan Dzikir': 'The Virtue of Dhikr',
  'Dengan mengingat Allah, hati menjadi tenang.':
      'In the remembrance of Allah, hearts find rest.',
  'Waktu Mustajab': 'Times When Duas Are Answered',
  'Berdoalah pada sepertiga malam terakhir, saat hujan, dan antara adzan-iqamah.':
      'Make dua in the last third of the night, when it rains, and between the adhan and the iqamah.',
  'Berbakti Orang Tua': 'Honouring Parents',
  'Berbakti kepada orang tua termasuk amalan paling dicintai Allah.':
      'Honouring your parents is among the deeds most beloved to Allah.',
  'Sabar Dalam Cobaan': 'Patience in Hardship',
  'Bersama kesulitan ada kemudahan, dan Allah tidak membebani di luar kemampuan.':
      'With hardship comes ease, and Allah does not burden a soul beyond what it can bear.',
  'Shalat Berjamaah': 'Praying in Congregation',
  'Shalat berjamaah lebih utama daripada shalat sendiri.':
      'Praying in congregation is more virtuous than praying alone.',
  'Menjaga Kebersihan': 'Keeping Clean',
  'Kebersihan diri dan lingkungan adalah bagian penting dari akhlaq seorang Muslim.':
      'Keeping yourself and your surroundings clean is an important part of a Muslim\'s character.',
  'Istighfar': 'Seeking Forgiveness',
  'Perbanyak istighfar untuk membersihkan hati dan membuka pintu rezeki.':
      'Seek Allah\'s forgiveness often to cleanse the heart and open the doors of provision.',
  'Husnuzan': 'Thinking Well of Allah',
  'Berprasangka baik kepada Allah membuat hati lebih tenang dalam ujian.':
      'Thinking well of Allah brings the heart calm in times of trial.',
  'Menjaga Lisan': 'Guarding the Tongue',
  'Lisan yang terjaga menyelamatkan banyak hubungan dan amal.':
      'A guarded tongue saves many relationships and deeds.',
  'Menuntut Ilmu': 'Seeking Knowledge',
  'Ilmu agama menuntun ibadah agar benar dan bermakna.':
      'Religious knowledge guides worship so it is correct and meaningful.',
  'Bersyukur': 'Gratitude',
  'Syukur membuat nikmat terasa cukup dan mengundang tambahan kebaikan.':
      'Gratitude makes blessings feel sufficient and invites more good.',
  'Memuliakan Tamu': 'Honouring Guests',
  'Memuliakan tamu adalah tanda keimanan dan kemuliaan akhlaq.':
      'Honouring guests is a sign of faith and noble character.',
  'Silaturahim': 'Keeping Family Ties',
  'Silaturahim menguatkan keluarga, melapangkan rezeki, dan mempererat umat.':
      'Keeping family ties strengthens families, widens provision and binds the community together.',
  'Surat Al-Kahfi': 'Surah Al-Kahf',
  'Bacalah Al-Kahfi pada hari Jumat sebagai pengingat dan cahaya kebaikan.':
      'Read Surah Al-Kahf on Friday as a reminder and a light of goodness.',
  'Wudhu Sebelum Tidur': 'Wudu Before Sleep',
  'Tidur dalam keadaan suci membantu menutup hari dengan dzikir dan ketenangan.':
      'Sleeping in a state of purity helps you close the day with dhikr and calm.',
  'Puasa Arafah': 'Fasting on the Day of Arafah',
  'Puasa Arafah adalah kesempatan besar untuk meraih ampunan Allah.':
      'Fasting on the Day of Arafah is a great opportunity to gain Allah\'s forgiveness.',
  'Memaafkan': 'Forgiving Others',
  'Memaafkan bukan tanda lemah, tetapi tanda luasnya hati dan iman.':
      'Forgiving is not a sign of weakness but of a generous heart and faith.',
  'Amanah': 'Trustworthiness',
  'Tunaikan amanah sekecil apa pun karena amanah adalah bagian dari iman.':
      'Fulfil every trust, however small, because trustworthiness is part of faith.',
  'Niat Ikhlas': 'Sincere Intention',
  'Perbaiki niat sebelum beramal agar usaha kecil bernilai besar di sisi Allah.':
      'Set your intention right before acting, so small efforts carry great worth with Allah.',
};
