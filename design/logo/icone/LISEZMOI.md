# Icône macOS 26 de Luina Harness (« Orbite Solaire »)

Référence visuelle : `../luina-l-orbite-solaire.png`. Proportions et couleurs relevées sur cette image ; les jetons de `tokens.css` en sont proches sans être identiques, la référence l'emporte.

| Élément | Contenu |
|---|---|
| `AppIcon.icon` | Document Icon Composer, à intégrer tel quel |
| `calques/` | Sources SVG 1024 x 1024 (copies de `AppIcon.icon/Assets`, plus `00-fond.svg`) |
| `previews/macos26/` | Rendus `ictool` (génération 26) : 6 apparences à 1024, 128, 32 et 16 px |
| `previews/macos27/` | Les 6 apparences à 1024 px, génération 27 |
| `previews/actool/` | Bitmaps de l'`.icns` produit par `actool`, et icône rendue par macOS 27.3 |
| `previews/planche-*.png` | Comparaison avec la référence (référence, 26, 27) ; apparences ; petites tailles |

Ordre dans `planche-apparences.png` et `planche-petites-tailles.png` : claire, sombre, teintée claire, teintée sombre, translucide claire, translucide sombre (les petites tailles sont en lignes 128, 32, 16).

## Ordre des calques et réglages

Du premier plan vers l'arrière (4 groupes, plus le fond natif) :

| Groupe | Calques (avant puis arrière) | Spéculaire | Ombre neutre | Translucidité |
|---|---|---|---|---|
| L | `40-l-ambre` (teinté : `40-l-ambre-teinte`) | oui | 0,45 | non |
| Anneau ambre | `31-planetes-ambre`, `30-anneau-ambre` | non | 0,35 | non |
| Anneau de verre | `21-anneau-verre`, `20-coeur` (sans verre) | oui | 0,30 | 0,2 |
| Orbite externe | `11-planetes-externes`, `10-anneau-orbital` | non | 0,25 | non |

- Éclairage `individual` partout ; plateforme `macOS` seule.
- Fond : dégradé vertical natif, `#31213b` vers `#17111b` (clair), `#2b1d34` vers `#130e17` (sombre). `00-fond.svg` en est la version diagonale, non utilisée par le document.
- En teinté : L en niveaux de gris clairs, verre à 0,6 d'opacité, cœur à 0,4.
- Spéculaire coupé sur les deux groupes à planètes : réglage par groupe, il donnait aux sphères un aspect de bouton.
- Aucun filtre, masque, texte ni image bitmap dans les SVG ; aucune ombre portée cuite. Sont dessinés dans les calques : les dégradés de matière et leur lumière venant du haut à gauche, les biseaux du L et de l'anneau de verre, la lumière chaude émise par le L (22 traits semi-transparents), les lueurs des planètes et les arêtes claires de l'orbite externe (sur ces deux derniers, le spéculaire est coupé).

## Intégration (non faite)

Avec XcodeGen (`app/project.yml`) :

1. Copier `AppIcon.icon` dans `app/Hub/`. La source `path: Hub` suffit : XcodeGen 2.46.0 l'ajoute comme `wrapper.icon` aux ressources (constaté sur un projet d'essai).
2. Facultatif, pour l'expliciter, dans `targets.Hub.settings.base` : `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` (valeur déjà présente dans le `.xcodeproj` généré).
3. `cd app && xcodegen generate`, puis compiler.
4. Vérifier `CFBundleIconName = AppIcon` dans l'`Info.plist` de l'app, puis le Dock, le Finder, Cmd+Tab et les notifications.

Sans XcodeGen : glisser `AppIcon.icon` dans le groupe `Hub`, cocher la cible, et saisir `AppIcon` comme icône d'app dans l'onglet General. Ne pas créer d'`AppIcon.appiconset` du même nom.

## Revalider après une modification

```sh
xcrun actool AppIcon.icon --compile /tmp/icone --platform macosx \
  --minimum-deployment-target 26.0 --app-icon AppIcon \
  --output-partial-info-plist /tmp/icone/partial.plist --warnings --errors
ICTOOL="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
"$ICTOOL" AppIcon.icon --export-image --output-file apercu.png --platform macOS \
  --rendition Default --width 1024 --height 1024 --scale 1 --design-generation 26
```

(`mkdir -p /tmp/icone` au préalable ; autres rendus : `Dark`, `TintedLight`, `TintedDark`, `ClearLight`, `ClearDark`.)

Pièges constatés (Xcode 27.1) : `ictool` ignore sans erreur une clé inconnue ou une image absente (`actool`, lui, échoue sur l'image absente) ; une clé `fill` à côté de `fill-specializations` masque ces dernières ; sans spécialisation `dark`, le fond sombre est remplacé par celui du système ; l'orientation horizontale du dégradé de fond n'est pas prise en compte.

## Limites

- Écarts avec la référence : pas de reflets ponctuels sur les planètes ni de lustre diagonal sur le L ; halos autour des planètes et des anneaux absents ou plus faibles ; liseré haut gauche de l'anneau de verre et de l'orbite externe moins blanc ; fond vertical au lieu de diagonal ; liseré arrondi cuit dans le fond de la référence supprimé.
- La génération 27 ajoute un cerne sombre autour du L et de l'anneau de verre.
- 32 px : le L reste net, l'orbite externe et les petites planètes sont à peine visibles. 16 px : il ne reste que le L (environ 5 px de haut) et un disque ; contraste faible en teintée sombre avec la teinte par défaut.
- Marge de l'anneau externe sous le masque : environ 52 px sur 1024 (5,1 %), dont environ 30 px de fond libre à l'intérieur du liseré système.
- Non vérifié : ouverture dans l'interface d'Icon Composer, compilation avec Xcode 26, rendu sur un Mac sous macOS 26, intégration dans l'app.
