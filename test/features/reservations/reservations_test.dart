import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furaha_restaurant/app/app.dart';
import 'package:furaha_restaurant/app/realtime_scope.dart';
import 'package:furaha_restaurant/app/router.dart';
import 'package:furaha_restaurant/core/format/api_date.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/realtime/realtime_client.dart';
import 'package:furaha_restaurant/core/riverpod_retry.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:furaha_restaurant/features/auth/domain/user.dart';
import 'package:furaha_restaurant/features/reservations/domain/reservation.dart';
import 'package:furaha_restaurant/features/tables/domain/restaurant_table.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

void main() {
  // Rappel : testNow = 3 décembre 2026, 9 h UTC = 11 h à Lubumbashi.
  group('le modèle', () {
    test('lit une réservation de l’API, à l’heure du restaurant', () {
      final reservation = Reservation.fromJson(reservationJson());
      expect(reservation.id, 12);
      expect(reservation.statut, ReservationStatus.demandee);
      expect(reservation.origine, ReservationOrigin.qr);
      expect(reservation.dateHeure, DateTime.utc(2026, 12, 3, 17, 30));
      expect(formatTime(reservation.dateHeure), '19:30');
      expect(reservation.tableLabel, 'Table à attribuer');
      expect(reservation.guestsLabel, '4 personnes');
      expect(
        reservation.summary,
        'Awa Mukendi, 4 personnes, jeu. 3${nbsp}déc. à 19:30',
      );

      final confirmed = Reservation.fromJson(
        reservationJson(statut: 'confirmee', tableId: 3, tableNumero: 4),
      );
      expect(confirmed.tableLabel, 'Table 4');
      expect(confirmed.statut.isActive, isTrue);
      expect(
        Reservation.fromJson(reservationJson(statut: 'honoree')).statut,
        ReservationStatus.honoree,
      );
    });

    test('un statut inconnu est une réponse inattendue', () {
      expect(
        () => Reservation.fromJson(reservationJson(statut: 'perdue')),
        throwsFormatException,
      );
    });

    test(
      'filtres : jour du restaurant et statuts séparés par des virgules',
      () {
        expect(
          reservationsQuery(reservationsFilter(day: restaurantToday(testNow))),
          {'date': '2026-12-03'},
        );
        expect(
          reservationsQuery(
            reservationsFilter(
              statuses: {
                ReservationStatus.confirmee,
                ReservationStatus.demandee,
              },
            ),
          ),
          {'statut': 'demandee,confirmee'},
        );
        expect(reservationsQuery(reservationsFilter()), isEmpty);
        // 23 h 30 UTC = 1 h 30 du matin à Lubumbashi : déjà le lendemain.
        expect(
          restaurantToday(DateTime.utc(2026, 12, 3, 23, 30)),
          DateTime.utc(2026, 12, 4),
        );
      },
    );

    test('date envoyée avec le décalage du restaurant, sans ambiguïté', () {
      final start = DateTime.utc(2026, 12, 20, 17, 30);
      expect(apiDateTime(start), '2026-12-20T19:30:00+02:00');
      final draft = ReservationDraft(
        nomClient: 'Awa',
        telephone: '0990000111',
        dateHeure: start,
        nombrePersonnes: 3,
        note: '',
      );
      // Sans table ni note : les champs ne sont pas envoyés.
      expect(draft.toJson(), {
        'nom_client': 'Awa',
        'telephone': '0990000111',
        'date_heure': '2026-12-20T19:30:00+02:00',
        'nombre_personnes': 3,
      });
    });

    test('heure proposée : dans une heure, à la demi-heure suivante', () {
      expect(
        suggestedReservationWallTime(testNow),
        DateTime.utc(2026, 12, 3, 12),
      );
      expect(
        suggestedReservationWallTime(DateTime.utc(2026, 12, 3, 9, 10)),
        DateTime.utc(2026, 12, 3, 12, 30),
      );
    });

    test('tables libres : même règle de chevauchement que le backend', () {
      Reservation booking(int id, String start, String end, {int table = 2}) =>
          Reservation.fromJson(
            reservationJson(
              id: id,
              statut: 'confirmee',
              tableId: table,
              dateHeure: start,
              finPrevue: end,
            ),
          );
      final start = DateTime.utc(2026, 12, 3, 17, 30); // 19:30
      final end = DateTime.utc(2026, 12, 3, 19, 30); // 21:30
      final booked = bookedTables(
        [
          // 18:30–20:30 : chevauche.
          booking(1, '2026-12-03T18:30:00+02:00', '2026-12-03T20:30:00+02:00'),
          // 17:30–19:30 : se termine quand l'autre commence, pas de conflit.
          booking(
            2,
            '2026-12-03T17:30:00+02:00',
            '2026-12-03T19:30:00+02:00',
            table: 5,
          ),
        ],
        start: start,
        end: end,
      );
      expect(booked.keys, [2]);

      const tables = [
        RestaurantTable(
          id: 1,
          numero: 1,
          capacite: 2,
          statut: TableStatus.libre,
        ),
        RestaurantTable(
          id: 2,
          numero: 2,
          capacite: 4,
          statut: TableStatus.libre,
        ),
        RestaurantTable(
          id: 3,
          numero: 3,
          capacite: 6,
          statut: TableStatus.libre,
        ),
      ];
      // La table 2 serait idéale, mais elle est prise : la 3.
      expect(bestTableFor(tables, 4, booked: {2})?.id, 3);
      expect(bestTableFor(tables, 4)?.id, 2);
      expect(bestTableFor(tables, 8), isNull);
      expect(
        tableChoiceLabel(tables[1], guests: 4, bookedBy: booked[2]),
        'Table 2 · 4 places, réservée 18:30–20:30',
      );
      expect(
        tableChoiceLabel(tables[0], guests: 4),
        'Table 1 · 2 places, trop petite',
      );
    });
    test('mise à jour sur place : remplacée, ajoutée ou retirée, sans '
        'doublon', () {
      final today = reservationsFilter(day: restaurantToday(testNow));
      final pendingToday = reservationsFilter(
        day: restaurantToday(testNow),
        statuses: {ReservationStatus.demandee},
      );
      final awa = Reservation.fromJson(reservationJson());
      final jean = Reservation.fromJson(
        reservationJson(
          id: 13,
          nomClient: 'Jean Kabila',
          dateHeure: '2026-12-03T12:00:00+02:00',
          finPrevue: '2026-12-03T14:00:00+02:00',
        ),
      );
      final awaConfirmed = Reservation.fromJson(
        reservationJson(statut: 'confirmee', tableId: 2),
      );

      // Déjà dans la liste : remplacée, à la même place.
      final updated = mergeReservation([jean, awa], awaConfirmed, today);
      expect(updated.map((r) => r.id), [13, 12]);
      expect(updated.last.statut, ReservationStatus.confirmee);
      // Reçue deux fois (réponse de l'API, puis message temps réel) : une
      // seule fois dans la liste.
      expect(mergeReservation(updated, awaConfirmed, today), hasLength(2));
      // Elle ne correspond plus au filtre « À confirmer » : retirée.
      expect(
        mergeReservation(
          [jean, awa],
          awaConfirmed,
          pendingToday,
        ).map((r) => r.id),
        [13],
      );
      // Nouvelle, et du jour : ajoutée dans l'ordre des heures.
      expect(mergeReservation([awa], jean, today).map((r) => r.id), [13, 12]);
      // 00:30 à Lubumbashi le 4 (22:30 UTC le 3) : pas « aujourd'hui ».
      final tomorrow = Reservation.fromJson(
        reservationJson(
          id: 40,
          dateHeure: '2026-12-04T00:30:00+02:00',
          finPrevue: '2026-12-04T02:30:00+02:00',
        ),
      );
      expect(mergeReservation([awa], tomorrow, today), [awa]);
      expect(mergeReservation([awa], tomorrow, reservationsFilter()), [
        awa,
        tomorrow,
      ]);
    });
  });

  group('rôles', () {
    test('seuls le serveur et l’admin écoutent les réservations', () {
      expect(channelsFor(UserRole.serveur), contains('private-reservations'));
      expect(channelsFor(UserRole.admin), contains('private-reservations'));
      expect(
        channelsFor(UserRole.cuisinier),
        isNot(contains('private-reservations')),
      );
      expect(
        channelsFor(UserRole.caissier),
        isNot(contains('private-reservations')),
      );
    });

    test('un serveur ne peut pas ouvrir les réservations de l’admin', () {
      final serveur = AuthAuthenticated(User.fromJson(userJson()));
      expect(redirectFor(serveur, '/admin/reservations'), AppRoutes.serveur);
      expect(redirectFor(serveur, '/serveur/reservations'), isNull);
    });

    test(
      'notification : demandes des clients seulement, pour qui les gère',
      () {
        final qr = RealtimeEvent(
          name: 'reservation.creee',
          data: {'reservation': reservationJson()},
        );
        final serveur = User.fromJson(userJson());
        final notice = noticeFor(qr, serveur);
        expect(
          notice?.message,
          'Demande de réservation · Awa Mukendi, 4 personnes, '
          'jeu. 3${nbsp}déc. à 19:30',
        );
        expect(notice?.route, '/serveur/reservations?filtre=a-confirmer');
        // Saisie par un collègue : pas d'alerte (la liste se met à jour).
        final byStaff = RealtimeEvent(
          name: 'reservation.creee',
          data: {'reservation': reservationJson(origine: 'personnel')},
        );
        expect(noticeFor(byStaff, serveur), isNull);
        expect(
          noticeFor(qr, User.fromJson(userJson(role: 'caissier'))),
          isNull,
        );
      },
    );
  });

  group('dans l’app', () {
    late FakeServer server;
    late FakeRealtimeClient realtime;

    /// Les réservations de la liste, les demandes (pastille) et celles
    /// qui bloquent une table (choix d'une table libre).
    var list = <Map<String, dynamic>>[];
    var pending = <Map<String, dynamic>>[];
    var bookings = <Map<String, dynamic>>[];

    setUp(() {
      list = [];
      pending = [];
      bookings = [];
      realtime = FakeRealtimeClient();
      server = FakeServer()
        ..on('GET', '/me', FakeResponse(200, {'data': userJson()}))
        ..on(
          'GET',
          '/tables',
          FakeResponse(200, {
            'data': [
              tableJson(id: 1, numero: 1, capacite: 2),
              tableJson(id: 2, numero: 2, capacite: 4),
              tableJson(id: 3, numero: 3, capacite: 6),
            ],
          }),
        )
        ..on('GET', '/orders', FakeResponse(200, pageJson(const [])))
        ..on('GET', '/service-calls', FakeResponse(200, pageJson(const [])))
        ..onRequest('GET', '/reservations', (request) {
          final query = request.queryParameters;
          if (query['statut'] == 'confirmee,honoree') {
            return FakeResponse(200, pageJson(bookings));
          }
          if (query['statut'] == 'demandee' && query['per_page'] == 1) {
            return FakeResponse(200, pageJson(pending));
          }
          return FakeResponse(200, pageJson(list));
        });
    });

    /// Les requêtes de la liste (ni la pastille ni les tables libres).
    List<Map<String, dynamic>> listQueries() => [
      for (final request in server.requestsTo('GET', '/reservations'))
        if (request.queryParameters['per_page'] == 100 &&
            request.queryParameters['statut'] != 'confirmee,honoree')
          request.queryParameters,
    ];

    Future<void> pumpApp(
      WidgetTester tester, {
      String role = 'serveur',
      double width = 800,
    }) async {
      tester.view
        ..physicalSize = Size(width, 1800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      server.on(
        'GET',
        '/me',
        FakeResponse(200, {'data': userJson(role: role)}),
      );
      await tester.pumpWidget(
        ProviderScope(
          retry: noAutomaticRetry,
          overrides: testOverrides(
            server: server,
            storage: FakeTokenStorage(validSession),
            realtime: realtime,
          ),
          child: const FurahaApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    Finder field(String label) => find.widgetWithText(TextField, label);

    testWidgets('onglet avec pastille, liste du jour, statuts et boutons', (
      tester,
    ) async {
      pending = [reservationJson(), reservationJson(id: 30)];
      list = [
        reservationJson(dateHeure: '2026-12-03T12:30:00+02:00'),
        reservationJson(
          id: 13,
          nomClient: 'Jean Kabila',
          statut: 'confirmee',
          origine: 'personnel',
          tableId: 2,
          dateHeure: '2026-12-03T13:00:00+02:00',
        ),
        reservationJson(
          id: 14,
          nomClient: 'Marie Ngoy',
          statut: 'honoree',
          tableId: 3,
          dateHeure: '2026-12-03T13:30:00+02:00',
        ),
        reservationJson(
          id: 15,
          nomClient: 'Paul Ilunga',
          statut: 'annulee',
          note: null,
          dateHeure: '2026-12-03T20:00:00+02:00',
        ),
      ];
      await pumpApp(tester);

      // La pastille compte les demandes à confirmer (toutes dates).
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );

      await tap(tester, tab('Réservations'));

      // Par défaut : les réservations du jour, tous statuts.
      expect(listQueries().last, {'date': '2026-12-03', 'per_page': 100});
      expect(find.text('Aujourd’hui'), findsOneWidget);
      expect(find.text('À confirmer (2)'), findsOneWidget);

      // Chaque statut a sa pastille.
      expect(find.text('À confirmer'), findsOneWidget);
      expect(find.text('Confirmée'), findsOneWidget);
      expect(find.text('Honorée'), findsOneWidget);
      expect(find.text('Annulée'), findsOneWidget);
      expect(find.text('Demandée par QR code'), findsWidgets);
      expect(find.text('Saisie par le personnel'), findsOneWidget);
      expect(find.text('Table 2'), findsNothing);
      expect(find.text('4 personnes · Table 2'), findsOneWidget);
      expect(find.text('«${nbsp}Anniversaire$nbsp»'), findsWidgets);

      // Les boutons suivent le statut : rien pour honorée et annulée.
      expect(find.text('Confirmer'), findsOneWidget);
      expect(find.text('Client arrivé'), findsOneWidget);
      expect(find.text('Annuler'), findsNWidgets(2));
      // Il est 11 h : aucune n'est en retard.
      expect(find.textContaining('Heure dépassée'), findsNothing);

      // Les filtres : un autre jour, puis un statut.
      await tap(tester, find.byTooltip('Jour suivant'));
      expect(find.text('Demain'), findsOneWidget);
      expect(listQueries().last, {'date': '2026-12-04', 'per_page': 100});
      await tap(tester, find.text('Confirmées'));
      expect(listQueries().last, {
        'date': '2026-12-04',
        'statut': 'confirmee',
        'per_page': 100,
      });
      await tap(tester, find.text('Toutes les dates'));
      expect(listQueries().last, {'statut': 'confirmee', 'per_page': 100});
    });

    testWidgets('formulaire invalide : rien n’est envoyé', (tester) async {
      await pumpApp(tester);
      await tap(tester, tab('Réservations'));
      await tap(tester, find.text('Nouvelle réservation'));

      await tap(tester, find.text('Enregistrer'));
      expect(find.text('Indiquez le nom de la réservation.'), findsOneWidget);
      expect(
        find.text('Indiquez un numéro de 6 à 15 chiffres.'),
        findsOneWidget,
      );
      await tester.enterText(field('Nom du client'), 'Awa Mukendi');
      await tester.enterText(field('Téléphone'), '0990');
      await tap(tester, find.text('Enregistrer'));
      expect(
        find.text('Indiquez un numéro de 6 à 15 chiffres.'),
        findsOneWidget,
      );
      expect(server.requestsTo('POST', '/reservations'), isEmpty);

      // Le nombre de personnes se règle avec − et + (de 1 à 20).
      expect(find.text('2'), findsOneWidget);
      await tap(tester, find.byTooltip('Retirer une personne'));
      expect(find.text('1'), findsOneWidget);
      final minus = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.remove_circle_outline),
          matching: find.byType(IconButton),
        ),
      );
      expect(minus.onPressed, isNull);
      for (var i = 0; i < 3; i++) {
        await tap(tester, find.byTooltip('Ajouter une personne'));
      }
      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('création : la date part avec le décalage du restaurant', (
      tester,
    ) async {
      server.on(
        'POST',
        '/reservations',
        FakeResponse(201, {
          'data': reservationJson(
            id: 40,
            origine: 'personnel',
            dateHeure: '2026-12-03T12:00:00+02:00',
            note: null,
          ),
        }),
      );
      await pumpApp(tester);
      await tap(tester, tab('Réservations'));
      await tap(tester, find.text('Nouvelle réservation'));

      // Heure proposée : il est 11 h au restaurant, donc 12:00.
      expect(find.text('12:00'), findsOneWidget);
      await tester.enterText(field('Nom du client'), '  Awa Mukendi ');
      await tester.enterText(field('Téléphone'), '+243 990 000 111');
      await tap(tester, find.byTooltip('Ajouter une personne'));
      await tap(tester, find.byTooltip('Ajouter une personne'));
      await tap(tester, find.text('Enregistrer'));

      final body =
          server.requestsTo('POST', '/reservations').single.data
              as Map<String, Object>;
      expect(body, {
        'nom_client': 'Awa Mukendi',
        'telephone': '+243 990 000 111',
        'date_heure': '2026-12-03T12:00:00+02:00',
        'nombre_personnes': 4,
      });
      expect(
        find.text(
          'Réservation enregistrée, à confirmer : Awa Mukendi, 4 personnes, '
          'jeu. 3${nbsp}déc. à 12:00.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('création refusée : erreurs de l’API sous les champs', (
      tester,
    ) async {
      server.on(
        'POST',
        '/reservations',
        const FakeResponse(422, {
          'message': 'The given data was invalid.',
          'errors': {
            'telephone': ['Le numéro de téléphone est invalide.'],
          },
        }),
      );
      await pumpApp(tester);
      await tap(tester, tab('Réservations'));
      await tap(tester, find.text('Nouvelle réservation'));
      await tester.enterText(field('Nom du client'), 'Awa');
      await tester.enterText(field('Téléphone'), '0990000111');
      await tap(tester, find.text('Enregistrer'));

      expect(find.text('Le numéro de téléphone est invalide.'), findsOneWidget);
      expect(find.text('The given data was invalid.'), findsNothing);
      expect(find.text('Nouvelle réservation'), findsWidgets);
    });

    testWidgets('confirmer : seule une table libre est proposée', (
      tester,
    ) async {
      list = [reservationJson()];
      // La table 2 (4 places, idéale) est prise de 18:30 à 20:30.
      bookings = [
        reservationJson(
          id: 20,
          statut: 'confirmee',
          tableId: 2,
          dateHeure: '2026-12-03T18:30:00+02:00',
          finPrevue: '2026-12-03T20:30:00+02:00',
        ),
      ];
      server.on(
        'PATCH',
        '/reservations/12/confirm',
        const FakeResponse(409, {
          'message':
              'La table n° 3 est déjà réservée sur un créneau qui chevauche '
              'celui-ci.',
        }),
      );
      await pumpApp(tester);
      await tap(tester, tab('Réservations'));
      await tap(tester, find.text('Confirmer'));

      expect(find.text('Confirmer la réservation'), findsOneWidget);
      // Proposée : la table 3, la plus petite table libre assez grande.
      expect(find.text('Table 3 · 6 places'), findsWidgets);
      final dialog = find.byType(AlertDialog);
      await tap(
        tester,
        find.descendant(of: dialog, matching: find.text('Confirmer')),
      );
      expect(server.requestsTo('PATCH', '/reservations/12/confirm').last.data, {
        'restaurant_table_id': 3,
      });
      // 409 : un collègue a été plus rapide. Le message de l'API s'affiche.
      expect(
        find.text(
          'La table n° 3 est déjà réservée sur un créneau qui chevauche '
          'celui-ci.',
        ),
        findsOneWidget,
      );

      server.on(
        'PATCH',
        '/reservations/12/confirm',
        FakeResponse(200, {
          'data': reservationJson(statut: 'confirmee', tableId: 3),
        }),
      );
      await tap(
        tester,
        find.descendant(of: dialog, matching: find.text('Confirmer')),
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text('Réservation de Awa Mukendi confirmée, table 3.'),
        findsOneWidget,
      );
    });

    testWidgets('annuler (avec confirmation) et marquer honorée', (
      tester,
    ) async {
      list = [
        reservationJson(statut: 'confirmee', tableId: 2),
        reservationJson(
          id: 13,
          nomClient: 'Jean Kabila',
          statut: 'confirmee',
          tableId: 3,
          dateHeure: '2026-12-03T20:00:00+02:00',
        ),
      ];
      server
        ..on(
          'PATCH',
          '/reservations/12/cancel',
          FakeResponse(200, {
            'data': reservationJson(statut: 'annulee', tableId: 2),
          }),
        )
        ..on(
          'PATCH',
          '/reservations/13/honor',
          FakeResponse(200, {
            'data': reservationJson(
              id: 13,
              nomClient: 'Jean Kabila',
              statut: 'honoree',
              tableId: 3,
            ),
          }),
        );
      await pumpApp(tester);
      await tap(tester, tab('Réservations'));

      await tap(tester, find.text('Annuler').first);
      expect(find.text('Annuler la réservation$nbsp?'), findsOneWidget);
      // « Garder » : rien n'est envoyé.
      await tap(tester, find.text('Garder'));
      expect(server.requestsTo('PATCH', '/reservations/12/cancel'), isEmpty);

      await tap(tester, find.text('Annuler').first);
      await tap(tester, find.text('Annuler la réservation'));
      expect(
        server.requestsTo('PATCH', '/reservations/12/cancel'),
        hasLength(1),
      );
      expect(find.text('Réservation de Awa Mukendi annulée.'), findsOneWidget);

      await tap(tester, find.text('Client arrivé').last);
      expect(
        server.requestsTo('PATCH', '/reservations/13/honor'),
        hasLength(1),
      );
      expect(find.text('Arrivée de Jean Kabila notée.'), findsOneWidget);
      // Le serveur peut enchaîner sur la commande de la table.
      expect(find.text('Prendre la commande'), findsOneWidget);
    });

    testWidgets('temps réel : bandeau, pastille, puis « Voir » les demandes', (
      tester,
    ) async {
      await pumpApp(tester);
      final before = server.requestsTo('GET', '/reservations').length;
      pending = [reservationJson()];
      list = [reservationJson()];

      realtime.emit('reservation.creee', {'reservation': reservationJson()});
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Demande de réservation · Awa Mukendi, 4 personnes, '
          'jeu. 3${nbsp}déc. à 19:30',
        ),
        findsOneWidget,
      );
      // La pastille a été rechargée.
      expect(server.requestsTo('GET', '/reservations').length, before + 1);
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      await tap(tester, find.text('Voir'));
      // Les demandes à confirmer, toutes dates.
      expect(listQueries().last, {'statut': 'demandee', 'per_page': 100});
      expect(find.text('Awa Mukendi'), findsOneWidget);
      expect(find.text('Confirmer'), findsOneWidget);
    });

    testWidgets('temps réel : statut changé par un collègue, liste à jour '
        'sans rechargement ni doublon', (tester) async {
      list = [
        reservationJson(),
        reservationJson(
          id: 13,
          nomClient: 'Jean Kabila',
          statut: 'confirmee',
          tableId: 3,
          dateHeure: '2026-12-03T20:00:00+02:00',
          finPrevue: '2026-12-03T22:00:00+02:00',
        ),
      ];
      await pumpApp(tester);
      await tap(tester, tab('Réservations'));
      final loads = listQueries().length;
      expect(find.text('Confirmer'), findsOneWidget);

      // Un collègue confirme la demande d'Awa, table 2.
      realtime.emit('reservation.statut-modifie', {
        'reservation': reservationJson(statut: 'confirmee', tableId: 2),
        'ancien_statut': 'demandee',
      });
      await tester.pumpAndSettle();

      expect(find.text('Awa Mukendi'), findsOneWidget);
      expect(find.text('4 personnes · Table 2'), findsOneWidget);
      expect(find.text('Confirmer'), findsNothing);
      expect(find.text('Client arrivé'), findsNWidgets(2));

      // Puis la réservation de Jean est annulée.
      realtime.emit('reservation.statut-modifie', {
        'reservation': reservationJson(
          id: 13,
          nomClient: 'Jean Kabila',
          statut: 'annulee',
          tableId: 3,
          dateHeure: '2026-12-03T20:00:00+02:00',
          finPrevue: '2026-12-03T22:00:00+02:00',
        ),
        'ancien_statut': 'confirmee',
      });
      await tester.pumpAndSettle();

      expect(find.text('Jean Kabila'), findsOneWidget);
      expect(find.text('Annulée'), findsOneWidget);
      expect(find.text('Client arrivé'), findsOneWidget);

      // Une réservation d'un autre jour n'entre pas dans la liste du jour.
      realtime.emit('reservation.statut-modifie', {
        'reservation': reservationJson(
          id: 40,
          nomClient: 'Fatou Banza',
          statut: 'confirmee',
          tableId: 1,
          dateHeure: '2026-12-05T19:00:00+02:00',
          finPrevue: '2026-12-05T21:00:00+02:00',
        ),
        'ancien_statut': 'demandee',
      });
      await tester.pumpAndSettle();
      expect(find.text('Fatou Banza'), findsNothing);

      // Aucun rechargement de la liste : tout s'est fait sur place.
      expect(listQueries(), hasLength(loads));
    });

    testWidgets('action sur ce téléphone puis message temps réel : une '
        'seule ligne', (tester) async {
      list = [reservationJson(statut: 'confirmee', tableId: 2)];
      final cancelled = reservationJson(statut: 'annulee', tableId: 2);
      server.on(
        'PATCH',
        '/reservations/12/cancel',
        FakeResponse(200, {'data': cancelled}),
      );
      await pumpApp(tester);
      await tap(tester, tab('Réservations'));
      final loads = listQueries().length;

      await tap(tester, find.text('Annuler'));
      await tap(tester, find.text('Annuler la réservation'));
      // Le même changement revient par le temps réel.
      realtime.emit('reservation.statut-modifie', {
        'reservation': cancelled,
        'ancien_statut': 'confirmee',
      });
      await tester.pumpAndSettle();

      expect(find.text('Awa Mukendi'), findsOneWidget);
      expect(find.text('Annulée'), findsOneWidget);
      expect(listQueries(), hasLength(loads));
    });

    testWidgets('admin : un onglet de plus, icônes seules sur téléphone', (
      tester,
    ) async {
      server
        ..on('GET', '/stats/summary', FakeResponse(200, statsSummaryJson()))
        ..on(
          'GET',
          '/stats/sales-by-day',
          FakeResponse(200, salesByDayJson(const [1, 2, 3])),
        )
        ..on('GET', '/stats/top-items', FakeResponse(200, topItemsJson()));
      pending = [reservationJson()];
      list = [reservationJson()];
      await pumpApp(tester, role: 'admin', width: 360);

      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.destinations, hasLength(6));
      expect(bar.labelBehavior, NavigationDestinationLabelBehavior.alwaysHide);
      // Raccourci du bilan : les demandes à confirmer.
      await tap(tester, find.text('1 demande à confirmer'));
      expect(listQueries().last, {'statut': 'demandee', 'per_page': 100});
      expect(find.text('Confirmer'), findsOneWidget);
    });

    for (final role in ['cuisinier', 'caissier']) {
      testWidgets('$role : pas d’onglet Réservations, aucune requête', (
        tester,
      ) async {
        await pumpApp(tester, role: role);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(tab('Réservations'), findsNothing);
        expect(find.byIcon(Icons.event_note_outlined), findsNothing);
        expect(server.requestsTo('GET', '/reservations'), isEmpty);
      });
    }
  });
}
