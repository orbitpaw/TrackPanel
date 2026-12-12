# TrackPanel

**Français** · [English](README.en.md)

TrackPanel transforme le trackpad de ton MacBook en panneau de contrôle. Maintiens **Fn** : le trackpad devient un pavé numérique, une calculatrice ou une page de raccourcis avec luminosité et volume. Relâche : il redevient un trackpad normal.

<!-- Capture ou GIF à ajouter : place le fichier dans docs/ puis décommente la ligne suivante.
![TrackPanel en action](docs/demo.gif)
-->
*Capture d'écran à venir.*

## Fonctions

- **Luminosité et volume** en glissant le doigt de haut en bas. Un tap sur la colonne du volume coupe le son.
- **Protection sous 5 % de luminosité** : il faut insister pour descendre plus bas.
- **Pavé numérique** sur tout le trackpad, qui écrit dans l'app active. ⌫ se répète si on la maintient.
- **Calculatrice** avec résultat en direct.
- **9 raccourcis** au choix : ouvrir une app, faire une capture, verrouiller le Mac, Mission Control.
- **Ne cache pas ton texte** : le panneau change de place s'il couvre l'endroit où tu écris.
- **Retour haptique**, couleurs, taille, position et style Liquid Glass réglables.
- **Mode souris** : le panneau devient cliquable avec le pointeur.

## Configuration nécessaire

- Un MacBook **Apple Silicon** avec trackpad Force Touch. Les Mac Intel ne sont pas pris en charge.
- macOS 14 ou plus récent. Liquid Glass demande macOS 26.
- L'app n'a été essayée que sur un MacBook Air sous macOS 27. Les retours sur d'autres modèles sont les bienvenus.

## Installation

### Avec l'app déjà compilée

1. Télécharge `TrackPanel.zip` depuis la page [Releases](../../releases), quand une version y est publiée.
2. Ouvre le fichier zip et glisse **TrackPanel** dans ton dossier **Applications**.
3. Ouvre l'app. macOS affiche un avertissement, car elle n'est pas signée par un développeur identifié auprès d'Apple :
   - **macOS 14 :** fais un clic droit sur l'app → **Ouvrir**, puis confirme avec **Ouvrir**.
   - **macOS 15 et plus récent :** le clic droit ne suffit plus. Ferme l'avertissement, va dans **Réglages Système → Confidentialité et sécurité**, descends jusqu'à **Sécurité** et clique sur **Ouvrir quand même**.

Ne contourne cet avertissement que pour une app dont tu connais la provenance. En cas de doute, compile-la toi-même.

### Depuis le code source

Il faut Xcode 26 ou plus récent.

```sh
git clone https://github.com/orbitpaw/TrackPanel.git
cd TrackPanel
./installer.sh
```

Le script compile l'app, la copie dans Applications et la lance.

<details>
<summary>Éviter de redonner la permission après chaque compilation</summary>

Sans certificat, macOS considère chaque compilation comme une nouvelle app. Pour l'éviter, crée un certificat local :

1. Ouvre **Trousseaux d'accès**, puis le menu **Trousseaux d'accès → Assistant de certification → Créer un certificat**.
2. Nom : `TrackPanel Local`. Type d'identité : **Racine auto-signée**. Type de certificat : **Signature de code**.
3. Relance `./installer.sh`.

Ce certificat reste sur ton Mac. Ne le partage pas.
</details>

## Permission Accessibilité

TrackPanel en a besoin pour repérer la touche Fn, bloquer la souris quand le panneau est ouvert et écrire les chiffres.

1. Au premier lancement, clique sur **Ouvrir les Réglages**.
2. Dans **Réglages Système → Confidentialité et sécurité → Accessibilité**, active **TrackPanel**.
3. L'app démarre toute seule. Son icône dans la barre de menus n'est plus grisée.

**Après une mise à jour**, macOS peut ignorer l'ancienne autorisation, même si l'interrupteur semble activé. Retire alors TrackPanel de la liste avec **−**, puis ajoute-la de nouveau avec **+**. Si la liste ne l'affiche pas, quitte les Réglages avec Cmd + Q et rouvre-les.

**Vie privée :** cette permission permet techniquement de voir les touches du clavier. TrackPanel s'en sert seulement pour reconnaître la touche d'activation, Échap et les raccourcis clavier. Elle demande aussi à macOS la position du curseur de texte, jamais le texte lui-même, pour ne pas le cacher. Rien n'est enregistré ni envoyé, et l'app ne contient aucun code réseau.

## Utilisation

| Geste | Effet |
|---|---|
| Maintenir **Fn** | Ouvre le panneau |
| Double appui sur **Fn** | Garde le panneau ouvert ; **Fn** ou **Échap** le ferme |
| Tap sur une touche | Écrit le caractère |
| Balayer à **deux doigts** | Change de page : pavé, calculatrice, raccourcis |
| Page Raccourcis : glisser dans les colonnes de gauche | Règle la luminosité ou le volume |
| Page Raccourcis : tap sur la colonne du volume | Coupe ou remet le son |

Le trackpad entier correspond au panneau affiché à l'écran. Tout se règle depuis l'icône de la barre de menus → **Réglages…**

## Limites connues

- L'app utilise des **frameworks privés d'Apple** (MultitouchSupport, DisplayServices, login). Une mise à jour de macOS peut casser une fonction, et l'app ne peut pas être publiée sur l'App Store.
- Les gestes système à trois ou quatre doigts, comme Mission Control, peuvent encore se déclencher. Un balayage à deux doigts depuis le bord droit peut ouvrir le Centre de notifications.
- Quand Fn est la touche d'activation, un appui bref sur 🌐 n'ouvre plus les emojis et ne change plus la langue du clavier. Choisis **Option droite** si tu en as besoin.
- Certaines apps n'indiquent pas où se trouve le curseur de texte. Le panneau reste alors à sa place habituelle.
- Seul le trackpad intégré est lu, pas le Magic Trackpad.
- Le volume de certaines sorties, HDMI par exemple, n'est pas réglable.
- Le panneau verrouillé se ferme dans les champs de mot de passe, où macOS masque le clavier.
- L'interface est seulement en français pour l'instant.

## Développement

```sh
xcodebuild test -project TrackPanel.xcodeproj -scheme TrackPanel -destination 'platform=macOS,arch=arm64'
```

Les tests simulent les doigts et n'ont pas besoin de la permission Accessibilité. **Le pointeur est figé par moments** pendant les quelques secondes de `TestsEntrees` : c'est normal.

| Dossier | Contenu |
|---|---|
| `Trackpad` | Lecture des doigts et retour haptique |
| `Zones` | Découpage du trackpad et reconnaissance des gestes |
| `Curseurs` | Luminosité et volume |
| `Clavier` | Touche d'activation, blocage de la souris, envoi des touches |
| `Calculatrice`, `Raccourcis`, `Reglages` | Pages et réglages |
| `Overlay` | Panneau affiché à l'écran |
| `App` | Démarrage, barre de menus, permission |

## Désinstallation

Décoche **Lancer au démarrage du Mac** dans le menu, quitte l'app, puis mets-la à la corbeille. Retire-la aussi de la liste Accessibilité.

## À propos

Projet imaginé et testé par orbitpaw, code écrit avec l'aide de Claude (IA). Les retours et les relectures sont les bienvenus.

## Licence

[MIT](LICENSE). Projet indépendant, sans lien avec Apple.
