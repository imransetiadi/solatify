import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/islamic_tips/data/datasources/islamic_tip_local_data_source.dart';

void main() {
  test('tips cite the source that holds their wording', () async {
    final tips = await const IslamicTipLocalDataSourceImpl().getIslamicTips();
    String refOf(String title) =>
        tips.firstWhere((tip) => tip.title == title).reference;

    // "Qiyam al-layl is the habit of the righteous": Tirmidzi 3549.
    expect(refOf('Pentingnya Shalat Malam'), 'HR. At-Tirmidzi 3549');
    // "I am as My servant thinks of Me": Bukhari 7405, Muslim.
    expect(refOf('Husnuzan'), 'HR. Bukhari 7405 & Muslim');
    // Istighfar and provision: QS Nuh 10-12.
    expect(refOf('Istighfar'), 'QS. Nuh: 10-12');
    // "Allah does not burden a soul beyond its capacity": Al-Baqarah 286.
    expect(refOf('Sabar Dalam Cobaan'), contains('QS. Al-Baqarah: 286'));
    // Wudu before sleeping: Bukhari 247, Muslim.
    expect(refOf('Wudhu Sebelum Tidur'), 'HR. Bukhari 247 & Muslim');
  });
}
