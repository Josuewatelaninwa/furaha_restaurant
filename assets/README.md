# Ressources graphiques de Furaha Restaurant

Toutes les ressources graphiques de l'app sont rangées ici. Pour en remplacer une, on remplace le fichier en gardant **le même nom et le même format** : le code n'a pas besoin de changer.

Côté code, les chemins des images sont écrits une seule fois, dans `lib/app/theme/brand_assets.dart`. Les couleurs sont dans `lib/app/theme/brand_colors.dart`.

## Organisation

```
assets/
├── branding/                identité visuelle (provisoire)
│   ├── logo/
│   │   └── furaha_logo.png        logo affiché dans l'app
│   └── icon/                      sources des icônes de l'app (1024 × 1024)
│       ├── app_icon.png                 icône classique et web (fond noir)
│       ├── app_icon_foreground.png      premier plan de l'icône adaptative (Android 8+)
│       └── app_icon_monochrome.png      silhouette des icônes à thème (Android 13+)
├── fonts/                   police Poppins (4 graisses) et sa licence OFL.txt
└── README.md                ce fichier
```

Plus tard, les photos et illustrations iront dans `assets/images/photos/` et `assets/images/illustrations/`. Il faudra alors déclarer ces dossiers dans `pubspec.yaml` (section `flutter: assets:`) et ajouter leurs chemins dans `brand_assets.dart`.

## Inventaire

| Fichier | Rôle | Origine et licence |
|---|---|---|
| `branding/logo/furaha_logo.png` | logo de l'app (512 × 512, fond transparent) : écran de démarrage, connexion, erreur de configuration | **Provisoire.** Créé pour le projet : formes simples (une assiette orange et son bord) et la lettre F en Poppins Bold. Libre d'utilisation. |
| `branding/icon/app_icon.png` | icône de l'app (Android, web) | Provisoire, dérivée du logo ci-dessus. |
| `branding/icon/app_icon_foreground.png` | premier plan de l'icône adaptative Android | Provisoire, dérivée du logo. |
| `branding/icon/app_icon_monochrome.png` | icône à thème d'Android 13 | Provisoire, dérivée du logo. |
| `fonts/Poppins-*.ttf` | police de l'app | Poppins (Indian Type Foundry), licence libre SIL Open Font License : voir `fonts/OFL.txt`. |

L'app n'embarque **aucune photo**. Les photos des plats viennent de l'API (envoyées par l'administration depuis l'app) et ne sont pas rangées ici. Quand un plat n'a pas de photo, l'app affiche un emplacement gris avec une icône. Les icônes des écrans (Icons.restaurant, Icons.table_restaurant…) sont les icônes Material fournies avec Flutter, sous licence libre Apache 2.0.

## Règles

- N'ajouter que des images **créées pour le projet** ou **libres de droits**, et noter dans l'inventaire ci-dessus leur origine et leur licence (avec le lien de la source).
- Aucune image, aucun logo ni aucun texte repris d'une autre marque ou d'un catalogue.
- Le logo doit rester lisible sur fond clair comme sur fond sombre (le thème suit le réglage du téléphone).

## Remplacer le logo et les icônes

1. Remplacer `branding/logo/furaha_logo.png` par le logo définitif (PNG carré, fond transparent, 512 × 512 au moins).
2. Remplacer les trois fichiers de `branding/icon/` (PNG 1024 × 1024) :
   - `app_icon.png` : le logo sur un fond opaque ;
   - `app_icon_foreground.png` : le logo seul, sur fond transparent, contenu dans le cercle central (61 % de la largeur), car Android découpe les bords ;
   - `app_icon_monochrome.png` : la silhouette blanche du logo, sur fond transparent.
3. Régénérer les icônes Android et web :
   ```
   dart run flutter_launcher_icons
   ```
   La configuration se trouve à la fin de `pubspec.yaml`. On y change aussi la couleur de fond de l'icône adaptative.
4. Relancer l'app : `flutter run`. Une désinstallation peut être nécessaire pour que le téléphone affiche la nouvelle icône.
