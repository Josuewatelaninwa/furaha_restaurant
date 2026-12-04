import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';

/// Vrai si [url] ne s'ouvre que sur l'ordinateur où tourne le backend
/// (localhost, 127.0.0.1, 0.0.0.0, ::1) ou dans l'émulateur Android
/// (10.0.2.2) : le téléphone d'un client ne pourra pas l'ouvrir.
///
/// Le backend fabrique les liens des QR codes avec son APP_URL : c'est
/// elle qu'il faut corriger.
bool isLocalOnlyUrl(String url) {
  final host = Uri.tryParse(url.trim())?.host.toLowerCase() ?? '';
  return host == 'localhost' ||
      host.endsWith('.localhost') ||
      host.startsWith('127.') ||
      host == '0.0.0.0' ||
      host == '::1' ||
      host == '10.0.2.2';
}

/// Le premier lien de QR code de [tables] qu'un client ne pourra pas
/// ouvrir (voir [isLocalOnlyUrl]), ou `null` s'il n'y en a aucun.
String? firstLocalOnlyQrUrl(Iterable<RestaurantTable> tables) {
  for (final table in tables) {
    if (table.qrUrl case final url? when isLocalOnlyUrl(url)) {
      return url;
    }
  }
  return null;
}
