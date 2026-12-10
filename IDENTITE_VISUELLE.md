# Identité visuelle FURAHA RESTAURANT — règles pour le code

Ce fichier est la référence de marque de l'application. Toute interface, tout écran et tout composant
doivent la respecter. En cas de doute, demander avant d'inventer une couleur, une police ou un logo.

## 1. Fichiers de marque (ne jamais les modifier, les redessiner ni les recréer)

```
assets/brand/furaha-logos/horizontal/   furaha-logo-horizontal-{couleur-fond-sombre|couleur-fond-clair|mono-blanc|mono-noir}.svg
assets/brand/furaha-logos/compact/      furaha-logo-compact-{couleur-fond-sombre|couleur-fond-clair|mono-blanc|mono-noir}.svg
assets/brand/furaha-icones/symbole/            furaha-symbole-{couleur-fond-sombre|couleur-fond-clair|mono-blanc|mono-noir}.svg
assets/brand/furaha-icones/application/                     furaha-app-icon-1024.png, furaha-adaptive-foreground-1024.png, furaha-adaptive-monochrome-1024.png
```

- Afficher les logos avec `flutter_svg` (`SvgPicture.asset`), jamais en recréant le symbole avec des widgets,
  du `CustomPainter`, une icône Material ou une lettre « F » dans un cercle.
- Les chemins des logos sont centralisés dans une seule classe (`BrandAssets`), jamais écrits en dur dans les écrans.
- Le texte des logos est déjà vectorisé : ne pas réécrire « FURAHA RESTAURANT » à côté d'un symbole pour imiter le logo.

## 2. Quel logo, où

| Situation | Fichier |
|---|---|
| Écran de démarrage, écran de connexion (fond sombre) | `furaha-logos/compact/...-couleur-fond-sombre.svg` |
| En-tête, barre latérale, menu de navigation large | `furaha-logos/horizontal/...-couleur-fond-sombre.svg` ou `...-couleur-fond-clair.svg` selon le fond |
| AppBar étroite, avatar, chargement, état vide | `symbole/...` seul |
| PDF, reçus imprimés en noir | version `mono-noir` |
| Fond rouge `#D71920` ou image sombre | version `mono-blanc` |

- Fond sombre → version `couleur-fond-sombre` ; fond clair → `couleur-fond-clair`. Ne jamais inverser.
- Tailles minimales à l'écran : logo horizontal 160 px de large, logo compact 96 px, symbole 24 px.
  En dessous, utiliser le symbole seul.
- Zone de protection : un espace libre autour du logo au moins égal à 1/4 de la hauteur du symbole
  (aucun texte, bouton ou bord d'écran dans cette marge).

## 3. Couleurs (classe unique `BrandColors`, utilisée par le `ThemeData`)

| Nom | Hex | Usage |
|---|---|---|
| `black` | `#101010` | fonds sombres, texte principal sur clair |
| `gold` | `#F59E0B` | accents, éléments actifs, icônes, sur fond SOMBRE |
| `goldDark` | `#8A5A00` | texte et liens dorés sur fond CLAIR (lisibilité) |
| `red` | `#D71920` | actions principales, alertes, avec parcimonie |
| `white` | `#FFFFFF` | fonds clairs, texte sur sombre |

- Aucune autre couleur de marque. Les couleurs de statut (succès, avertissement) restent sobres et
  ne remplacent jamais le doré ou le rouge.
- Pas de texte doré `#F59E0B` sur fond blanc : utiliser `#8A5A00`.
- Contraste du texte : au moins 4,5:1.
- Pas de dégradés, d'ombres portées marquées ni d'effets 3D sur les éléments de marque.

## 4. Typographie (paquet `google_fonts` ou polices déclarées dans `pubspec.yaml`)

- Titres et grands chiffres : **Fraunces**, semi-gras (600).
- Texte courant, boutons, formulaires, tableaux : **Manrope** (400 à 700).
- Définies une seule fois dans le `TextTheme`, jamais par écran.

## 5. Interdits

Déformer, étirer, incliner ou faire pivoter le logo ; le recolorer hors palette ; ajouter ombre, contour ou
dégradé ; fermer l'anneau du symbole ; séparer la flamme du symbole ; poser le logo sur une photo chargée ;
utiliser l'ancien logo provisoire (« F » orange dans un cercle).
