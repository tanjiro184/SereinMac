<p align="center">
  <img src="docs/assets/hero.png" alt="Serein — entretenir son Mac avec clarté" width="100%">
</p>

<h1 align="center">Serein</h1>

<p align="center">
  <strong>Entretenir son Mac, avec clarté.</strong><br>
  Un utilitaire macOS natif et open source fondé sur des plans exacts, des risques explicites et une récupération locale.
</p>

<p align="center"><a href="README.md">Read in English</a></p>

Serein est une application Swift/SwiftUI indépendante. Elle propose exactement **100 modules** : **88 standards**, **10 à utiliser avec précaution** et **2 à utiliser avec une précaution extrême**. Elle ne transforme jamais ces niveaux de risque en un bouton magique opaque.

> [!NOTE]
> **La version 0.1.0 est une préversion technique.** Le code source et un paquet local Universal 2 signé ad hoc sont terminés et vérifiés. La première distribution binaire publique reste volontairement bloquée jusqu’à ce que le propriétaire fournisse sa véritable identité Apple Developer ID et que l’artefact exact obtienne le statut de notarisation Apple `Accepted`.

> [!IMPORTANT]
> Une signature ad hoc locale n’est ni une signature Developer ID, ni une notarisation Apple. Aucun binaire ne doit être présenté comme notarié avant signature réelle, acceptation du service Apple, agrafage du ticket, validation Gatekeeper et essai d’un téléchargement mis en quarantaine.

## Ce qui rend Serein différent

- **Natif** — Swift et SwiftUI, sans Electron, compte, abonnement ou moteur web.
- **Plan exact avant action** — la confirmation finale montre tous les chemins de premier niveau figés, l’exécutable retenu, la commande fixe, le risque et le volume à placer en Recovery.
- **Simulation par défaut** — aucun fichier cible n’est déplacé et aucune commande d’entretien n’est lancée. Seul un résumé privé est ajouté à l’historique local.
- **Journal avant déplacement** — chaque mouvement est inscrit dans un manifeste `preparing` avant la mutation, puis le journal passe à `committed`.
- **Récupération honnête** — déplacer des données dans Serein Recovery ne libère pas d’espace. Seule la purge critique séparée récupère effectivement ces octets.
- **Aucun shell générique** — exécutables absolus et arguments fixes, sans `sh -c`, script arbitraire ou règle distante.
- **Cibles figées et revérifiées** — règle de chemin par action, identité fichier/volume, dates, taille, nombre d’entrées et empreinte SHA-256 des métadonnées.
- **Critique vraiment critique** — une action critique s’exécute seule, après phrase propre à l’action, délai de dix secondes et Touch ID ou mot de passe du Mac.
- **Aucune télémétrie** — pas d’analytics, publicité, identifiant, compte ou envoi de rapport de plantage.

## Interface

<p align="center">
  <img src="docs/assets/dashboard.png" alt="Vue d’ensemble de Serein" width="100%">
</p>

| Bibliothèque d’actions | Centre de sécurité |
|---|---|
| <img src="docs/assets/action-library.png" alt="Bibliothèque d’actions Serein"> | <img src="docs/assets/safety-center.png" alt="Centre de sécurité Serein"> |

L’interface macOS comprend :

- une vue d’ensemble et un indicateur prudent des accès protégés ;
- Smart Care, limité aux 88 modules standards ;
- une bibliothèque recherchable et filtrable de 100 modules ;
- une simulation et une revue chemin par chemin ;
- des confirmations graduées selon le risque ;
- les manifestes Recovery, l’historique et la restauration ;
- un centre de sécurité décrivant les règles réellement appliquées ;
- les apparences système, claire et sombre.

## Le modèle 88 / 10 / 2

| Niveau | Nombre | Sélection automatique | Confirmation réelle | Retour arrière |
|---|---:|---|---|---|
| Standard | 88 | Smart Scan peut inspecter ; neuf choix conservateurs sont initialement sélectionnés | Revue du plan exact | Lecture seule, déplacement Recovery, ou écriture d'un réglage relu |
| Avec précaution | 10 | Jamais | Plan exact, case explicite et délai de 3 secondes | 5 déplacements Recovery, 5 commandes fixes non annulables |
| Précaution extrême | 2 | Jamais ; caché derrière le mode expert | Action seule, phrase unique, case, 10 secondes et authentification du propriétaire du Mac | Irréversible |

Les deux actions critiques sont :

- **Vider définitivement la Corbeille** — Serein inventorie les Corbeilles visibles de l’utilisateur sur les volumes montés, bloque si elles changent, puis demande à Finder de les vider. Phrase : `EMPTY TRASH PERMANENTLY`.
- **Purger Serein Recovery** — Serein inventorie et revérifie son coffre local exact avant suppression. Phrase : `PURGE SEREIN RECOVERY`.

### Réglages système et outils administrateur

Deux moteurs s’ajoutent aux quatre d’origine.

**Les réglages** écrivent les préférences macOS via `/usr/bin/defaults` avec un vecteur d’arguments structuré — jamais une chaîne shell. La valeur réellement en vigueur est relue sur la machine avant l’affichage de l’interrupteur : il montre donc la réalité, pas une hypothèse. Et la valeur que vous avez relue est gelée dans le plan avant toute écriture. Trente réglages couvrent le Finder, le Dock, les captures d’écran et Safari. Tous sont réversibles : appliquer l’autre valeur rétablit le comportement précédent.

**Les outils administrateur** existent parce qu’une partie de la maintenance exige réellement root. macOS affiche sa propre fenêtre d’authentification ; Serein ne voit, ne stocke et ne transmet jamais le mot de passe, et ne laisse aucun assistant privilégié installé entre deux exécutions. Le vecteur d’arguments reste structuré jusqu’au dernier moment, puis chaque élément est mis entre apostrophes : aucune valeur du catalogue ne peut s’échapper de son argument — un auto-test le vérifie avec un argument délibérément hostile. Le privilège administrateur est traité comme une **permission, pas comme un niveau de risque** : un module qui demande seulement un mot de passe conserve le niveau que ses conséquences justifient, et porte une étiquette distincte. Le raisonnement complet est dans [docs/SAFETY.md](docs/SAFETY.md).

L’inventaire autoritatif des 100 modules, leurs chemins, commandes et limites se trouve dans [docs/FEATURES.md](docs/FEATURES.md).

## Installation

### Version Developer ID notariée — recommandée, pas encore publiée

Lorsqu’une version aura franchi toutes les barrières Apple :

1. télécharger le DMG depuis [GitHub Releases](https://github.com/tanjiro184/SereinMac/releases) ;
2. comparer son SHA-256 à `SHA256SUMS.txt` ;
3. ouvrir le DMG et glisser Serein dans Applications ;
4. lancer Serein normalement.

La notarisation Apple est une vérification automatisée de sécurité et de signature ; ce n’est pas une App Review ni une recommandation d’Apple.

### Construction locale

Pré-requis : macOS 13+, Swift 5.9+ et les Apple Command Line Tools.

```bash
git clone https://github.com/tanjiro184/SereinMac.git
cd SereinMac

scripts/verify.sh

VERSION=0.1.0 \
BUILD_NUMBER=1 \
SIGN_IDENTITY=- \
UNIVERSAL=1 \
scripts/build-app.sh

VERSION=0.1.0 \
SIGN_IDENTITY=- \
scripts/package-dmg.sh
```

Les artefacts apparaissent dans `dist/`. Le script exige exactement `arm64` et `x86_64`, nettoie les métadonnées Finder dans un dossier temporaire, vérifie l’app exacte incluse dans le DMG monté en lecture seule et génère des sommes relatives portables.

Le paquet ad hoc obtenu est installable localement, mais il ne constitue pas le canal binaire public du projet.

## Sécurité du moteur

```mermaid
flowchart LR
    A["Catalogue et PathRule"] --> B["Plan exact et empreintes"]
    B --> C["Revue visible"]
    C --> D["Consentement gradué"]
    D --> E["Validation du plan, des chemins et de l’autorisation"]
    E --> F["Revérification de l’arbre complet"]
    F --> G["Journal Recovery write-ahead"]
    G --> H["Déplacement exact ou commande fixe"]
    H --> I["Commit, historique et restauration"]
```

Règles principales :

- plan valable cinq minutes et identique entre revue et exécution ;
- cibles bornées par la règle précise de chaque module ;
- racine `/`, racine du domicile, racine `~/Library`, racine temporaire et Recovery interdites aux nettoyages ;
- racines symboliques refusées et descendants des liens jamais parcourus ;
- dossier contenant une donnée trop récente exclu entièrement ;
- commandes limitées à cinq minutes et sortie locale plafonnée à 32 Kio ;
- action critique obligatoirement seule ;
- aucun scheduler sans surveillance ;
- aucune modification de TCC, SIP ou Gatekeeper.

Le modèle de menace complet, les limites TOCTOU et l’absence actuelle de signature HMAC des manifestes sont documentés dans [docs/SAFETY.md](docs/SAFETY.md).

## Accès complet au disque

Serein fonctionne en mode limité. Mail, Messages, Safari et certains conteneurs peuvent exiger l’autorisation accordée dans Réglages Système. L’indicateur de l’interface n’est qu’un test de lisibilité représentatif ; un blocage individuel dans le plan fait foi.

Serein ne modifie jamais la base TCC et ne peut pas s’accorder lui-même une autorisation.

## Vérification

```bash
scripts/verify.sh
```

Le harnais vérifie notamment :

- les comptes exacts `88 / 10 / 2 / 100` et les identifiants uniques ;
- l’absence de shell générique ;
- le rejet des lots critiques mélangés ;
- les frontières globales et par action ;
- un vrai aller-retour simulation → journal → Recovery → restauration ;
- le rejet d’un dossier ancien contenant un descendant récent ;
- le rejet d’une cible modifiée après revue ;
- la conservation du journal si une commande ultérieure échoue ;
- le rejet d’un manifeste extérieur à Recovery.

## État de la livraison

| Élément | État |
|---|---|
| Application SwiftUI native | Prête en préversion technique |
| Catalogue 100 modules | Prêt et verrouillé par tests |
| Plan exact, revérification, journal write-ahead et restauration | Prêts et auto-testés |
| Artefact local Universal 2 | Vérifié (`arm64` + `x86_64`) |
| DMG, ZIP et SHA-256 propres | Vérifiés localement avec signature ad hoc |
| CI de pull request | Prête |
| Signature Developer ID | Workflow prêt ; certificat privé du propriétaire manquant |
| Notarisation et agrafage Apple | Workflow prêt ; identifiants et acceptation Apple manquants |
| Release binaire publique | Non publiée ; doit rester en brouillon jusqu’aux contrôles finaux |

La procédure détaillée est dans [docs/RELEASING.md](docs/RELEASING.md).

## Confidentialité et licence

Les chemins, manifestes et jusqu’à 32 Kio de sortie des commandes confirmées peuvent être enregistrés localement ; rien n’est envoyé. Voir [PRIVACY.md](PRIVACY.md).

Serein est publié sous [licence MIT](LICENSE). Les contributions demandent un `Signed-off-by` selon le Developer Certificate of Origin ; cela ne remplace pas la signature Apple des binaires.

Serein a été créé après étude de la catégorie représentée par [PureMac](https://github.com/momenbasel/PureMac), projet SwiftUI sous licence MIT. Serein possède son propre nom, icône, texte, catalogue, interface, architecture et code. Voir [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).

Mac et macOS sont des marques d’Apple Inc. Serein est un projet indépendant, sans affiliation ni approbation d’Apple Inc.
