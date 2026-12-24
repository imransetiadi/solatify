import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/utils/decimal_text.dart';

void main() {
  test('Indonesian writes a comma, English a point', () {
    for (final (value, id, en) in [
      (0, '0,0', '0.0'),
      (4.76, '4,8', '4.8'),
      (12.04, '12,0', '12.0'),
      (295.16, '295,2', '295.2'),
    ]) {
      expect(oneDecimal(value, isEnglish: false), id);
      expect(oneDecimal(value, isEnglish: true), en);
    }
  });
}
