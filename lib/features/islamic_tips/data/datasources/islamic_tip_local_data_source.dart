import '../../domain/entities/islamic_tip.dart';
import '../models/islamic_tip_dto.dart';

abstract class IslamicTipLocalDataSource {
  Future<List<IslamicTipDto>> getIslamicTips();
}

class IslamicTipLocalDataSourceImpl implements IslamicTipLocalDataSource {
  const IslamicTipLocalDataSourceImpl();

  @override
  Future<List<IslamicTipDto>> getIslamicTips() async {
    return _tipsData;
  }
}

const List<IslamicTipDto> _tipsData = [
  IslamicTipDto(
    id: 1,
    title: 'Keutamaan Salat Dhuha',
    content: 'Salat Dhuha adalah sedekah bagi setiap persendian tubuh manusia.',
    reference: 'HR. Muslim',
    category: 'Ibadah',
  ),
  IslamicTipDto(
    id: 2,
    title: 'Adab Berdoa',
    content:
        'Mulailah doa dengan memuji Allah dan bersholawat kepada Nabi Muhammad SAW.',
    reference: 'HR. At-Tirmidzi',
    category: 'Doa',
  ),
  IslamicTipDto(
    id: 3,
    title: 'Menahan Amarah',
    content:
        'Orang kuat adalah orang yang mampu mengendalikan dirinya ketika marah.',
    reference: 'HR. Bukhari',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 4,
    title: 'Keutamaan Tersenyum',
    content: 'Senyummu di hadapan saudaramu adalah sedekah.',
    reference: 'HR. At-Tirmidzi',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 5,
    title: 'Sedekah Tersembunyi',
    content:
        'Sedekah tersembunyi menjaga keikhlasan dan menguatkan hubungan dengan Allah.',
    reference: 'HR. Bukhari & Muslim',
    category: 'Amal',
  ),
  IslamicTipDto(
    id: 6,
    title: 'Pentingnya Salat Malam',
    content:
        'Salat malam adalah kebiasaan orang saleh dan sarana mendekat kepada Allah.',
    reference: 'HR. At-Tirmidzi 3549',
    category: 'Ibadah',
  ),
  IslamicTipDto(
    id: 7,
    title: 'Membaca Al-Qur\'an',
    content: 'Setiap huruf Al-Qur\'an bernilai kebaikan yang dilipatgandakan.',
    reference: 'HR. At-Tirmidzi',
    category: 'Al-Qur\'an',
  ),
  IslamicTipDto(
    id: 8,
    title: 'Puasa Sunnah',
    content:
        'Puasa sunnah melatih kesabaran, keikhlasan, dan pengendalian diri.',
    reference: 'HR. Muslim',
    category: 'Ibadah',
  ),
  IslamicTipDto(
    id: 9,
    title: 'Adab Berbicara',
    content:
        'Ucapkan perkataan baik atau pilih diam bila tidak membawa manfaat.',
    reference: 'HR. Bukhari & Muslim',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 10,
    title: 'Pentingnya Sedekah',
    content: 'Sedekah tidak mengurangi harta, justru membuka pintu keberkahan.',
    reference: 'HR. Muslim',
    category: 'Amal',
  ),
  IslamicTipDto(
    id: 11,
    title: 'Menjaga Pandangan',
    content:
        'Menjaga pandangan membantu menjaga hati dari hal yang melemahkan iman.',
    reference: 'HR. Ahmad',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 12,
    title: 'Keutamaan Dzikir',
    content: 'Dengan mengingat Allah, hati menjadi tenang.',
    reference: "QS. Ar-Ra'd: 28",
    category: 'Dzikir',
  ),
  IslamicTipDto(
    id: 13,
    title: 'Waktu Mustajab',
    content:
        'Berdoalah pada sepertiga malam terakhir, saat hujan, dan antara adzan-iqamah.',
    reference: 'HR. At-Tirmidzi',
    category: 'Doa',
  ),
  IslamicTipDto(
    id: 14,
    title: 'Berbakti Orang Tua',
    content: 'Berbakti kepada orang tua termasuk amalan paling dicintai Allah.',
    reference: 'HR. Bukhari',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 15,
    title: 'Sabar Dalam Cobaan',
    content:
        'Bersama kesulitan ada kemudahan, dan Allah tidak membebani di luar kemampuan.',
    reference: 'QS. Al-Insyirah: 5-6; QS. Al-Baqarah: 286',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 16,
    title: 'Salat Berjamaah',
    content: 'Salat berjamaah lebih utama daripada salat sendiri.',
    reference: 'HR. Bukhari & Muslim',
    category: 'Ibadah',
  ),
  IslamicTipDto(
    id: 17,
    title: 'Menjaga Kebersihan',
    content:
        'Kebersihan diri dan lingkungan adalah bagian penting dari akhlaq seorang Muslim.',
    reference: 'HR. Muslim',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 18,
    title: 'Istighfar',
    content:
        'Perbanyak istighfar untuk membersihkan hati dan membuka pintu rezeki.',
    reference: 'QS. Nuh: 10-12',
    category: 'Dzikir',
  ),
  IslamicTipDto(
    id: 19,
    title: 'Husnuzan',
    content:
        'Berprasangka baik kepada Allah membuat hati lebih tenang dalam ujian.',
    reference: 'HR. Bukhari 7405 & Muslim',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 20,
    title: 'Menjaga Lisan',
    content: 'Lisan yang terjaga menyelamatkan banyak hubungan dan amal.',
    reference: 'HR. Bukhari',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 21,
    title: 'Menuntut Ilmu',
    content: 'Ilmu agama menuntun ibadah agar benar dan bermakna.',
    reference: 'HR. Ibnu Majah',
    category: 'Edukasi',
  ),
  IslamicTipDto(
    id: 22,
    title: 'Bersyukur',
    content:
        'Syukur membuat nikmat terasa cukup dan mengundang tambahan kebaikan.',
    reference: 'QS. Ibrahim: 7',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 23,
    title: 'Memuliakan Tamu',
    content: 'Memuliakan tamu adalah tanda keimanan dan kemuliaan akhlaq.',
    reference: 'HR. Bukhari & Muslim',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 24,
    title: 'Silaturahim',
    content:
        'Silaturahim menguatkan keluarga, melapangkan rezeki, dan mempererat umat.',
    reference: 'HR. Bukhari & Muslim',
    category: 'Amal',
  ),
  IslamicTipDto(
    id: 25,
    title: 'Membaca Surah Al-Kahf',
    content:
        'Bacalah Al-Kahf pada hari Jumat sebagai pengingat dan cahaya kebaikan.',
    reference: 'HR. Al-Hakim',
    category: 'Al-Qur\'an',
    season: TipSeason.friday,
  ),
  IslamicTipDto(
    id: 26,
    title: 'Wudhu Sebelum Tidur',
    content:
        'Tidur dalam keadaan suci membantu menutup hari dengan dzikir dan ketenangan.',
    reference: 'HR. Bukhari 247 & Muslim',
    category: 'Ibadah',
  ),
  IslamicTipDto(
    id: 27,
    title: 'Puasa Arafah',
    content: 'Puasa Arafah adalah kesempatan besar untuk meraih ampunan Allah.',
    reference: 'HR. Muslim',
    category: 'Ibadah',
    season: TipSeason.arafah,
  ),
  IslamicTipDto(
    id: 28,
    title: 'Memaafkan',
    content: 'Memaafkan bukan tanda lemah, tetapi tanda luasnya hati dan iman.',
    reference: 'QS. Asy-Syura: 40',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 29,
    title: 'Amanah',
    content:
        'Tunaikan amanah sekecil apa pun karena amanah adalah bagian dari iman.',
    reference: 'HR. Ahmad',
    category: 'Akhlaq',
  ),
  IslamicTipDto(
    id: 30,
    title: 'Niat Ikhlas',
    content:
        'Perbaiki niat sebelum beramal agar usaha kecil bernilai besar di sisi Allah.',
    reference: 'HR. Bukhari & Muslim',
    category: 'Amal',
  ),
];
