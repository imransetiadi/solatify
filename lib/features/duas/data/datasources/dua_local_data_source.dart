import '../models/dua_dto.dart';

abstract class DuaLocalDataSource {
  Future<List<DuaDto>> getDuas();
}

class DuaLocalDataSourceImpl implements DuaLocalDataSource {
  const DuaLocalDataSourceImpl();

  @override
  Future<List<DuaDto>> getDuas() async {
    return _duasData;
  }
}

/// Every Arabic text below was checked against the source it cites: the
/// hadith collections (Arabic, via the hadith-api editions of the six
/// books) and Hisnul Muslim, or the Qur'an for the verses. Numbers follow
/// the common numbering of each collection; Muslim is cited by name only.
const List<DuaDto> _duasData = [
  DuaDto(
    id: 1,
    title: 'Doa Pagi',
    category: 'pagi',
    arabicText:
        'اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ النُّشُورُ',
    latinText:
        'Allahumma bika ashbahna, wa bika amsaina, wa bika nahya, wa bika namutu, wa ilaikan-nusyur',
    meaning:
        'Ya Allah, dengan-Mu kami memasuki pagi, dengan-Mu kami memasuki petang, dengan-Mu kami hidup, dengan-Mu kami mati, dan kepada-Mu kebangkitan.',
    source: 'HR. Abu Dawud 5068',
  ),
  DuaDto(
    id: 2,
    title: 'Doa Petang',
    category: 'petang',
    arabicText:
        'اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ النُّشُورُ',
    latinText:
        'Allahumma bika amsaina, wa bika nahya, wa bika namutu, wa ilaikan-nusyur',
    meaning:
        'Ya Allah, dengan-Mu kami memasuki petang, dengan-Mu kami hidup, dengan-Mu kami mati, dan kepada-Mu kebangkitan.',
    source: 'HR. Abu Dawud 5068',
  ),
  DuaDto(
    id: 3,
    title: 'Doa Sebelum Makan',
    category: 'makan',
    arabicText: 'بِسْمِ اللَّهِ',
    latinText: 'Bismillah',
    meaning:
        'Dengan nama Allah. (Jika lupa di awal, ucapkan: Bismillahi awwalahu wa akhirahu, "dengan nama Allah di awal dan akhirnya".)',
    source: 'HR. Abu Dawud 3767',
  ),
  DuaDto(
    id: 4,
    title: 'Doa Sesudah Makan',
    category: 'makan',
    arabicText:
        'الْحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنِي هَذَا، وَرَزَقَنِيهِ، مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ',
    latinText:
        'Alhamdulillahil-ladzi ath\'amani hadza, wa razaqanihi, min ghairi haulin minni wa la quwwah',
    meaning:
        'Segala puji bagi Allah yang telah memberiku makanan ini dan menganugerahkannya kepadaku tanpa daya dan kekuatan dariku.',
    source: 'HR. At-Tirmidzi 3458, Ibnu Majah 3285',
  ),
  DuaDto(
    id: 5,
    title: 'Doa Sebelum Tidur',
    category: 'tidur',
    arabicText: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
    latinText: 'Bismika Allahumma amutu wa ahya',
    meaning: 'Dengan nama-Mu, ya Allah, aku mati dan aku hidup.',
    source: 'HR. Al-Bukhari 6324',
  ),
  DuaDto(
    id: 6,
    title: 'Doa Bangun Tidur',
    category: 'tidur',
    arabicText:
        'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا، وَإِلَيْهِ النُّشُورُ',
    latinText:
        'Alhamdulillahil-ladzi ahyana ba\'da ma amatana wa ilaihin-nusyur',
    meaning:
        'Segala puji bagi Allah yang telah menghidupkan kami setelah mematikan kami, dan kepada-Nya kebangkitan.',
    source: 'HR. Al-Bukhari 6324',
  ),
  DuaDto(
    id: 7,
    title: 'Doa Masuk Kamar Mandi',
    category: 'kamar_mandi',
    arabicText: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ',
    latinText: 'Allahumma inni a\'udzu bika minal-khubutsi wal-khaba\'its',
    meaning:
        'Ya Allah, aku berlindung kepada-Mu dari setan laki-laki dan setan perempuan.',
    source: 'HR. Al-Bukhari 142, Muslim',
  ),
  DuaDto(
    id: 8,
    title: 'Doa Keluar Kamar Mandi',
    category: 'kamar_mandi',
    arabicText: 'غُفْرَانَكَ',
    latinText: 'Ghufranaka',
    meaning: 'Aku memohon ampunan-Mu.',
    source: 'HR. Abu Dawud 30, At-Tirmidzi 7',
  ),
  DuaDto(
    id: 9,
    title: 'Doa Saat Terbangun Ketakutan',
    category: 'ketakutan',
    arabicText:
        'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّةِ مِنْ غَضَبِهِ وَعِقَابِهِ، وَشَرِّ عِبَادِهِ، وَمِنْ هَمَزَاتِ الشَّيَاطِينِ وَأَنْ يَحْضُرُونِ',
    latinText:
        'A\'udzu bikalimatillahit-tammati min ghadhabihi wa \'iqabihi, wa syarri \'ibadihi, wa min hamazatisy-syayathini wa an yahdhurun',
    meaning:
        'Aku berlindung dengan kalimat-kalimat Allah yang sempurna dari murka dan siksa-Nya, dari kejahatan hamba-hamba-Nya, dari bisikan setan, dan dari kehadiran mereka.',
    source: 'HR. At-Tirmidzi 3528',
  ),
  DuaDto(
    id: 10,
    title: 'Doa untuk Orang Sakit',
    category: 'sakit',
    arabicText:
        'أَذْهِبِ الْبَأْسَ رَبَّ النَّاسِ، اشْفِ وَأَنْتَ الشَّافِي، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَمًا',
    latinText:
        'Adzhibil-ba\'sa Rabban-nas, isyfi wa antasy-syafi, la syifa\'a illa syifa\'uka, syifa\'an la yughadiru saqama',
    meaning:
        'Hilangkanlah penyakit, wahai Tuhan manusia. Sembuhkanlah, Engkaulah Yang Maha Menyembuhkan. Tidak ada kesembuhan selain kesembuhan dari-Mu, kesembuhan yang tidak meninggalkan penyakit.',
    source: 'HR. Al-Bukhari 5675, Muslim',
  ),
  DuaDto(
    id: 11,
    title: 'Doa Dicukupkan Rezeki Halal',
    category: 'rezeki',
    arabicText:
        'اللَّهُمَّ اكْفِنِي بِحَلَالِكَ عَنْ حَرَامِكَ، وَأَغْنِنِي بِفَضْلِكَ عَمَّنْ سِوَاكَ',
    latinText:
        'Allahummakfini bihalalika \'an haramika, wa aghnini bifadhlika \'amman siwak',
    meaning:
        'Ya Allah, cukupkanlah aku dengan yang halal dari-Mu sehingga terhindar dari yang haram, dan cukupkanlah aku dengan karunia-Mu sehingga tidak bergantung kepada selain-Mu.',
    source: 'HR. At-Tirmidzi 3563',
  ),
  DuaDto(
    id: 12,
    title: 'Doa Naik Kendaraan',
    category: 'perjalanan',
    arabicText:
        'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ، وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ',
    latinText:
        'Subhanalladzi sakhkhara lana hadza wa ma kunna lahu muqrinin, wa inna ila Rabbina lamunqalibun',
    meaning:
        'Maha Suci Allah yang telah menundukkan kendaraan ini untuk kami, padahal sebelumnya kami tidak mampu menguasainya, dan sesungguhnya kami akan kembali kepada Tuhan kami.',
    source: 'QS. Az-Zukhruf 13-14; HR. Abu Dawud 2602, At-Tirmidzi 3446',
  ),
  DuaDto(
    id: 13,
    title: 'Doa Nabi Yunus',
    category: 'kesusahan',
    arabicText:
        'لَا إِلَهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ',
    latinText: 'La ilaha illa anta subhanaka inni kuntu minazh-zhalimin',
    meaning:
        'Tidak ada tuhan selain Engkau. Maha Suci Engkau, sungguh aku termasuk orang-orang yang zalim.',
    source: 'QS. Al-Anbiya 87; HR. At-Tirmidzi 3505',
  ),
  DuaDto(
    id: 14,
    title: 'Doa Memohon Pertolongan',
    category: 'kesusahan',
    arabicText: 'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ',
    latinText: 'Ya Hayyu ya Qayyum, birahmatika astaghits',
    meaning:
        'Wahai Yang Maha Hidup, wahai Yang terus-menerus mengurus makhluk-Nya, dengan rahmat-Mu aku memohon pertolongan.',
    source: 'HR. At-Tirmidzi 3524',
  ),
  DuaDto(
    id: 15,
    title: 'Doa Memohon Tambahan Ilmu',
    category: 'belajar',
    arabicText: 'رَبِّ زِدْنِي عِلْمًا',
    latinText: 'Rabbi zidni \'ilma',
    meaning: 'Ya Tuhanku, tambahkanlah ilmu kepadaku.',
    source: 'QS. Taha 114',
  ),
  DuaDto(
    id: 16,
    title: 'Doa Mensyukuri Nikmat',
    category: 'syukur',
    arabicText:
        'رَبِّ أَوْزِعْنِي أَنْ أَشْكُرَ نِعْمَتَكَ الَّتِي أَنْعَمْتَ عَلَيَّ وَعَلَى وَالِدَيَّ وَأَنْ أَعْمَلَ صَالِحًا تَرْضَاهُ',
    latinText:
        'Rabbi auzi\'ni an asykura ni\'matakallati an\'amta \'alayya wa \'ala walidayya wa an a\'mala shalihan tardhah',
    meaning:
        'Ya Tuhanku, anugerahkanlah aku ilham untuk tetap mensyukuri nikmat-Mu yang telah Engkau anugerahkan kepadaku dan kepada kedua orang tuaku, dan agar aku mengerjakan kebajikan yang Engkau ridai.',
    source: 'QS. An-Naml 19',
  ),
  DuaDto(
    id: 17,
    title: 'Doa Ketika Marah',
    category: 'marah',
    arabicText: 'أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ',
    latinText: 'A\'udzu billahi minasy-syaithanir-rajim',
    meaning: 'Aku berlindung kepada Allah dari setan yang terkutuk.',
    source: 'HR. Al-Bukhari 6115, Muslim',
  ),
  DuaDto(
    id: 18,
    title: 'Doa Masuk Rumah',
    category: 'rumah',
    arabicText:
        'بِسْمِ اللَّهِ وَلَجْنَا، وَبِسْمِ اللَّهِ خَرَجْنَا، وَعَلَى اللَّهِ رَبِّنَا تَوَكَّلْنَا',
    latinText:
        'Bismillahi walajna, wa bismillahi kharajna, wa \'alallahi Rabbina tawakkalna',
    meaning:
        'Dengan nama Allah kami masuk, dengan nama Allah kami keluar, dan kepada Allah, Tuhan kami, kami bertawakal. (Lalu ucapkan salam kepada keluarga.)',
    source: 'HR. Abu Dawud 5096',
  ),
  DuaDto(
    id: 19,
    title: 'Doa Memohon Petunjuk dan Takwa',
    category: 'umum',
    arabicText:
        'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالتُّقَى، وَالْعَفَافَ وَالْغِنَى',
    latinText: 'Allahumma inni as\'alukal-huda wat-tuqa, wal-\'afafa wal-ghina',
    meaning:
        'Ya Allah, aku memohon kepada-Mu petunjuk, ketakwaan, kesucian diri, dan kecukupan.',
    source: 'HR. Muslim; At-Tirmidzi 3489',
  ),
];
