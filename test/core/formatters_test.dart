import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/core/config/restaurant_settings.dart';
import 'package:furaha_restaurant/core/format/amount_input.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';

void main() {
  group('formatMoney', () {
    test('dollars : milliers séparés, virgule décimale, symbole', () {
      expect(formatMoney(1234.5), '1${nbsp}234,50$nbsp\$');
      expect(formatMoney(1234567), '1${nbsp}234${nbsp}567,00$nbsp\$');
      expect(formatMoney(0), '0,00$nbsp\$');
      expect(formatMoney(999.999), '1${nbsp}000,00$nbsp\$');
      expect(formatMoney(-12.3), '-12,30$nbsp\$');
    });

    test('francs congolais : sans centimes, symbole FC', () {
      expect(
        formatMoney(35000, currency: Currency.cdf),
        '35${nbsp}000${nbsp}FC',
      );
      expect(
        formatMoney(2499.6, currency: Currency.cdf),
        '2${nbsp}500${nbsp}FC',
      );
      expect(formatAmount(1234.5), '1${nbsp}234,50');
      expect(amountForInput(1234.5), '1234,50');
      expect(amountForInput(35000.4, currency: Currency.cdf), '35000');
      // Pas de centimes en francs congolais : « 35000,50 » est refusé.
      expect(parseAmountInCents('35 000', currency: Currency.cdf), 3500000);
      expect(parseAmountInCents('35000,50', currency: Currency.cdf), isNull);
      expect(parseAmountInCents('12,505'), isNull);
      expect(amountExample(), '12,50');
      expect(amountExample(currency: Currency.cdf), '35000');
    });

    test('réglages : USD et CDF par défaut, valeurs inconnues signalées', () {
      expect(restaurantSettings.currency, Currency.usd);
      expect(restaurantSettings.otherCurrency, Currency.cdf);
      expect(Currency.fromCode(' cdf '), Currency.cdf);
      expect(Currency.fromCode('EUR'), isNull);
      expect(const RestaurantSettings().problems, isEmpty);
      expect(
        const RestaurantSettings(
          currencyCode: 'EUR',
          timeZoneName: 'Mars/Olympus',
        ).problems,
        hasLength(2),
      );
      // Même devise des deux côtés : pas d'« autre » devise.
      expect(
        const RestaurantSettings(otherCurrencyCode: 'USD').otherCurrency,
        isNull,
      );
    });
  });

  group('fuseau horaire', () {
    test('Lubumbashi par défaut (UTC+2), décalages écrits à la main', () {
      expect(restaurantSettings.timeZone.name, 'Africa/Lubumbashi');
      expect(restaurantSettings.timeZone.offsetLabel, 'UTC+02:00');
      expect(
        RestaurantTimeZone.fromName('Africa/Kinshasa')?.offset,
        const Duration(hours: 1),
      );
      expect(
        RestaurantTimeZone.fromName('UTC+03:00')?.offset,
        const Duration(hours: 3),
      );
      expect(
        RestaurantTimeZone.fromName('-04:30')?.offset,
        const Duration(hours: -4, minutes: -30),
      );
      expect(RestaurantTimeZone.fromName('demain'), isNull);
    });

    test('les heures sont celles du restaurant, pas du téléphone', () {
      // 22 h 30 à Lubumbashi le 3 décembre = 20 h 30 en heure universelle.
      final instant = DateTime.utc(2026, 12, 3, 20, 30);
      expect(formatTime(instant), '22:30');
      // Juste après minuit au restaurant, c'est déjà le 4.
      final night = DateTime.utc(2026, 12, 3, 22, 30);
      expect(restaurantWallTime(night).day, 4);
    });
  });

  group('dates', () {
    // Instants en heure universelle (UTC) : le restaurant est à UTC+2.
    final now = DateTime.utc(2026, 12, 3, 16);

    test('formatTime : heures et minutes sur deux chiffres', () {
      expect(formatTime(DateTime.utc(2026, 12, 3, 7, 5)), '09:05');
    });

    test('formatDateTime : aujourd’hui, hier, puis la date', () {
      expect(
        formatDateTime(DateTime.utc(2026, 12, 3, 12, 5), now: now),
        'aujourd’hui 14:05',
      );
      expect(
        formatDateTime(DateTime.utc(2026, 12, 2, 7, 30), now: now),
        'hier 09:30',
      );
      expect(
        formatDateTime(DateTime.utc(2026, 11, 28, 18), now: now),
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

  test('pourcentages, entiers, jours et guillemets à la française', () {
    expect(formatPercent(12.5, signed: true), '+12,5$nbsp%');
    expect(formatPercent(-5), '-5$nbsp%');
    expect(formatPercent(4.46), '4,5$nbsp%');
    expect(formatPercent(0, signed: true), '0$nbsp%');
    expect(formatInteger(125000), '125${nbsp}000');
    expect(formatInteger(999.6), '1${nbsp}000');
    expect(formatDay(DateTime(2026, 12, 3)), 'jeu. 3${nbsp}déc.');
    expect(quoted('Boissons'), '«${nbsp}Boissons$nbsp»');
  });
}
