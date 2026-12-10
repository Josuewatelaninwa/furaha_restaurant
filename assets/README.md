# Ressources graphiques de Furaha Restaurant

Toutes les ressources graphiques de l'app sont rangées ici. Les règles d'usage de la marque (quel logo où, couleurs, polices, interdits) sont dans [`IDENTITE_VISUELLE.md`](../IDENTITE_VISUELLE.md), à la racine du projet.

Côté code, les chemins des fichiers sont écrits une seule fois, dans `lib/app/theme/brand_assets.dart`. Les 5 couleurs de la marque sont dans `lib/app/theme/brand_colors.dart`. Les écrans affichent le logo avec le widget `BrandLogo` (`lib/app/widgets/brand_widgets.dart`).

## Organisation

```
assets/
├── brand/                   identité visuelle officielle : NE JAMAIS modifier,
│   │                        renommer, déplacer ni redessiner ces fichiers
│   ├── furaha-logos/
│   │   ├── horizontal/            logo horizontal, 4 versions (SVG + PNG)   → SVG embarqués
│   │   ├── compact/               logo compact, 4 versions (SVG + PNG)      → SVG embarqués
│   │   └── */avec-fond/           versions sur fond noir ou blanc           (non embarquées)
│   └── furaha-icones/
│       ├── symbole/               symbole seul, 4 versions (SVG + PNG)      → SVG embarqués
│       ├── application/           icône 1024 px, icône Google Play 512 px   (flutter_launcher_icons)
│       ├── android-adaptative/    premier plan et silhouette de l'icône adaptative (flutter_launcher_icons)
│       └── android-mipmap/, web/, petites-tailles/   icônes prêtes à l'emploi (non utilisées par l'app)
├── fonts/                   Fraunces, Manrope et leurs licences OFL
├── sounds/                  sons des appels des tables (WAV)              → embarqué
└── README.md                ce fichier
```

Seuls les 12 fichiers SVG des logos sont embarqués : `pubspec.yaml` les déclare un par un. Déclarer leurs dossiers ferait aussi entrer les PNG voisins (environ 760 Ko) dans l'app, qui ne s'en sert pas. Un test (`test/app/brand_logo_test.dart`) vérifie qu'aucun PNG de la marque n'est embarqué.

Les 4 versions de chaque logo :

| Version | À poser sur |
|---|---|
| `couleur-fond-sombre` | fond noir ou foncé |
| `couleur-fond-clair` | fond blanc ou clair |
| `mono-blanc` | fond rouge #D71920 ou image sombre |
| `mono-noir` | PDF, impression en noir |

## Inventaire

| Fichier | Rôle dans l'app | Origine et licence |
|---|---|---|
| `brand/furaha-logos/compact/*.svg` | écran de démarrage, écran de connexion | Logo officiel de Furaha Restaurant. |
| `brand/furaha-logos/horizontal/*.svg` | en-tête des cartes QR (version mono-noir) | Logo officiel de Furaha Restaurant. |
| `brand/furaha-icones/symbole/*.svg` | écran d'erreur de configuration (symbole seul) | Logo officiel de Furaha Restaurant. |
| `brand/furaha-icones/application/furaha-app-icon-1024.png` | icône de l'app (Android, iOS, web) | Icône officielle de Furaha Restaurant. |
| `brand/furaha-icones/android-adaptative/furaha-adaptive-*-1024.png` | icône adaptative Android 8+ et icône à thème Android 13+ | Icône officielle de Furaha Restaurant. |
| `fonts/Fraunces-SemiBold.ttf` | titres et grands chiffres (app et cartes QR) | Fraunces (The Fraunces Project Authors), fichier de Google Fonts, licence libre SIL Open Font License : voir `fonts/OFL-Fraunces.txt`. |
| `fonts/Manrope-*.ttf` (400, 500, 600, 700) | texte courant, boutons, formulaires (app et cartes QR) | Manrope (The Manrope Project Authors), fichiers de Google Fonts, licence libre SIL Open Font License : voir `fonts/OFL-Manrope.txt`. |
| `sounds/appel-serveur.wav` (25,9 Ko, 0,6 s) | son joué quand une table appelle un serveur : « ding-dong » descendant | Créé pour le projet par `tool/generer_sons.py` (ondes calculées, aucun échantillon repris) : libre de droits. |
| `sounds/demande-addition.wav` (26,7 Ko, 0,6 s) | son joué quand une table demande l'addition : trois notes montantes | Créé pour le projet par `tool/generer_sons.py` : libre de droits. |

Les polices sont fournies avec l'app (déclarées dans `pubspec.yaml`) : elles s'affichent sans connexion Internet.

Pour changer un son, remplacer le fichier en gardant son nom (WAV ou autre format lu par Android, iOS et les navigateurs, moins de 50 Ko), ou modifier les notes dans `tool/generer_sons.py` puis lancer `python tool/generer_sons.py`. Les chemins sont écrits une seule fois, dans `lib/core/audio/sound_player.dart` (`AppSound`).

L'app n'embarque **aucune photo**. Les photos des plats viennent de l'API (envoyées par l'administration depuis l'app) et ne sont pas rangées ici. Quand un plat n'a pas de photo, l'app affiche un emplacement gris avec une icône. Les icônes des écrans (Icons.restaurant, Icons.table_restaurant…) sont les icônes Material fournies avec Flutter, sous licence libre Apache 2.0.

## Ancienne identité provisoire

Les fichiers de l'ancienne identité provisoire (logo « F » orange dans `branding/`, police Poppins) ont été supprimés le 10 décembre 2026. Ne pas les réintroduire : seuls les fichiers de `brand/` font foi.

## Règles

- Ne jamais modifier, recolorer, déformer ni redessiner les fichiers de `brand/`. Les afficher avec `BrandLogo` (SVG, via flutter_svg), jamais en recréant le symbole avec des widgets ou une lettre « F » dans un cercle.
- Fond sombre → version `couleur-fond-sombre`, fond clair → `couleur-fond-clair`, jamais l'inverse (`BrandLogo` choisit seul d'après le thème).
- Tailles minimales à l'écran : horizontal 160 px de large, compact 96 px, symbole 24 px. En dessous, le symbole seul.
- N'ajouter que des images **créées pour le projet** ou **libres de droits**, et noter dans l'inventaire ci-dessus leur origine et leur licence.

## Régénérer les icônes de l'app

La configuration se trouve à la fin de `pubspec.yaml` (fond de l'icône adaptative : #101010). Pour régénérer les icônes Android et web :

```
dart run flutter_launcher_icons
```

Relancer ensuite l'app. Une désinstallation peut être nécessaire pour que le téléphone affiche la nouvelle icône.
