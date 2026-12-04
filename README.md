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
└── features/          une partie par domaine (auth, puis tables, commandes, cuisine, caisse…)
    └── auth/
        ├── domain/        objets métier (User, UserRole)
        ├── data/          appels à l'API
        ├── application/   état de la session (Riverpod)
        └── presentation/  écrans
test/                  tests automatiques, rangés comme lib/
```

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

## Identité graphique

Les couleurs, les polices et les motifs viennent du Catalogue Dream Company v5 :
- police Poppins (Light, Regular, Medium, Bold), fournie dans `assets/fonts` sous licence libre OFL ;
- fond noir `#0D0D0D`, orange `#F28C1B`, rouge `#D8202A` ;
- titre en deux tons, surtitre orange en capitales espacées, bandeau rouge avec le slogan.

Le thème suit le réglage clair ou sombre du téléphone. Chacun peut aussi choisir Système, Clair ou Sombre dans l'app. Aucun écran n'écrit de couleur en dur : tout passe par `lib/app/theme`.

## Avancement

| Étape | Contenu | Branche | État |
|---|---|---|---|
| F1 | Socle : configuration, connexion, session, thème | `etape-f1-socle` | fusionnée |
| F2 | Service en salle : tables, menu, prise de commande | `etape-f2-serveur` | fusionnée |
| F3 | Commandes QR et appels, en temps réel | `etape-f3-qr-appels` | fusionnée |
| F4 | Cuisine : file des commandes en temps réel | `etape-f4-cuisine` | fusionnée |
| F5 | Caisse : encaissement, reçus PDF | `etape-f5-caisse` | fusionnée |
| F6 | Administration : statistiques, comptes, menu, tables, QR codes | `etape-f6-admin` | fusionnée |
| F7 | Finitions : erreurs réseau, icône, tests | `etape-f7-finitions` | à venir |
