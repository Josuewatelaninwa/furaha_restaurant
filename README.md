# Furaha Restaurant

Application Android du personnel de Furaha Restaurant : service en salle, cuisine, caisse et administration. Une seule app, avec un espace par rôle.

Elle s'appuie sur l'API Laravel du projet `restaurant-api` : routes REST sous `/api/v1`, et temps réel avec Reverb à partir de l'étape F3.

## Prérequis

- Flutter 3.50 et Dart 3.14. Vérifiez avec `flutter --version`.
- Un émulateur Android, ou un téléphone sous Android 7.0 ou plus récent.
- Le backend `restaurant-api` démarré (voir son README).

## Configuration

L'app ne contient aucune adresse de serveur en dur : elle la reçoit au lancement, par `--dart-define`.

1. Copiez `config/dev.example.json` en `config/dev.json`. Ce fichier vous est propre et n'est pas versionné (voir `.gitignore`).
2. Réglez `API_BASE_URL` :
   - **Émulateur Android :** `http://10.0.2.2:8000/api/v1`. Depuis l'émulateur, `10.0.2.2` désigne le PC.
   - **Vrai téléphone :** `http://IP_DU_PC:8000/api/v1`, avec l'adresse IP du PC donnée par `ipconfig`. Le PC et le téléphone doivent être sur le même Wi-Fi, et le port 8000 doit être autorisé dans le pare-feu Windows (réseau privé).
3. Démarrez le backend en écoutant sur toutes les interfaces réseau, pour qu'un téléphone puisse le joindre :
   ```
   php artisan serve --host=0.0.0.0 --port=8000
   ```

| Variable | Exemple | Rôle | Étape |
|---|---|---|---|
| `API_BASE_URL` | `http://10.0.2.2:8000/api/v1` | adresse de l'API | F1 |
| `REVERB_APP_KEY` | valeur de `REVERB_APP_KEY` du backend | clé **publique** de Reverb ; jamais `REVERB_APP_SECRET` | F3 |
| `REVERB_HOST` | `10.0.2.2` | hôte du serveur Reverb (par défaut : celui de l'API) | F3 |
| `REVERB_PORT` | `8080` | port de Reverb (8080 par défaut) | F3 |
| `REVERB_SCHEME` | `ws` | `ws` en développement, `wss` en production | F3 |
| `RESTAURANT_CURRENCY` | `USD` | devise des prix (`USD` ou `CDF`), la même que `RESTAURANT_CURRENCY` du backend | F10 |
| `RESTAURANT_OTHER_CURRENCY` | `CDF` | autre devise acceptée à la caisse (vide : aucune) | F10 |
| `RESTAURANT_TIMEZONE` | `Africa/Lubumbashi` | fuseau du restaurant (UTC+2) : les heures affichées suivent ce fuseau, pas le réglage du téléphone | F10 |

Sans `API_BASE_URL`, l'app affiche un écran qui explique quoi faire. Sans `REVERB_APP_KEY`, l'app fonctionne sans temps réel : les listes se mettent à jour en les tirant vers le bas.

### Temps réel

1. Démarrez Reverb dans le dossier du backend, en écoutant sur toutes les interfaces :
   ```
   php artisan reverb:start --host=0.0.0.0 --port=8080
   ```
2. Copiez la valeur de `REVERB_APP_KEY` (la clé publique) du `.env` du backend dans `config/dev.json`. Pour Chrome, faites de même dans `config/web.json` (modèle : `config/web.example.json`), puis lancez « Furaha (Chrome + temps réel) ».
3. Sur un vrai téléphone, autorisez aussi le port 8080 dans le pare-feu Windows.

Sans connexion temps réel, un bandeau l'indique en bas de l'écran ; l'app se reconnecte seule, puis recharge les listes.

## Lancer l'app

- **VS Code :** dans « Exécuter et déboguer », choisissez la configuration « Furaha (dev) », puis appuyez sur F5.
- **Terminal :**
  ```
  flutter run --dart-define-from-file=config/dev.json
  ```

En debug, l'app peut joindre le serveur en HTTP simple, grâce à la configuration réseau de `android/app/src/debug/`. La version finale (release) exigera HTTPS.

## Installer l'app sur un téléphone

Pour une démonstration, construisez l'APK « profile » : rapide comme la version finale, et il accepte le HTTP simple du réseau local.
1. Dans `config/dev.json`, `API_BASE_URL` et `REVERB_HOST` contiennent l'adresse du PC qui fait tourner le backend. Avec le point d'accès mobile de Windows (Paramètres › Réseau et Internet › Point d'accès mobile), cette adresse est toujours `192.168.137.1` : le téléphone se connecte au point d'accès du PC, où qu'on soit.
2. Construisez l'APK :
   ```
   flutter build apk --profile --dart-define-from-file=config/dev.json
   ```
3. Le fichier est créé dans `build/app/outputs/flutter-apk/app-profile.apk`. Copiez-le sur le téléphone (câble USB, Bluetooth, WhatsApp…), puis ouvrez-le. Android demande d'autoriser l'installation depuis cette source.
4. Sur le PC, lancez le backend pour qu'il accepte le réseau : `php artisan serve --host=0.0.0.0 --port=8000` et `php artisan reverb:start --host=0.0.0.0 --port=8080`. Dans son `.env`, `APP_URL` doit valoir `http://192.168.137.1:8000` (liens des QR codes et photos des plats). Autorisez PHP dans le pare-feu Windows (réseaux privés).

L'app ne parle jamais directement à la base de données : elle passe toujours par l'API, qui vérifie qui demande quoi (rôle, droits), puis lit ou écrit dans la base. Ouvrir la base aux téléphones exposerait toutes les données.

Les versions debug et profile acceptent le HTTP simple du réseau local. La version finale se construit avec `flutter build apk --release`. Elle demande :
- une API en HTTPS (`API_BASE_URL` en `https://…`, et `REVERB_SCHEME` à `wss`) ;
- pour le Play Store, une clé de signature, créée une fois et gardée hors du dépôt, comme un mot de passe.

## Dépannage

| Message ou symptôme | Que vérifier |
|---|---|
| « Impossible de joindre le serveur… » | Le backend tourne avec `--host=0.0.0.0`. `API_BASE_URL` contient la bonne adresse IP. Le téléphone et le PC sont sur le même Wi-Fi. Le port 8000 est autorisé dans le pare-feu. |
| « Votre session a expiré. Reconnectez-vous. » | Le token a expiré ou a été révoqué : reconnectez-vous. |
| Bandeau « Temps réel interrompu… » | Reverb tourne (`php artisan reverb:start --host=0.0.0.0 --port=8080`). `REVERB_APP_KEY` est la bonne. Le port 8080 est autorisé. |
| Aucune notification en temps réel, sans bandeau | `REVERB_APP_KEY` est absente de `config/dev.json` : l'app fonctionne alors sans temps réel. |
| Un PDF ne s'affiche pas | Lisez le message affiché : il vient de l'API (par exemple, un reçu n'existe que pour une commande payée). |
| Photo d'un plat barrée (icône « image indisponible ») | L'adresse de la photo vient de l'API, construite avec l'adresse que l'app appelle : vérifiez que `API_BASE_URL` est joignable et que le lien `public/storage` existe côté backend (`php artisan storage:link`, à faire par la session backend). |
| « Format non accepté » ou « Cette photo pèse… » | Le serveur n'accepte que des photos JPG, PNG ou WebP de 2 Mo au plus. L'app réduit déjà les photos à 1 600 px ; choisissez-en une autre. |

## Vérifier le code

```
flutter analyze
flutter test
```

- `flutter analyze` vérifie le code sans le lancer. Il doit afficher « No issues found! ».
- `flutter test` lance les tests automatiques. Tous doivent passer.

## Organisation du code

```
lib/
├── main.dart          point d'entrée : lit le thème mémorisé, puis lance l'app
├── app/               l'app elle-même : routeur, thèmes, widgets de la marque
├── core/              outils partagés : configuration, client HTTP, stockage du token
└── features/          une partie par domaine (auth, tables, commandes, cuisine, caisse, admin, affichage…)
    └── auth/
        ├── domain/        objets métier (User, UserRole)
        ├── data/          appels à l'API
        ├── application/   état de la session (Riverpod)
        └── presentation/  écrans
test/                  tests automatiques, rangés comme lib/
assets/                ressources graphiques (logo, icônes, police) : voir assets/README.md
```

## Photos et avatars

- **Photos des plats** : elles viennent de l'API (`image_url`). L'app ne les stocke pas : elle les affiche en miniature dans les listes, et en grand quand on touche une miniature (on agrandit en écartant deux doigts). Un plat sans photo affiche un emplacement avec une icône.
- **Envoyer une photo** (Administration → Menu → un plat) : « Choisir une photo » (galerie) ou « Prendre une photo » (appareil photo, sur téléphone). L'app réduit la photo à 1 600 px, vérifie les règles du serveur (JPG, PNG ou WebP, 2 Mo au plus), puis l'envoie avec le plat. L'API sait remplacer une photo, pas encore la retirer.
- **Catégories** : l'API ne leur donne pas d'image ; l'app montre la photo du premier plat de la catégorie qui en a une, sinon une icône.
- **Avatars du personnel** : les initiales sur une couleur de la charte (toujours la même pour une personne). L'API ne gère pas encore de photo de profil : une demande a été faite au backend.
- Les composants d'image sont rangés dans `lib/app/widgets/media/` (photo réseau, emplacement, visionneuse, avatar) et `lib/features/menu/presentation/widgets/menu_images.dart` (photo d'un plat, miniature, image d'une catégorie).

## Présentations personnalisables

Chaque liste peut s'afficher de plusieurs façons. Le bouton de présentation, en haut à droite de la liste (ou à droite du titre d'une section), propose seulement les présentations adaptées :

| Liste | Où | Présentations (la première : celle d'origine) |
|---|---|---|
| Plats | Menu de la cuisine et de l'administration, prise de commande | liste, cartes (grande photo, description), grille (tuiles avec photo) |
| Catégories | Administration → Menu → Catégories | liste, cartes, grille |
| Tables | Tables du serveur et de l'administration | cartes pour le serveur, liste pour l'administration ; plan de salle |
| Commandes | Commandes, file de la cuisine | cartes ; kanban (une colonne par statut, d'origine en cuisine) ; liste |
| Comptes | Administration → Comptes | liste, cartes, tableau |
| Paiements | Détail d'une commande, journal de caisse | liste, cartes, tableau |
| Historique | Détail d'une commande (« Suivi ») | chronologie, tableau |

- **Chacun son choix** : il est retenu pour le compte connecté, sur le téléphone, même après une déconnexion. Sur un téléphone partagé, chacun retrouve le sien.
- **Présentations par défaut** : l'administration choisit, pour chaque espace, la présentation proposée à ceux qui n'ont pas encore choisi (Mon compte → « Présentations par défaut de l'équipe »). Le choix personnel l'emporte toujours. « Mon compte → Revenir aux présentations par défaut » efface ses propres choix.
- **Rien d'autre ne change** : mêmes données, mêmes boutons, mêmes droits dans toutes les présentations.
- **Limites actuelles** : l'API ne garde pas encore ces réglages ; ils sont enregistrés sur chaque téléphone (`shared_preferences`). Le plan de salle range les tables par numéro, car l'API ne connaît pas leur position. Une demande a été faite au backend pour ces deux points.
- Le code est dans `lib/features/affichage/` : les présentations de chaque liste (`domain/display_mode.dart`), leur enregistrement (`data/`), le choix en cours (`application/`), le bouton, l'écran des présentations par défaut et les mises en page communes, kanban, grille, tableau (`presentation/`).

## Les espaces de l'app

Chaque rôle ouvre son propre espace après la connexion :

| Rôle | Espace | Onglets |
|---|---|---|
| serveur | Service en salle | Tables, Commandes, Appels |
| cuisinier | Cuisine | File, Menu (disponibilité des plats) |
| caissier | Caisse | Encaisser, Appels, Journal |
| admin | Administration | Bilan, Commandes, Menu, Tables, Comptes |

L'espace Administration réunit :
- **Bilan** : chiffre d'affaires, commandes, panier moyen, annulations, tables occupées, avec l'évolution par rapport à la période précédente ; ventes par jour (7 ou 30 jours) et plats les plus vendus ; raccourcis vers les appels et le rapport du jour (PDF) ;
- **Commandes** : toutes les commandes, avec toutes les actions (valider, annuler, encaisser, reçu…) ;
- **Menu** : plats (ajouter, modifier, supprimer, disponibilité) et catégories ;
- **Tables** : ajouter, modifier, supprimer, régénérer un QR code, planche PDF des QR codes à imprimer ;
- **Comptes** : comptes du personnel (rôle, activation, mot de passe). Par sécurité, l'app empêche un administrateur de désactiver ou de supprimer son propre compte.

## Identité visuelle

L'identité officielle de Furaha Restaurant est décrite dans [IDENTITE_VISUELLE.md](IDENTITE_VISUELLE.md) (quel logo où, couleurs, polices, interdits). En bref :
- logos officiels (horizontal, compact, symbole), en SVG dans `assets/brand/`, affichés avec `flutter_svg` : on ne les modifie ni ne les redessine jamais ;
- 5 couleurs : noir `#101010`, doré `#F59E0B` (sur fond sombre), doré foncé `#8A5A00` (texte doré sur fond clair), rouge `#D71920` (actions principales), blanc `#FFFFFF` ;
- polices : Fraunces semi-gras pour les titres et les grands chiffres, Manrope pour le reste (licence OFL, fournies avec l'app : elles marchent sans Internet) ;
- slogan provisoire : « La joie de bien manger, à chaque table. » (*furaha* signifie « joie » en swahili).

Toutes les ressources graphiques sont rangées dans `assets/`. Leur inventaire (rôle, origine, licence) est dans [assets/README.md](assets/README.md). Dans le code, chaque chose n'est écrite qu'une fois :
- les chemins des logos et des polices dans `lib/app/theme/brand_assets.dart` ;
- les 5 couleurs dans `lib/app/theme/brand_colors.dart` (les rares couleurs de statut hors palette dans `off_palette_colors.dart`) ;
- le logo à l'écran avec `BrandLogo` (horizontal, compact ou symbole), le nom de l'app et le slogan dans `lib/app/widgets/brand_widgets.dart`.

Le thème suit le réglage clair ou sombre du téléphone, et le logo prend la version qui convient au fond. Chacun peut aussi choisir Système, Clair ou Sombre dans l'app. Aucun écran n'écrit de couleur ni de police en dur : tout passe par `lib/app/theme`.

## Icône de l'app

L'icône est générée par le paquet de développement `flutter_launcher_icons`, à partir des images officielles de `assets/brand/furaha-icones` (configuration à la fin de `pubspec.yaml`, fond `#101010`). Pour la régénérer :
```
dart run flutter_launcher_icons
```

## Avancement

| Étape | Contenu | Branche | État |
|---|---|---|---|
| F1 | Socle : configuration, connexion, session, thème | `etape-f1-socle` | fusionnée |
| F2 | Service en salle : tables, menu, prise de commande | `etape-f2-serveur` | fusionnée |
| F3 | Commandes QR et appels, en temps réel | `etape-f3-qr-appels` | fusionnée |
| F4 | Cuisine : file des commandes en temps réel | `etape-f4-cuisine` | fusionnée |
| F5 | Caisse : encaissement, reçus PDF | `etape-f5-caisse` | fusionnée |
| F6 | Administration : statistiques, comptes, menu, tables, QR codes | `etape-f6-admin` | fusionnée |
| F7 | Finitions : identité visuelle propre, icône, erreurs réseau, tests | `etape-f7-finitions` | fusionnée |
| F8 | Images : photos des plats, visionneuse, envoi de photo, avatars | `etape-f8-images` | fusionnée |
| F9 | Présentations personnalisables : grille, cartes, liste, plan, kanban, tableau, chronologie | `etape-f9-presentations` | fusionnée |
| F10 | Restaurant : nom partout, devises (dollar, franc congolais), fuseau de Lubumbashi, cartes QR à imprimer | `etape-f10-restaurant` | fusionnée |
