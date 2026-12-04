import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';

void main() {
  group('formatMoney', () {
    test('sépare les milliers et met une virgule décimale', () {
      expect(formatMoney(1234.5), '1${nbsp}234,50');
      expect(formatMoney(1234567), '1${nbsp}234${nbsp}567,00');
      expect(formatMoney(0), '0,00');
      expect(formatMoney(999.999), '1${nbsp}000,00');
    });

    test('montants négatifs et devise', () {
      expect(formatMoney(-12.3), '-12,30');
      expect(formatMoney(2500, currency: 'CDF'), '2${nbsp}500,00${nbsp}CDF');
      expect(formatMoney(5, currency: ''), '5,00');
    });
  });

  group('dates', () {
    final now = DateTime(2026, 12, 3, 18);

    test('formatTime : heures et minutes sur deux chiffres', () {
      expect(formatTime(DateTime(2026, 12, 3, 9, 5)), '09:05');
    });

    test('formatDateTime : aujourd’hui, hier, puis la date', () {
      expect(
        formatDateTime(DateTime(2026, 12, 3, 14, 5), now: now),
        'aujourd’hui 14:05',
      );
      expect(
        formatDateTime(DateTime(2026, 12, 2, 9, 30), now: now),
        'hier 09:30',
      );
      expect(
        formatDateTime(DateTime(2026, 11, 28, 20), now: now),
        '28/11 20:00',
      );
    });

    test('formatElapsed : instant, minutes, heures', () {
      expect(formatElapsed(now, now: now), 'à l’instant');
      expect(
        formatElapsed(now.subtract(const Duration(minutes: 7)), now: now),
        '7 min',
      );
      expect(
        formatElapsed(now.subtract(const Duration(minutes: 65)), now: now),
        '1 h 05',
      );
    });
  });
}
