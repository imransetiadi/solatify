import 'package:solatify/core/localization/app_localizations.dart';

/// English for the prayer guide's content. The Indonesian text in the data
/// source is the key; a missing entry falls back to Indonesian, and
/// `test/english_content_test.dart` fails if any text has none.
extension PrayerGuideEnglish on AppLocalizations {
  String guide(String text) =>
      isEnglish ? (prayerGuideEnglish[text] ?? text) : text;
}

const Map<String, String> prayerGuideEnglish = {
  // Summary
  'Syarat Singkat': 'Conditions in Brief',
  'Suci dari hadas dan najis.':
      'Be pure from ritual impurity (hadath) and from filth (najis).',
  'Menutup aurat.': 'Cover the awrah.',
  'Menghadap kiblat.': 'Face the qibla.',
  'Masuk waktu salat.': 'The prayer time has begun.',
  'Rukun Utama': 'Main Pillars',
  'Niat, berdiri bagi yang mampu, takbiratul ihram.':
      'Intention, standing for those able to, and the opening takbir.',
  'Membaca Al-Fatihah, ruku, i’tidal, sujud, duduk, dan salam.':
      'Reciting Al-Fatihah, bowing (ruku), standing up from it (i’tidal), prostration (sujud), sitting, and the closing salam.',
  'Tertib mengikuti urutan rukun.': 'Performing the pillars in their order.',
  'Yang Membatalkan': 'What Invalidates the Prayer',
  'Berbicara sengaja di luar bacaan salat.':
      'Deliberately speaking words that are not part of the prayer.',
  'Makan atau minum dengan sengaja.': 'Deliberately eating or drinking.',
  'Bergerak banyak tanpa kebutuhan.': 'Much movement without need.',
  'Batal wudhu saat salat.': 'Losing wudu during the prayer.',

  // Steps
  'Niat': 'Intention (Niyyah)',
  'Niatkan salat di dalam hati sesuai salat yang dikerjakan.':
      'Make the intention in your heart for the prayer you are performing.',
  'Aku berniat mengerjakan salat fardu karena Allah Ta’ala.':
      'I intend to perform the obligatory prayer for the sake of Allah the Exalted.',
  'Lafaz niat dapat disesuaikan dengan salat yang dikerjakan. Inti niat berada di dalam hati.':
      'The wording can be adapted to the prayer being performed. The intention itself is in the heart.',
  'Takbiratul Ihram': 'Opening Takbir (Takbirat al-Ihram)',
  'Angkat kedua tangan sejajar telinga atau bahu lalu ucapkan takbir pembuka salat.':
      'Raise both hands level with the ears or shoulders and say the opening takbir.',
  'Allah Maha Besar.': 'Allah is the Greatest.',
  'Doa Iftitah': 'Opening Supplication (Du’a al-Istiftah)',
  'Baca doa pembuka setelah takbiratul ihram sebelum Al-Fatihah.':
      'Recite the opening supplication after the opening takbir, before Al-Fatihah.',
  'Ya Allah, jauhkanlah aku dari kesalahan-kesalahanku sebagaimana Engkau menjauhkan antara timur dan barat. Ya Allah, bersihkanlah aku dari kesalahan sebagaimana kain putih dibersihkan dari kotoran. Ya Allah, cucilah kesalahanku dengan air, salju, dan embun.':
      'O Allah, distance me from my sins as You have distanced the east from the west. O Allah, cleanse me of sins as a white garment is cleansed of dirt. O Allah, wash away my sins with water, snow and hail.',
  'Doa iftitah memiliki beberapa riwayat bacaan yang sah. Bila belum hafal, salat tetap sah dengan langsung membaca Al-Fatihah.':
      'There are several authentic wordings of the opening supplication. If you have not memorised one, the prayer is still valid by going straight to Al-Fatihah.',
  'Al-Fatihah dan Surat Pendek': 'Al-Fatihah and a Short Surah',
  'Baca Al-Fatihah lengkap pada setiap rakaat, lalu surat pendek atau ayat Al-Qur’an yang mudah pada rakaat awal.':
      'Recite Al-Fatihah in full in every rak’ah, then a short surah or some easy verses of the Qur’an in the first rak’ahs.',
  // Saheeh International, as the app's Quran reader shows it.
  'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang. Segala puji bagi Allah, Tuhan seluruh alam. Yang Maha Pengasih, Maha Penyayang. Pemilik hari pembalasan. Hanya kepada-Mu kami menyembah dan hanya kepada-Mu kami memohon pertolongan. Tunjukilah kami jalan yang lurus, yaitu jalan orang-orang yang telah Engkau beri nikmat, bukan jalan mereka yang dimurkai dan bukan pula jalan mereka yang sesat.':
      'In the name of Allah, the Entirely Merciful, the Especially Merciful. [All] praise is [due] to Allah, Lord of the worlds - The Entirely Merciful, the Especially Merciful, Sovereign of the Day of Recompense. It is You we worship and You we ask for help. Guide us to the straight path - The path of those upon whom You have bestowed favor, not of those who have evoked [Your] anger or of those who are astray.',
  'Setelah Al-Fatihah, baca surat pendek sesuai kemampuan, misalnya Al-Ikhlas: Qul huwallahu ahad, Allahush-shamad, lam yalid wa lam yulad, wa lam yakun lahu kufuwan ahad.':
      'After Al-Fatihah, recite a short surah as you are able, for example Al-Ikhlas: Qul huwallahu ahad, Allahush-shamad, lam yalid wa lam yulad, wa lam yakun lahu kufuwan ahad.',
  'Ruku': 'Bowing (Ruku’)',
  'Bungkukkan badan dengan punggung rata dan tenang, lalu baca tasbih ruku.':
      'Bow with a level back and remain still, then say the glorification of bowing.',
  'Maha Suci Tuhanku Yang Maha Agung dan segala puji bagi-Nya.':
      'Glory be to my Lord, the Most Great, and praise be to Him.',
  'Umumnya dibaca tiga kali atau lebih dengan tetap menjaga tuma’ninah.':
      'Usually said three times or more, while staying still and calm (tuma’ninah).',
  'I’tidal': 'Standing Up from Bowing (I’tidal)',
  'Bangkit dari ruku hingga berdiri tegak dan tenang.':
      'Rise from bowing until you stand straight and still.',
  'Allah mendengar orang yang memuji-Nya. Ya Tuhan kami, bagi-Mu segala puji sepenuh langit, sepenuh bumi, dan sepenuh apa pun yang Engkau kehendaki setelah itu.':
      'Allah hears the one who praises Him. Our Lord, to You belongs all praise, filling the heavens, filling the earth, and filling whatever else You will.',
  'Doa Qunut Subuh': 'Qunut in the Fajr Prayer',
  'Baca doa qunut pada rakaat kedua salat Subuh setelah i’tidal bagi yang mengamalkannya.':
      'For those who practise it, recite the qunut in the second rak’ah of Fajr after standing up from bowing.',
  'Ya Allah, berilah aku petunjuk bersama orang yang Engkau beri petunjuk. Berilah aku kesehatan bersama orang yang Engkau beri kesehatan. Peliharalah aku bersama orang yang Engkau pelihara. Berkahilah apa yang Engkau berikan kepadaku. Lindungilah aku dari keburukan yang Engkau tetapkan. Sesungguhnya Engkau yang menetapkan dan tidak ada yang menetapkan atas-Mu. Tidak akan hina orang yang Engkau lindungi, dan tidak akan mulia orang yang Engkau musuhi. Maha Berkah Engkau wahai Tuhan kami dan Maha Tinggi Engkau.':
      'O Allah, guide me among those You have guided. Grant me well-being among those You have granted well-being. Take care of me among those You take care of. Bless me in what You have given. Protect me from the evil of what You have decreed. You decree, and none decrees over You. Whoever You befriend is never humbled, and whoever You oppose is never honoured. Blessed are You, our Lord, and Exalted.',
  'Qunut Subuh adalah amalan yang dipakai dalam sebagian mazhab, termasuk praktik yang umum di Indonesia. Jika tidak mengamalkannya, lanjutkan ke sujud setelah i’tidal.':
      'Qunut in Fajr is practised in some schools of law, and is common in Indonesia. If you do not practise it, go on to prostration after standing up from bowing.',
  'Sujud': 'Prostration (Sujud)',
  'Sujud dengan tujuh anggota sujud dan tenang, lalu baca tasbih sujud.':
      'Prostrate on the seven parts of the body and remain still, then say the glorification of prostration.',
  'Maha Suci Tuhanku Yang Maha Tinggi dan segala puji bagi-Nya.':
      'Glory be to my Lord, the Most High, and praise be to Him.',
  'Umumnya dibaca tiga kali atau lebih. Perbanyak doa saat sujud bila memungkinkan.':
      'Usually said three times or more. Make plenty of dua in prostration when you can.',
  'Duduk Antara Dua Sujud': 'Sitting Between the Two Prostrations',
  'Duduk dengan tenang di antara dua sujud.':
      'Sit still and calm between the two prostrations.',
  'Ya Tuhanku, ampunilah aku, rahmatilah aku, cukupkanlah aku, angkatlah derajatku, berilah aku rezeki, petunjuk, kesehatan, dan maafkanlah aku.':
      'My Lord, forgive me, have mercy on me, mend me, raise me, provide for me, guide me, grant me well-being and pardon me.',
  'Tahiyat Awal': 'First Tashahhud',
  'Duduk tasyahud awal pada salat yang memiliki lebih dari dua rakaat.':
      'Sit for the first tashahhud in prayers of more than two rak’ahs.',
  'Segala penghormatan, keberkahan, salawat, dan kebaikan adalah milik Allah. Semoga keselamatan, rahmat Allah, dan berkah-Nya tercurah kepadamu wahai Nabi. Semoga keselamatan tercurah kepada kami dan hamba-hamba Allah yang saleh. Aku bersaksi bahwa tidak ada tuhan selain Allah, dan aku bersaksi bahwa Muhammad adalah utusan Allah.':
      'All greetings, blessings, prayers and good things belong to Allah. Peace be upon you, O Prophet, and the mercy of Allah and His blessings. Peace be upon us and upon the righteous servants of Allah. I bear witness that there is no god but Allah, and I bear witness that Muhammad is the Messenger of Allah.',
  'Tahiyat Akhir': 'Final Tashahhud',
  'Duduk tasyahud akhir sebelum salam, lalu baca tasyahud dan salawat.':
      'Sit for the final tashahhud before the salam, and recite the tashahhud and the salawat.',
  'Segala penghormatan, keberkahan, salawat, dan kebaikan adalah milik Allah. Semoga keselamatan, rahmat Allah, dan berkah-Nya tercurah kepada Nabi. Semoga keselamatan tercurah kepada kami dan hamba-hamba Allah yang saleh. Aku bersaksi bahwa tidak ada tuhan selain Allah, dan aku bersaksi bahwa Muhammad adalah utusan Allah. Ya Allah, limpahkanlah salawat dan keberkahan kepada Nabi Muhammad dan keluarga Nabi Muhammad sebagaimana Engkau melimpahkannya kepada Nabi Ibrahim dan keluarga Nabi Ibrahim. Sesungguhnya Engkau Maha Terpuji lagi Maha Mulia.':
      'All greetings, blessings, prayers and good things belong to Allah. Peace be upon the Prophet, and the mercy of Allah and His blessings. Peace be upon us and upon the righteous servants of Allah. I bear witness that there is no god but Allah, and I bear witness that Muhammad is the Messenger of Allah. O Allah, send prayers and blessings upon Muhammad and the family of Muhammad, as You sent them upon Ibrahim and the family of Ibrahim. Truly You are Praiseworthy, Glorious.',
  'Setelah tahiyat akhir, boleh membaca doa perlindungan sebelum salam sesuai hafalan.':
      'After the final tashahhud you may recite a supplication for protection before the salam, as you have memorised it.',
  'Salam': 'Closing Salam',
  'Akhiri salat dengan salam ke kanan dan ke kiri.':
      'End the prayer by giving salam to the right and then to the left.',
  'Semoga keselamatan dan rahmat Allah tercurah kepada kalian.':
      'Peace and the mercy of Allah be upon you.',

  // After the prayer
  'Istighfar': 'Istighfar',
  'Aku memohon ampun kepada Allah.': 'I seek the forgiveness of Allah.',
  'Tasbih': 'Tasbih',
  'Maha Suci Allah.': 'Glory be to Allah.',
  'Tahmid': 'Tahmid',
  'Segala puji bagi Allah.': 'All praise is for Allah.',
  'Takbir': 'Takbir',
};
