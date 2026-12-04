import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/features/tables/data/guest_wifi_store.dart';
import 'package:furaha_restaurant/features/tables/domain/guest_wifi.dart';

final guestWifiStoreProvider = Provider<GuestWifiStore>(
  (ref) => SharedPreferencesGuestWifiStore(),
);

/// Le Wi-Fi des clients imprimé sur les cartes QR, retenu sur l'appareil.
class GuestWifiController extends AsyncNotifier<GuestWifi> {
  @override
  Future<GuestWifi> build() => ref.watch(guestWifiStoreProvider).load();

  /// Change le Wi-Fi (vide : plus de Wi-Fi sur les cartes) ; les cartes
  /// ouvertes se refont aussitôt.
  Future<void> save(GuestWifi wifi) async {
    final cleaned = GuestWifi(
      name: wifi.name.trim(),
      password: wifi.isEmpty ? '' : wifi.password.trim(),
    );
    state = AsyncData(cleaned);
    await ref.read(guestWifiStoreProvider).save(cleaned);
  }
}

final guestWifiProvider = AsyncNotifierProvider<GuestWifiController, GuestWifi>(
  GuestWifiController.new,
);
