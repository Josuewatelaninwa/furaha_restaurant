import 'package:furaha_restaurant/features/tables/domain/guest_wifi.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L'endroit où l'app retient le Wi-Fi des clients, d'une impression des
/// cartes QR à l'autre.
///
/// C'est une interface : l'app utilise [SharedPreferencesGuestWifiStore],
/// les tests un faux stockage en mémoire.
abstract interface class GuestWifiStore {
  Future<GuestWifi> load();
  Future<void> save(GuestWifi wifi);
}

/// Retient le Wi-Fi avec shared_preferences, sur cet appareil seulement.
/// Pas de chiffrement : ce mot de passe est imprimé sur les tables, à la
/// vue de tous les clients.
class SharedPreferencesGuestWifiStore implements GuestWifiStore {
  SharedPreferencesGuestWifiStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _nameKey = 'cartes_qr.wifi.nom';
  static const _passwordKey = 'cartes_qr.wifi.mot_de_passe';

  final SharedPreferencesAsync _preferences;

  @override
  Future<GuestWifi> load() async {
    try {
      return GuestWifi(
        name: await _preferences.getString(_nameKey) ?? '',
        password: await _preferences.getString(_passwordKey) ?? '',
      );
    } on Exception {
      // Lecture impossible : les cartes sont imprimées sans Wi-Fi.
      return const GuestWifi();
    }
  }

  @override
  Future<void> save(GuestWifi wifi) async {
    try {
      if (wifi.isEmpty) {
        await _preferences.remove(_nameKey);
        await _preferences.remove(_passwordKey);
        return;
      }
      await _preferences.setString(_nameKey, wifi.name.trim());
      await _preferences.setString(_passwordKey, wifi.password.trim());
    } on Exception {
      // Pas grave : le Wi-Fi vaut pour cette impression, sans être retenu.
    }
  }
}
