import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/commandes/domain/order.dart';
import 'package:furaha_restaurant/features/commandes/domain/order_draft.dart';
import 'package:furaha_restaurant/features/menu/domain/menu.dart';

import '../../helpers/fakes.dart';

void main() {
  group('Order.fromJson', () {
    test('lit une commande complète', () {
      final order = Order.fromJson(
        orderJson(
          id: 7,
          items: [orderLineJson(quantite: 3, note: 'Sans piment')],
          total: 37.5,
          montantPaye: 10,
        ),
      );

      expect(order.id, 7);
      expect(order.type, OrderType.surPlace);
      expect(order.statut, OrderStatus.enAttente);
      expect(order.title, 'Table 1');
      expect(order.serveurNom, 'Amani Test');
      expect(order.itemCount, 3);
      expect(order.items.single.note, 'Sans piment');
      expect(order.total, 37.5);
      expect(order.resteAPayer, 27.5);
      expect(order.createdAt, DateTime.utc(2026, 12, 3, 8, 30));
      expect(order.canEditItems, isTrue);
      expect(order.fromQrCode, isFalse);
    });

    test('à emporter : le titre reprend le nom du client', () {
      final order = Order.fromJson(
        orderJson(type: 'emporter', tableId: null, nomClient: 'Mme Kalala'),
      );
      expect(order.title, 'À emporter · Mme Kalala');
      expect(order.tableId, isNull);
    });

    test('relations absentes : la commande reste lisible', () {
      final json = orderJson()
        ..remove('table')
        ..remove('serveur')
        ..remove('items')
        ..remove('payments');
      final order = Order.fromJson(json);
      expect(order.items, isEmpty);
      expect(order.title, 'Sur place');
    });

    test('statut inconnu : erreur de format', () {
      expect(
        () => Order.fromJson(orderJson(statut: 'perdue')),
        throwsFormatException,
      );
    });
  });

  group('OrderStatus.nextFor (copie des règles du backend)', () {
    test('serveur', () {
      expect(OrderStatus.aValider.nextFor(UserRole.serveur), [
        OrderStatus.enAttente,
        OrderStatus.annulee,
      ]);
      expect(OrderStatus.enAttente.nextFor(UserRole.serveur), [
        OrderStatus.annulee,
      ]);
      expect(OrderStatus.enPreparation.nextFor(UserRole.serveur), isEmpty);
      expect(OrderStatus.prete.nextFor(UserRole.serveur), [OrderStatus.servie]);
      expect(OrderStatus.servie.nextFor(UserRole.serveur), isEmpty);
    });

    test('cuisinier', () {
      expect(OrderStatus.aValider.nextFor(UserRole.cuisinier), isEmpty);
      expect(OrderStatus.enAttente.nextFor(UserRole.cuisinier), [
        OrderStatus.enPreparation,
      ]);
      expect(OrderStatus.enPreparation.nextFor(UserRole.cuisinier), [
        OrderStatus.prete,
      ]);
      expect(OrderStatus.prete.nextFor(UserRole.cuisinier), isEmpty);
    });

    test('admin : peut aussi annuler aux étapes suivantes', () {
      expect(OrderStatus.enPreparation.nextFor(UserRole.admin), [
        OrderStatus.prete,
        OrderStatus.annulee,
      ]);
      expect(OrderStatus.servie.nextFor(UserRole.admin), [OrderStatus.annulee]);
      expect(OrderStatus.payee.nextFor(UserRole.admin), isEmpty);
    });

    test('caissier : aucune transition (le paiement passe par la caisse)', () {
      for (final status in OrderStatus.values) {
        expect(status.nextFor(UserRole.caissier), isEmpty);
      }
    });

    test('libellés des boutons', () {
      expect(
        OrderStatus.aValider.actionLabel(OrderStatus.enAttente),
        'Valider la commande',
      );
      expect(
        OrderStatus.aValider.actionLabel(OrderStatus.annulee),
        'Refuser la commande',
      );
      expect(
        OrderStatus.prete.actionLabel(OrderStatus.servie),
        'Marquer comme servie',
      );
    });
  });

  group('OrderDraft', () {
    const poulet = MenuItem(
      id: 1,
      nom: 'Poulet braisé',
      prix: 12.5,
      disponible: true,
    );
    const jus = MenuItem(id: 2, nom: 'Jus', prix: 2, disponible: true);

    test('ajouter, augmenter, diminuer, retirer', () {
      var draft = const OrderDraft().add(poulet).add(poulet).add(jus);
      expect(draft.lines, hasLength(2));
      expect(draft.quantityOf(1), 2);
      expect(draft.itemCount, 3);
      expect(draft.total, 27);

      draft = draft.decrement(2);
      expect(draft.quantityOf(2), 0);
      expect(draft.lines, hasLength(1));

      draft = draft.remove(1);
      expect(draft.isEmpty, isTrue);
    });

    test('respecte la quantité maximale', () {
      var draft = const OrderDraft().add(poulet);
      for (var i = 0; i < 60; i++) {
        draft = draft.increment(1);
      }
      expect(draft.quantityOf(1), OrderDraft.maxQuantity);
    });

    test('note : coupée à 255 caractères, absente si vide', () {
      var draft = const OrderDraft().add(poulet).add(jus);
      draft = draft.setNote(1, '  Bien cuit  ').setNote(2, 'x' * 300);
      expect(draft.lines.last.note, hasLength(OrderDraft.maxNoteLength));
      expect(draft.toPayload().first, {
        'menu_item_id': 1,
        'quantite': 1,
        'note': 'Bien cuit',
      });

      draft = draft.setNote(1, '   ');
      expect(draft.toPayload().first, {'menu_item_id': 1, 'quantite': 1});
    });

    test('reprend les plats d’une commande existante', () {
      final order = Order.fromJson(
        orderJson(items: [orderLineJson(quantite: 2, note: 'Sans sel')]),
      );
      final draft = OrderDraft.fromOrder(order);
      expect(draft.quantityOf(1), 2);
      expect(draft.lines.single.nom, 'Poulet braisé');
      expect(draft.lines.single.note, 'Sans sel');
    });
  });
}
