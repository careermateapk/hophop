import 'package:flutter_test/flutter_test.dart';
import 'package:hophop/i18n.dart';
import 'package:hophop/widgets.dart';

void main() {
  test('rupees uses Indian grouping', () {
    expect(rupees(220), '₹220');
    expect(rupees(4860), '₹4,860');
    expect(rupees(1234567), '₹12,34,567');
  });
  test('time and days labels', () {
    expect(niceTime('07:30'), '7:30 AM');
    expect(niceTime('18:05'), '6:05 PM');
    expect(daysLabel('1111100'), 'Mon–Fri');
  });
  test('hindi falls back to english', () {
    I18n.lang = 'hi';
    expect(t('Home'), 'होम');
    expect(t('Something new'), 'Something new');
    I18n.lang = 'en';
  });
}
