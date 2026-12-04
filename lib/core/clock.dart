import 'package:flutter_riverpod/flutter_riverpod.dart';

/// L'heure actuelle. Les tests la remplacent par une heure fixe.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// L'heure, rafraîchie toutes les 30 secondes : les « depuis 5 min » des
/// écrans avancent tout seuls.
final tickingNowProvider = StreamProvider.autoDispose<DateTime>((ref) {
  final clock = ref.watch(clockProvider);
  return Stream.periodic(const Duration(seconds: 30), (_) => clock());
});
