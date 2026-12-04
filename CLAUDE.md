# Furaha Restaurant — frontend Flutter

## Contexte
- App Android du personnel de Furaha Restaurant : admin, serveur, cuisinier, caissier. Une seule app, un espace par rôle. Android d'abord.
- Flutter 3.50.0, Dart 3.14.0. Material vient du paquet material_ui : importer package:material_ui/material_ui.dart, jamais package:flutter/material.dart (déprécié depuis 3.47). Traductions : GlobalMaterialLocalizations.delegates de material_ui.
- Backend de référence, en lecture seule : C:\Users\Dekens\Desktop\restaurant-api (Laravel 13, API REST /api/v1, Reverb). Une autre session Claude s'en occupe. En cas de doute sur le contrat, lire son code au lieu de supposer : routes/api.php, app/Http/Resources/Api, app/Http/Requests/Api, app/Enums/OrderStatus.php, app/Events, routes/channels.php. Documentation interactive : http://127.0.0.1:8000/docs/api quand le backend tourne.
- Josué développe le projet et apprend en construisant.

## Règles de travail (non négociables)
1. Répondre en français, de façon très explicite et pédagogique : pour chaque fichier, commande ou paquet, expliquer ce que c'est et pourquoi on en a besoin.
2. Ne jamais modifier restaurant-api ni lancer de commande qui écrit dans sa base (migrate, migrate:fresh, db:seed…). La lecture est autorisée.
3. Git : depuis le 4 décembre 2026, Josué a confié Git et GitHub à Claude (une branche par étape, commits, push, fusion dans main). Après chaque étape, lui résumer ce qui a été fait (voir « Git »).
4. Paquets : accord général de Josué depuis le 4 décembre 2026. Avant d'en installer un, vérifier sa dernière version et sa compatibilité avec Dart 3.14 et material_ui (pub.dev, essai à blanc), puis expliquer son rôle.
5. Une étape à la fois, dans l'ordre du plan. Le 4 décembre 2026, Josué a donné le feu vert pour toutes les étapes restantes (F2 à F7).
6. Secrets : jamais REVERB_APP_SECRET, APP_KEY ni mot de passe dans le code, les logs ou les réponses. Ne pas afficher le .env du backend. Les identifiants des comptes de démonstration restent hors du code : Josué les tape dans l'app.
7. Si l'API ne fournit pas ce dont un écran a besoin, ou si le code backend contredit le contrat, ne pas contourner : s'arrêter et rédiger un bloc « DEMANDE AU BACKEND ».
8. Flutter évolue vite : vérifier la documentation actuelle (pub.dev, sources des paquets dans le cache pub) plutôt que se fier à sa mémoire.

## Plan
F1 Socle (configuration, client API, connexion/déconnexion, token sécurisé, redirection par rôle, identifiant et nom de l'app) · F2 Serveur (tables, menu, prise de commande, mes commandes) · F3 Commandes QR à valider et appels, en temps réel · F4 Cuisine (file en temps réel) · F5 Caisse (encaissement, reçus PDF) · F6 Admin (statistiques, comptes, menu, tables, QR codes) · F7 Finitions (erreurs réseau, icône, tests) · F8 Images (photos des plats, visionneuse, envoi de photo, avatars) · F9 Présentations personnalisables (grille, cartes, liste, plan, kanban, tableau, chronologie).
Chaque étape se termine par flutter analyze et flutter test au vert, puis commit, push et fusion dans main, et un résumé pour Josué.

## Avancement
- F1 Socle : fusionnée dans main (branche etape-f1-socle).
- F2 Service en salle : fusionnée dans main (branche etape-f2-serveur). Onglets Tables et Commandes (SpaceShell), prise de commande (OrderEditorScreen : menu, panier, notes, à emporter), détail avec actions selon le rôle (OrderStatus.nextFor), modification des plats d'une commande en attente. Montants affichés sans devise en attendant la demande n° 2.
- F3 Commandes QR et appels : fusionnée dans main (branche etape-f3-qr-appels). Temps réel (lib/core/realtime : PusherRealtimeClient, DioChannelAuthorizationDelegate, realtimeEventsProvider), RealtimeScope dans MaterialApp.builder (rafraîchit les listes, met à jour le détail ouvert, notifications avec « Voir »), onglet Appels (ServiceCallsScreen), filtre « À valider », pastilles (pendingQrOrdersCountProvider, pendingCallsCountProvider), bandeau si connexion perdue. AppRoutes.rolesWithOrders et rolesWithCalls contiennent désormais tous les rôles concernés (admin compris depuis F6).
- F4 Cuisine : fusionnée dans main (branche etape-f4-cuisine). /cuisine redirige vers /cuisine/commandes : file (KitchenQueueScreen, OrdersQuery perPage 100, deux sections ou deux colonnes dès 840 px, attente en rouge après 20 min, bouton de l'étape suivante) et onglet Menu (MenuAvailabilityScreen, PATCH /menu-items/{id}/availability, retour en arrière si refus).
- F5 Caisse : fusionnée dans main (branche etape-f5-caisse). /caisse redirige vers /caisse/commandes (OrdersScreen avec OrdersFilter.forCaisse), onglets Encaisser, Appels, Journal (CashJournalScreen, GET /payments/summary, rapport PDF GET /reports/cash). Détail : « Encaisser » (servie, caisse/admin) et « Voir le reçu » (payée, tous sauf cuisine). PaymentScreen : montants en centimes (parseAmountInCents), montant_recu en espèces seulement, paiements partiels, 409/422 affichés. PDF : requestBytes (relit les erreurs JSON), PdfViewerScreen maison + PdfTools (printing : raster, layoutPdf, sharePdf ; jamais PdfPreview, qui dépend de l'ancien flutter/material).
- F6 Administration : fusionnée dans main (branche etape-f6-admin). /admin redirige vers /admin/tableau-de-bord. AdminShell : Bilan (DashboardScreen : GET /stats/summary, /stats/sales-by-day, /stats/top-items en parallèle ; périodes Aujourd'hui, 7 et 30 jours ; raccourcis appels et rapport du jour GET /reports/daily), Commandes (OrdersScreen, tout le détail), Menu (MenuAvailabilityScreen(editable: true) + CategoriesScreen), Tables (TablesAdminScreen : CRUD, régénération du QR code, planche PDF GET /tables/qr-codes), Comptes (StaffScreen : CRUD /users, password_confirmation). Appels de l'admin : /admin/appels en plein écran. Formulaires : FormDialog et confirmAction (lib/app/widgets/form_dialog.dart). L'app empêche l'admin de changer son rôle, de se désactiver ou de se supprimer (l'API ne le bloque pas). Pas de suppression de commande (l'annulation suffit) ni d'image de plat (il faudrait image_picker).
- F7 Finitions : fusionnée dans main (branche etape-f7-finitions). Identité visuelle provisoire propre à Furaha (logo, slogan, icônes ; plus rien de Dream Company), ressources centralisées (assets/README.md, BrandAssets), icônes Android, iOS et web (flutter_launcher_icons ; ios: false ensuite, car l'outil modifie à tort project.pbxproj), nom et description de la version web, tests de coupure réseau, README (installation sur téléphone, dépannage).
- F8 Images : fusionnée dans main (branche etape-f8-images). Composants centralisés dans lib/app/widgets/media (NetworkPhoto : BoxFit.cover, décodage à la taille affichée, fondu, emplacement si absente ou en erreur, repli <img> sur le web ; ImagePlaceholder ; PhotoViewerScreen et showPhotoViewer : InteractiveViewer, fond noir ; UserAvatar : initiales, couleurs AvatarColors) et lib/features/menu/presentation/widgets/menu_images.dart (DishPhoto, DishThumbnail, CategoryCover = photo du premier plat illustré). Miniatures dans la disponibilité, le menu de l'admin, la prise de commande et les catégories ; avatars dans les comptes, leur formulaire et « Mon compte ». Envoi de la photo d'un plat (image_picker via PhotoPicker, réduite à 1 600 px, MenuPhotoRules : JPG/PNG/WebP reconnus par signature, 2 048 Ko) en multipart, POST + _method=PATCH pour une modification. Pas de retrait de photo ni de photo de profil (demandes n° 3 et 4).
- F9 Présentations : fusionnée dans main (branche etape-f9-presentations). lib/features/affichage : DisplayMode (liste, cartes, grille, tableau, plan, kanban, chronologie), DisplayModule (plats, catégories, tables, commandes, comptes, paiements, historique, chacun avec ses seules présentations et celle d'origine par rôle : originalFor), DisplayPreferences (choix par compte > défaut du rôle fixé par l'admin > origine), SharedPreferencesDisplayStore (clés affichage.compte.<id>.<liste> et affichage.role.<rôle>.<liste>, lues dans main.dart avant le premier affichage), displayModeProvider(module), DisplayModeButton (PopupMenuButton, tooltip « Présentation des … »), DefaultDisplaysScreen (/admin/presentations, depuis Mon compte), layouts.dart (GroupedCollection en slivers, KanbanBoard, MasonryColumns, WideTable, SectionHeader). Vues : TablesView + TablePlan, OrderListTile, KitchenListTile, DishCard / DishGridTile (dish_views.dart), CategoryEntry, StaffView, PaymentsView (détail d'une commande et journal : GET /payments, 100 plus récents), OrderHistoryView (historyOf, « Payée » = dernier paiement). Dans les tests : testOverrides(displayStore: FakeDisplayStore(DisplayPreferences(...))).
- Mettre cette section à jour à la fin de chaque étape.

## Git (confié à Claude depuis le 4 décembre 2026)
- Dépôt : https://github.com/Josuewatelaninwa/furaha_restaurant (branche principale : main).
- Une branche par étape, créée depuis main à jour : etape-f1-socle, etape-f2-serveur, etape-f3-qr-appels, etape-f4-cuisine, etape-f5-caisse, etape-f6-admin, etape-f7-finitions, etape-f8-images, etape-f9-presentations.
- En fin d'étape, quand flutter analyze et flutter test sont au vert : git add -A, git commit (message « Fn : … » terminé par la ligne Co-Authored-By de Claude), git push -u origin <branche>, puis git switch main, git merge --no-ff <branche> et git push origin main. gh (GitHub CLI) n'est pas installé : pas de pull request pour l'instant.
- Identité Git locale de ce dépôt : Josuewatelaninwa, avec son adresse e-mail noreply GitHub (déjà réglée par git config dans ce dépôt). Ne pas la modifier.

## Commandes utiles
- flutter pub get : installe les paquets listés dans pubspec.yaml.
- flutter analyze : doit afficher « No issues found! » (les simples « info » comptent aussi).
- flutter test : tous les tests au vert.
- flutter run --dart-define-from-file=config/dev.json, ou F5 dans VS Code (configuration « Furaha (dev) »).
- Piège Windows : `flutter pub add paquet:^1.2.3` perd le ^, car cmd.exe le supprime. Écrire la contrainte à la main dans pubspec.yaml.

## Décisions prises
- Gestion d'état : Riverpod (flutter_riverpod 3), sans génération de code.
- Paquets installés en F1 : flutter_riverpod, dio, flutter_secure_storage, go_router, shared_preferences. intl n'a pas été retenu (formatters écrits à la main dans lib/core/format). Installé en F3 : dart_pusher_channels ^1.3.1 (client Pusher en Dart pur, compatible web). Installé en F5 : printing ^5.15.1 (rendu, impression et partage des PDF). Installé en F7 : flutter_launcher_icons ^0.14.4 (dev_dependencies, génération des icônes). Installé en F8 : image_picker ^1.2.4 (galerie et appareil photo ; derrière l'interface PhotoPicker, FakePhotoPicker dans les tests ; clés NSCameraUsageDescription et NSPhotoLibraryUsageDescription dans ios/Runner/Info.plist).
- Nom affiché : « Furaha Restaurant ». Identifiant Android : com.furaha.restaurant (applicationId et namespace), définitif une fois l'app publiée.
- Configuration par --dart-define, jamais d'adresse IP en dur : fichier config/dev.json (non versionné, modèle config/dev.example.json). API_BASE_URL dès F1 ; REVERB_HOST (par défaut l'hôte de l'API), REVERB_PORT (8080), REVERB_SCHEME (ws, ou http/https/wss), REVERB_APP_KEY (clé publique, recopiée par Josué : Claude ne lit pas le .env) en F3. Sans REVERB_APP_KEY, pas de temps réel. Chrome : config/web.json (modèle config/web.example.json), lancement « Furaha (Chrome + temps réel) ».
- HTTP non chiffré autorisé seulement en debug : android/app/src/debug/AndroidManifest.xml pointe vers res/xml/network_security_config.xml (l'attribut usesCleartextTraffic est déprécié à partir d'Android 17). La release passera en HTTPS.
- Structure : lib/app (navigation, thème, widgets de la marque), lib/core (client API, stockage du token, configuration, temps réel), lib/features/<domaine> (auth, tables, commandes, cuisine, caisse, appels, admin), chacun découpé en domain / data / application / presentation ; test/ rangé comme lib/.
- Session : token Sanctum chiffré (flutter_secure_storage, android:allowBackup="false"). Un 401 sur une requête qui portait un token ramène à la connexion avec « Votre session a expiré. Reconnectez-vous. ». Une coupure réseau ne déconnecte jamais.
- Messages d'erreur : quand l'API envoie un message, l'afficher tel quel. L'app n'écrit son propre texte que si le serveur n'a rien dit (réseau, délai, réponse illisible). Pour une 422, afficher les erreurs sous les champs, pas le message général de Laravel.
- Textes de l'app : en français, avec vouvoiement, apostrophe typographique ’ et guillemets « » avec espaces insécables. Libellés d'espaces non genrés : Administration, Service en salle, Cuisine, Caisse.
- Outils partagés déplacés en F6 dans lib/core/format : api_date.dart (DateRangeKey, apiDate) et amount_input.dart (parseAmountInCents, amountForInput), réexportés par la caisse ; formatters.dart gagne formatInteger, formatPercent, formatDay et quoted (guillemets « » avec espaces insécables).
- Tests : sans paquet de test. Les faux objets (faux serveur HTTP, faux stockages, fausse galerie FakePhotoPicker, JSON de l'API : orderJson, menuItemJson(imageUrl:), tableJson, pageJson) sont dans test/helpers/fakes.dart. Dans les tests, Image.network reçoit toujours une erreur 400 (règle de flutter_test) : vérifier l'adresse de l'image (NetworkImage.url), pas son affichage. Toujours ProviderScope(retry: noAutomaticRetry) dans l'app et les tests. find.byTooltip ne trouve pas les bulles des onglets (NavigationDestination : excludeFromSemantics) : vérifier la pastille (texte dans NavigationBar). Écrans longs : agrandir la fenêtre de test (tester.view.physicalSize) ; un test à 360 px de large détecte les débordements.
- Adresses : lib/app/routes.dart (AppRoutes.orders(role), order(role, id), editOrder, newTableOrder, newTakeawayOrder). Les écrans de commande s'ouvrent sur le navigateur racine, par-dessus les onglets.
- Fins de ligne : .gitattributes impose LF (CRLF pour .bat, .cmd, .ps1).
- Nommage : code en anglais (User, AuthController), champs JSON tels que l'API les nomme (nom, actif, role), textes affichés en français.

## Identité visuelle (provisoire, propre à Furaha Restaurant)
- Règle (Josué, 4 décembre 2026) : aucune ressource de Dream Company, ni logo, ni photo, ni texte (slogan compris). Uniquement des images créées pour le projet ou libres de droits, inventoriées dans assets/README.md (rôle, origine, licence). Toutes les ressources graphiques sont dans assets/ (branding/logo, branding/icon, fonts ; plus tard images/photos et images/illustrations).
- Polices : Poppins Light, Regular, Medium, Bold (assets/fonts, licence OFL), déclarées dans pubspec.yaml.
- Logo provisoire : assets/branding/logo/furaha_logo.png (assiette orange, bord noir, F en Poppins Bold), dessiné pour le projet ; widget BrandLogo. Chemins des images : lib/app/theme/brand_assets.dart (BrandAssets), seul endroit où ils sont écrits. Icônes de l'app : sources 1024 × 1024 dans assets/branding/icon, générées par flutter_launcher_icons (configuration à la fin de pubspec.yaml).
- Couleurs (charte provisoire, conservées) : fond #0D0D0D, orange #F28C1B, rouge #D8202A, blanc #FFFFFF, gris #DDDDDD et #E8E8E8, pêche #FFD9A0, doré #E9B43A, bleu #1F5ED8. Définies une seule fois dans lib/app/theme/brand_colors.dart.
- Thèmes clair et sombre (lib/app/theme/app_theme.dart). L'app suit le réglage du téléphone ; chacun peut choisir Système / Clair / Sombre (ThemeModeSelector), choix mémorisé sur l'appareil (shared_preferences).
- Contraste (WCAG AA) :
  - en mode clair, l'orange des textes est #A65400 (5,4:1) ; #F28C1B reste pour les boutons et les fonds ;
  - bouton principal : fond #F28C1B, texte noir, dans les deux modes ;
  - erreurs : #FF6B6B en sombre, #D8202A en clair ;
  - le rouge sur noir ne sert qu'aux grands éléments ; sur le bandeau rouge, le petit texte est blanc.
- Graisses : Bold pour les titres, Medium pour les surtitres, libellés et boutons, Light pour les paragraphes (bodyLarge), Regular pour le texte courant.
- Graphiques (F6) : couleurs dans lib/app/theme/chart_colors.dart, vérifiées avec le validateur de palettes du skill dataviz : barres #CC6A0A en clair et #E07B12 en sombre (l'orange #F28C1B n'atteint que 2,5:1 sur fond clair), vert de hausse #1E7B34 / #5CC97A, baisse = couleur d'erreur. Toujours une flèche et un signe avec la couleur. Barres dessinées à la main (dashboard_widgets.dart), sans paquet de graphiques.
- Motifs (lib/app/widgets/brand_widgets.dart) : titre en deux tons (TwoToneTitle), surtitre orange en capitales espacées (KickerLabel), bandeau rouge avec le slogan provisoire « La joie de bien manger, à chaque table. » (BrandFooterBand, BrandTexts.slogan), coins arrondis de 12. À venir : puces rouges, encadrés à bordure orange.
- Aucune couleur ni police en dur dans les écrans : tout passe par le thème (lib/app/theme).

## Temps réel (Reverb, protocole Pusher)
- Connexion WebSocket : ws://HOTE:8080/app/REVERB_APP_KEY?protocol=7
- Canaux privés. Autorisation : POST /api/v1/broadcasting/auth, en-têtes Authorization: Bearer TOKEN et Accept: application/json, corps socket_id + channel_name, réponse {auth}.
- private-commandes : tout le personnel actif. private-appels : admin, serveur, caissier. Le cuisinier ne s'abonne pas à private-appels (il recevrait un 403).
- Événements, noms exacts : commande.creee {commande}, commande.modifiee {commande}, commande.statut-modifie {commande, ancien_statut}, commande.supprimee {commande_id, table_id, statut}, appel.cree {appel}, appel.traite {appel}. « commande » et « appel » ont la même forme que les réponses REST.
- Les messages manqués pendant une coupure ne sont pas renvoyés : à chaque reconnexion, recharger les listes par l'API.
- Aucune notification quand l'app est fermée. Firebase viendra plus tard.

## Communiquer avec la session backend
Josué fait le relais. Quand il manque quelque chose côté API, écrire :

DEMANDE AU BACKEND
- Étape et écran :
- Route ou événement concerné :
- Ce qui manque ou ne correspond pas :
- Exemple de JSON attendu :

La session backend répond par un bloc « RÉPONSE DU BACKEND », que Josué colle dans la conversation.

Demandes déjà rédigées (Josué les transmet ; mettre à jour à chaque réponse) :
- n° 1 (non bloquante) : messages en anglais (429 « Too Many Attempts. », 404, 500) et throttle de /login compté par adresse IP.
- n° 2 (nécessaire en F2) : exposer la devise et le fuseau horaire, par exemple GET /api/v1/restaurant.
- n° 3 (F8, photos de profil) : champ photo_url dans UserResource (/login, /me, /users), routes d'envoi et de suppression de la photo (par l'admin pour tout compte, par chacun pour le sien). UserAvatar a déjà un paramètre imageUrl.
- n° 4 (F8, non bloquante) : retirer la photo d'un plat sans la remplacer (par exemple supprimer_image: true dans PATCH /menu-items/{id}).
- n° 5 (F9, non bloquante) : garder les présentations côté serveur (choix de chacun et défauts par rôle, par exemple GET/PUT /me/preferences et GET/PUT /settings/display-defaults), et donner la position des tables sur le plan (position_x, position_y dans RestaurantTableResource, modifiables par l'admin). En attendant : réglages enregistrés sur chaque appareil, plan rangé par numéro.
