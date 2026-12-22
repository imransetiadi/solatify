import 'package:solatify/core/localization/app_localizations.dart';

extension IslamicContentLocalizer on AppLocalizations {
  String tr(String text) {
    if (!isEnglish) return text;
    return _translations[text] ?? text;
  }

  String trCategory(String text) => tr(text);

  /// A dua or tip source. The data uses Indonesian short forms: "HR." for
  /// "hadits riwayat", "QS." for a Qur'an surah, and Indonesian spellings.
  String trSource(String source) {
    if (!isEnglish) return source;
    return source
        .replaceAll('HR. ', '')
        .replaceAll('QS. ', 'Qur\'an, ')
        .replaceAll('Ibnu Majah', 'Ibn Majah')
        .replaceAll('Asy-Syura', 'Ash-Shura')
        .replaceAll('Al-Insyirah', 'Ash-Sharh');
  }

  String verseSource(String surah, int verse) => trSource('QS. $surah: $verse');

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
  'Al-Qur\'an': 'Qur\'an',
  'pagi': 'morning',
  'malam': 'night',
  'kamar_mandi': 'bathroom',
  'ketakutan': 'fear',
  'sakit': 'illness',

  // Duas (lib/features/duas/data/datasources/dua_local_data_source.dart)
  'Doa-Doa Harian': 'Daily Duas',
  'petang': 'evening',
  'makan': 'meals',
  'tidur': 'sleep',
  'rezeki': 'provision',
  'perjalanan': 'travel',
  'kesusahan': 'hardship',
  'belajar': 'study',
  'syukur': 'gratitude',
  'marah': 'anger',
  'rumah': 'home',
  'umum': 'general',
  'dari Al-Qur\'an': 'from the Qur\'an',
  'Doa Pagi': 'Morning Dua',
  'Ya Allah, dengan-Mu kami memasuki pagi, dengan-Mu kami memasuki petang, dengan-Mu kami hidup, dengan-Mu kami mati, dan kepada-Mu kebangkitan.':
      'O Allah, by You we enter the morning and by You we enter the evening, by You we live and by You we die, and to You is the resurrection.',
  'Doa Petang': 'Evening Dua',
  'Ya Allah, dengan-Mu kami memasuki petang, dengan-Mu kami hidup, dengan-Mu kami mati, dan kepada-Mu kebangkitan.':
      'O Allah, by You we enter the evening, by You we live and by You we die, and to You is the resurrection.',
  'Doa Sebelum Makan': 'Dua Before Eating',
  'Dengan nama Allah. (Jika lupa di awal, ucapkan: Bismillahi awwalahu wa akhirahu, "dengan nama Allah di awal dan akhirnya".)':
      'In the name of Allah. (If you forgot at the start, say: Bismillahi awwalahu wa akhirahu, "in the name of Allah at its beginning and its end".)',
  'Doa Sesudah Makan': 'Dua After Eating',
  'Segala puji bagi Allah yang telah memberiku makanan ini dan menganugerahkannya kepadaku tanpa daya dan kekuatan dariku.':
      'All praise is for Allah who fed me this and provided it for me without any might or power on my part.',
  'Doa Sebelum Tidur': 'Dua Before Sleep',
  'Dengan nama-Mu, ya Allah, aku mati dan aku hidup.':
      'In Your name, O Allah, I die and I live.',
  'Doa Bangun Tidur': 'Dua After Waking Up',
  'Segala puji bagi Allah yang telah menghidupkan kami setelah mematikan kami, dan kepada-Nya kebangkitan.':
      'All praise is for Allah who gave us life after causing us to die, and to Him is the resurrection.',
  'Doa Masuk Kamar Mandi': 'Dua Entering the Restroom',
  'Ya Allah, aku berlindung kepada-Mu dari setan laki-laki dan setan perempuan.':
      'O Allah, I seek refuge in You from the male and female devils.',
  'Doa Keluar Kamar Mandi': 'Dua Leaving the Restroom',
  'Aku memohon ampunan-Mu.': 'I ask for Your forgiveness.',
  'Doa Saat Terbangun Ketakutan': 'Dua When Waking in Fear',
  'Aku berlindung dengan kalimat-kalimat Allah yang sempurna dari murka dan siksa-Nya, dari kejahatan hamba-hamba-Nya, dari bisikan setan, dan dari kehadiran mereka.':
      'I seek refuge in the perfect words of Allah from His anger and His punishment, from the evil of His servants, from the whisperings of the devils, and from their presence.',
  'Doa untuk Orang Sakit': 'Dua for Someone Who Is Ill',
  'Hilangkanlah penyakit, wahai Tuhan manusia. Sembuhkanlah, Engkaulah Yang Maha Menyembuhkan. Tidak ada kesembuhan selain kesembuhan dari-Mu, kesembuhan yang tidak meninggalkan penyakit.':
      'Remove the harm, O Lord of mankind. Heal, for You are the Healer. There is no healing but Your healing, a healing that leaves no illness behind.',
  'Doa Dicukupkan Rezeki Halal': 'Dua for Lawful Sufficiency',
  'Ya Allah, cukupkanlah aku dengan yang halal dari-Mu sehingga terhindar dari yang haram, dan cukupkanlah aku dengan karunia-Mu sehingga tidak bergantung kepada selain-Mu.':
      'O Allah, suffice me with what You have made lawful against what You have made unlawful, and by Your bounty make me independent of all besides You.',
  'Doa Naik Kendaraan': 'Dua When Riding a Vehicle',
  'Maha Suci Allah yang telah menundukkan kendaraan ini untuk kami, padahal sebelumnya kami tidak mampu menguasainya, dan sesungguhnya kami akan kembali kepada Tuhan kami.':
      'Glory be to Him who has subjected this to us, and we could not have done it ourselves, and to our Lord we will surely return.',
  'Doa Nabi Yunus': 'The Dua of Prophet Yunus',
  'Tidak ada tuhan selain Engkau. Maha Suci Engkau, sungguh aku termasuk orang-orang yang zalim.':
      'There is no god but You. Glory be to You; indeed I have been among the wrongdoers.',
  'Doa Memohon Pertolongan': 'Dua for Help',
  'Wahai Yang Maha Hidup, wahai Yang terus-menerus mengurus makhluk-Nya, dengan rahmat-Mu aku memohon pertolongan.':
      'O Ever-Living, O Sustainer of all, by Your mercy I seek help.',
  'Doa Memohon Tambahan Ilmu': 'Dua for More Knowledge',
  'Ya Tuhanku, tambahkanlah ilmu kepadaku.':
      'My Lord, increase me in knowledge.',
  'Doa Mensyukuri Nikmat': 'Dua of Gratitude for Blessings',
  'Ya Tuhanku, anugerahkanlah aku ilham untuk tetap mensyukuri nikmat-Mu yang telah Engkau anugerahkan kepadaku dan kepada kedua orang tuaku, dan agar aku mengerjakan kebajikan yang Engkau ridai.':
      'My Lord, enable me to be grateful for Your favour which You have bestowed upon me and upon my parents, and to do righteousness of which You approve.',
  'Doa Ketika Marah': 'Dua When Angry',
  'Aku berlindung kepada Allah dari setan yang terkutuk.':
      'I seek refuge in Allah from Satan, the accursed.',
  'Doa Masuk Rumah': 'Dua Entering the Home',
  'Dengan nama Allah kami masuk, dengan nama Allah kami keluar, dan kepada Allah, Tuhan kami, kami bertawakal. (Lalu ucapkan salam kepada keluarga.)':
      'In the name of Allah we enter, in the name of Allah we leave, and upon Allah our Lord we rely. (Then greet your family with salam.)',
  'Doa Memohon Petunjuk dan Takwa': 'Dua for Guidance and Piety',
  'Ya Allah, aku memohon kepada-Mu petunjuk, ketakwaan, kesucian diri, dan kecukupan.':
      'O Allah, I ask You for guidance, piety, chastity and sufficiency.',
  // Duas from the Qur'an: the meaning is the Saheeh International text.
  'Doa Kebaikan Dunia dan Akhirat':
      'Dua for Good in This World and the Hereafter',
  'Ya Tuhan kami, berilah kami kebaikan di dunia dan kebaikan di akhirat, dan lindungilah kami dari azab neraka.':
      'Our Lord, give us in this world [that which is] good and in the Hereafter [that which is] good and protect us from the punishment of the Fire.',
  'Doa Keteguhan Hati': 'Dua for a Steadfast Heart',
  'Ya Tuhan kami, janganlah Engkau condongkan hati kami kepada kesesatan setelah Engkau berikan petunjuk kepada kami, dan karuniakanlah kepada kami rahmat dari sisi-Mu, sesungguhnya Engkau Maha Pemberi.':
      'Our Lord, let not our hearts deviate after You have guided us and grant us from Yourself mercy. Indeed, You are the Bestower.',
  'Doa Nabi Adam dan Hawa': 'The Dua of Prophet Adam and Hawwa',
  'Ya Tuhan kami, kami telah menzalimi diri kami sendiri. Jika Engkau tidak mengampuni kami dan memberi rahmat kepada kami, niscaya kami termasuk orang-orang yang rugi.':
      'Our Lord, we have wronged ourselves, and if You do not forgive us and have mercy upon us, we will surely be among the losers.',
  'Doa Nabi Ibrahim agar Tetap Mendirikan Salat':
      'The Dua of Prophet Ibrahim to Keep Up Prayer',
  'Ya Tuhanku, jadikanlah aku dan anak cucuku orang yang tetap melaksanakan salat, ya Tuhan kami, perkenankanlah doaku.':
      'My Lord, make me an establisher of prayer, and [many] from my descendants. Our Lord, and accept my supplication.',
  'Doa Ampunan bagi Orang Tua dan Orang Beriman':
      'Dua for Forgiveness for Parents and Believers',
  'Ya Tuhan kami, ampunilah aku dan kedua ibu bapakku dan semua orang yang beriman pada hari diadakan perhitungan (hari Kiamat).':
      'Our Lord, forgive me and my parents and the believers the Day the account is established.',
  'Doa Kasih Sayang bagi Orang Tua': 'Dua for Mercy on Parents',
  'Wahai Tuhanku! Sayangilah keduanya sebagaimana mereka berdua telah mendidik aku pada waktu kecil.':
      'My Lord, have mercy upon them as they brought me up [when I was] small.',
  'Doa Pemuda Ashabul Kahfi': 'The Dua of the Youths of the Cave',
  'Ya Tuhan kami. Berikanlah rahmat kepada kami dari sisi-Mu dan sempurnakanlah petunjuk yang lurus bagi kami dalam urusan kami.':
      'Our Lord, grant us from Yourself mercy and prepare for us from our affair right guidance.',
  'Doa Nabi Musa agar Lapang Dada dan Lancar Bicara':
      'The Dua of Prophet Musa for Ease and Clear Speech',
  'Ya Tuhanku, lapangkanlah dadaku,\ndan mudahkanlah untukku urusanku,\ndan lepaskanlah kekakuan dari lidahku,\nagar mereka mengerti perkataanku.':
      'My Lord, expand for me my breast [with assurance]\nAnd ease for me my task\nAnd untie the knot from my tongue\nThat they may understand my speech.',
  'Doa Nabi Ayub': 'The Dua of Prophet Ayyub',
  '(Ya Tuhanku), sungguh, aku telah ditimpa penyakit, padahal Engkau Tuhan Yang Maha Penyayang dari semua yang penyayang.':
      'Indeed, adversity has touched me, and You are the Most Merciful of the merciful.',
  'Doa bagi Pasangan dan Keturunan': 'Dua for Spouse and Children',
  'Ya Tuhan kami, anugerahkanlah kepada kami pasangan kami dan keturunan kami sebagai penyenang hati (kami), dan jadikanlah kami pemimpin bagi orang-orang yang bertakwa.':
      'Our Lord, grant us from among our wives and offspring comfort to our eyes and make us an example for the righteous.',
  // Hijri events
  // Keys must match the event data exactly (hijri_calendar_local_data_source).
  'Asyura (10 Muharram)': 'Ashura (10 Muharram)',
  'Maulid Nabi Muhammad (12 Rabiul Awal)':
      'Birth of Prophet Muhammad (12 Rabi al-Awwal)',
  'Bulan Ramadan': 'Month of Ramadan',
  'Hari Raya Idul Fitri': 'Eid al-Fitr',
  'Hari Raya Idul Adha': 'Eid al-Adha',
  'Tahun Baru Hijriah (1 Muharram)': 'Hijri New Year (1 Muharram)',
  'Isra dan Miraj (27 Rajab)': 'Isra and Mi\'raj (27 Rajab)',
  '10 Malam Terakhir Ramadan': 'The Last Ten Nights of Ramadan',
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
  'Bulan suci Ramadan, bulan puasa dan ibadah yang sangat utama dalam Islam.':
      'The holy month of Ramadan, a month of fasting and major worship in Islam.',
  'Perayaan akhir bulan Ramadan dengan salat Id dan berkumpul bersama keluarga.':
      'Celebration at the end of Ramadan with Eid prayer and family gatherings.',
  'Hari pesta korban untuk memperingati kesediaan Nabi Ibrahim menyembelih anaknya.':
      'The day of sacrifice commemorating Prophet Ibrahim\'s willingness to sacrifice his son.',
  'Pergantian tahun Hijriah, peringatan dari hijrah Nabi Muhammad dari Makkah ke Madinah.':
      'The beginning of the Hijri year, remembering the Prophet\'s migration from Makkah to Madinah.',
  'Peristiwa perjalanan malam Nabi Muhammad dari Masjidil Haram ke Masjidil Aqsa (QS. Al-Isra: 1) dan naik ke langit. Tanggal 27 Rajab adalah pendapat yang masyhur; para ulama berbeda pendapat tentang tanggal pastinya.':
      'The night journey of Prophet Muhammad from Masjid al-Haram to Masjid al-Aqsa (Qur\'an 17:1) and his ascension to the heavens. 27 Rajab is the widely held date; scholars differ on the exact date.',
  'Sepuluh malam terakhir Ramadan dimulai sejak Magrib hari ini. Lailatul Qadr, malam diturunkannya Al-Qur\'an (QS. Al-Qadr: 1), dicari pada malam-malam ganjilnya (HR. Al-Bukhari 2017). Tanggal pastinya tidak ditetapkan.':
      'The last ten nights of Ramadan begin at Maghrib today. Laylat al-Qadr, the night the Qur\'an was revealed (Qur\'an 97:1), is sought in their odd nights (Sahih al-Bukhari 2017). Its exact date is not fixed.',

  // Tips
  'Keutamaan Salat Dhuha': 'The Virtue of Duha Prayer',
  'Salat Dhuha adalah sedekah bagi setiap persendian tubuh manusia.':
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
  'Pentingnya Salat Malam': 'The Importance of Night Prayer',
  'Salat malam adalah kebiasaan orang saleh dan sarana mendekat kepada Allah.':
      'Night prayer is the habit of the righteous and a means of drawing closer to Allah.',
  'Membaca Al-Qur\'an': 'Reading the Qur\'an',
  'Setiap huruf Al-Qur\'an bernilai kebaikan yang dilipatgandakan.':
      'Every letter of the Qur\'an brings multiplied reward.',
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
  'Salat Berjamaah': 'Praying in Congregation',
  'Salat berjamaah lebih utama daripada salat sendiri.':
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
  'Membaca Surah Al-Kahf': 'Reading Surah Al-Kahf',
  'Bacalah Al-Kahf pada hari Jumat sebagai pengingat dan cahaya kebaikan.':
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
