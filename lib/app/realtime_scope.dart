import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/router.dart';
import 'package:furaha_restaurant/core/network/json_reader.dart';
import 'package:furaha_restaurant/core/realtime/realtime_client.dart';
import 'package:furaha_restaurant/features/admin/data/stats_repository.dart';
import 'package:furaha_restaurant/features/appels/application/call_sounds.dart';
import 'package:furaha_restaurant/features/appels/data/service_calls_repository.dart';
import 'package:furaha_restaurant/features/appels/domain/service_call.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/caisse/data/caisse_repository.dart';
import 'package:furaha_restaurant/features/commandes/application/orders_controllers.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/reservations/application/reservations_controller.dart';
import 'package:furaha_restaurant/features/reservations/data/reservations_repository.dart';
import 'package:furaha_restaurant/features/reservations/domain/reservation.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';
import 'package:material_ui/material_ui.dart';

/// Une notification à montrer au membre du personnel.
class RealtimeNotice {
  const RealtimeNotice(this.message, {this.route});

  final String message;

  /// Écran à ouvrir avec le bouton « Voir » (aucun bouton si `null`).
  final String? route;
}

/// Décide si un message temps réel mérite une notification pour [user].
///
/// Fonction « pure » (ni réseau ni écran), testée à part :
/// - serveur et admin : nouvelle commande passée par QR code, à valider ;
/// - serveur : une de ses commandes est prête ;
/// - cuisine : une commande arrive en cuisine ;
/// - caisse : une commande servie est à encaisser ;
/// - serveur, caisse et admin : une table appelle ou demande l'addition ;
/// - serveur et admin : un client demande une réservation par QR code.
RealtimeNotice? noticeFor(RealtimeEvent event, User user) {
  final role = user.role;
  switch (event.name) {
    case 'commande.creee' || 'commande.statut-modifie':
      final order = _tryParse(
        () => Order.fromJson(event.data.requireMap('commande')),
      );
      if (order == null) {
        return null;
      }
      final route = AppRoutes.rolesWithOrders.contains(role)
          ? AppRoutes.order(role, order.id)
          : null;
      final created = event.name == 'commande.creee';
      if (created &&
          order.statut == OrderStatus.aValider &&
          (role == UserRole.serveur || role == UserRole.admin)) {
        return RealtimeNotice(
          'Nouvelle commande par QR code · ${order.title}',
          route: route,
        );
      }
      if (!created &&
          order.statut == OrderStatus.prete &&
          role == UserRole.serveur &&
          order.serveurId == user.id) {
        return RealtimeNotice('Commande prête · ${order.title}', route: route);
      }
      if (!created &&
          order.statut == OrderStatus.servie &&
          role == UserRole.caissier) {
        return RealtimeNotice('À encaisser · ${order.title}', route: route);
      }
      if (order.statut == OrderStatus.enAttente &&
          role == UserRole.cuisinier &&
          (created ||
              event.data['ancien_statut'] == OrderStatus.aValider.apiValue)) {
        return RealtimeNotice(
          'Nouvelle commande en cuisine · ${order.title}',
          route: route,
        );
      }
      return null;
    case 'appel.cree':
      final call = _tryParse(
        () => ServiceCall.fromJson(event.data.requireMap('appel')),
      );
      if (call == null || role == UserRole.cuisinier) {
        return null;
      }
      return RealtimeNotice(
        call.notice,
        route: AppRoutes.rolesWithCalls.contains(role)
            ? AppRoutes.calls(role)
            : null,
      );
    case reservationCreatedEvent:
      final reservation = _tryParse(
        () => Reservation.fromJson(event.data.requireMap('reservation')),
      );
      // Une réservation saisie par un collègue ne mérite pas d'alerte :
      // seules les demandes des clients (QR code) sont à traiter.
      if (reservation == null ||
          reservation.origine != ReservationOrigin.qr ||
          !AppRoutes.rolesWithReservations.contains(role)) {
        return null;
      }
      return RealtimeNotice(
        'Demande de réservation · ${reservation.summary}',
        route: AppRoutes.reservations(role, pending: true),
      );
    default:
      return null;
  }
}

T? _tryParse<T>(T Function() parse) {
  try {
    return parse();
  } on FormatException {
    return null;
  }
}

/// Écoute le temps réel pour toute l'app : met à jour les listes, affiche
/// les notifications et fait sonner les appels des tables.
///
/// Placé au-dessus de toutes les pages (MaterialApp.builder) : il reste
/// actif quel que soit l'écran ouvert.
class RealtimeScope extends ConsumerWidget {
  const RealtimeScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..listen(realtimeEventsProvider, (_, next) {
        if (next case AsyncData(:final value)) {
          _onEvent(context, ref, value);
        }
      })
      // Navigateur : proposer « Activer les sons » en début de session.
      ..listen(soundUnlockPromptProvider, (_, show) {
        // Après l'image en cours : on ne modifie pas l'affichage pendant
        // qu'il se construit.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) {
            return;
          }
          final messenger = ScaffoldMessenger.of(context);
          if (show) {
            _showSoundUnlock(messenger, ref);
          } else {
            messenger.hideCurrentMaterialBanner();
          }
        });
      });
    return child;
  }

  void _onEvent(BuildContext context, WidgetRef ref, RealtimeEvent event) {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }
    _refresh(ref, event);
    // Le son d'un nouvel appel (une seule fois par appel, jamais pour la
    // cuisine ni si le réglage « Sons des appels » est coupé).
    ref.read(callSoundAlertsProvider).onEvent(event);
    final notice = noticeFor(event, user);
    if (notice != null) {
      _show(context, ref, notice);
    }
  }

  /// Recharge ce que le message rend obsolète.
  static void _refresh(WidgetRef ref, RealtimeEvent event) {
    final name = event.name;
    final ordersChanged =
        name.startsWith('commande.') || name == RealtimeEvent.reconnectedName;
    final callsChanged =
        name.startsWith('appel.') || name == RealtimeEvent.reconnectedName;
    final reservationsChanged =
        name.startsWith('reservation.') ||
        name == RealtimeEvent.reconnectedName;
    if (ordersChanged) {
      ref
        ..invalidate(ordersListProvider)
        ..invalidate(pendingQrOrdersCountProvider)
        ..invalidate(servedOrdersCountProvider)
        ..invalidate(tablesProvider)
        // Le bilan de l'administration et le journal de caisse (rechargés
        // seulement s'ils sont affichés) : un paiement fait passer une
        // commande à « payée ».
        ..invalidate(dashboardProvider)
        ..invalidate(paymentsSummaryProvider)
        ..invalidate(paymentsListProvider);
      _updateDetail(ref, event);
    }
    if (callsChanged) {
      ref
        ..invalidate(serviceCallsProvider)
        ..invalidate(pendingCallsCountProvider);
    }
    if (reservationsChanged) {
      // Les listes de réservations se mettent à jour seules, sans
      // requête (ReservationsListController écoute les messages). Seuls
      // la pastille (demandes à confirmer, toutes dates) et les tables
      // prises d'un jour sont relus : deux petites requêtes, et seulement
      // s'ils sont affichés.
      ref
        ..invalidate(pendingReservationsCountProvider)
        ..invalidate(dayBookingsProvider);
      // Après une coupure, des messages ont pu être manqués : on recharge.
      if (name == RealtimeEvent.reconnectedName) {
        ref.invalidate(reservationsProvider);
      }
    }
  }

  /// Le détail ouvert d'une commande se met à jour sans nouvel appel.
  static void _updateDetail(WidgetRef ref, RealtimeEvent event) {
    if (event.name == 'commande.supprimee') {
      final id = event.data['commande_id'];
      if (id is int && ref.read(orderDetailProvider(id).exists)) {
        ref.invalidate(orderDetailProvider(id));
      }
      return;
    }
    final json = event.data['commande'];
    if (json is! Map<String, dynamic>) {
      if (event.name == RealtimeEvent.reconnectedName) {
        ref.invalidate(orderDetailProvider);
      }
      return;
    }
    final order = _tryParse(() => Order.fromJson(json));
    if (order != null && ref.read(orderDetailProvider(order.id).exists)) {
      ref.read(orderDetailProvider(order.id).notifier).replace(order);
    }
  }

  static void _show(
    BuildContext context,
    WidgetRef ref,
    RealtimeNotice notice,
  ) {
    final route = notice.route;
    final router = ref.read(routerProvider);
    unawaited(HapticFeedback.mediumImpact());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(notice.message),
        duration: const Duration(seconds: 6),
        // Avec un bouton, un message resterait affiché par défaut : on le
        // laisse disparaître seul, comme les autres.
        persist: false,
        action: route == null
            ? null
            : SnackBarAction(
                label: 'Voir',
                onPressed: () => router.push(route),
              ),
      ),
    );
  }
}

/// Le bandeau « Activer les sons », en haut de l'écran : le navigateur
/// bloque le son tant que l'utilisateur n'a pas touché la page.
void _showSoundUnlock(ScaffoldMessengerState messenger, WidgetRef ref) {
  final controller = ref.read(soundUnlockPromptProvider.notifier);
  messenger
    ..hideCurrentMaterialBanner()
    ..showMaterialBanner(
      MaterialBanner(
        leading: const Icon(Icons.volume_up_outlined),
        content: const Text(
          'Votre navigateur bloque les sons tant que vous n’avez pas touché '
          'la page. Activez-les pour entendre les appels des tables.',
        ),
        actions: [
          TextButton(
            onPressed: controller.dismiss,
            child: const Text('Plus tard'),
          ),
          TextButton(
            onPressed: () => unawaited(controller.unlock()),
            child: const Text('Activer les sons'),
          ),
        ],
      ),
    );
}

/// Bandeau discret affiché quand la connexion temps réel est perdue.
class RealtimeStatusBanner extends ConsumerWidget {
  const RealtimeStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(realtimeStatusProvider).value;
    if (status != RealtimeStatus.offline) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(
              Icons.wifi_off,
              size: 18,
              color: theme.colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Temps réel interrompu, reconnexion en cours. Tirez une liste '
                'vers le bas pour l’actualiser.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
