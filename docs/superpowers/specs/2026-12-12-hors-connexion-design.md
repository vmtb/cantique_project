# Cantiques disponibles hors connexion : conception

Date : 2026-12-12

## Intention

Des utilisateurs se plaignent : sans Internet, l'app Cantique JJC n'affiche aucun cantique. Aujourd'hui, l'app recharge toute la liste depuis l'API Laravel (`https://cantiquejjc.vvfinances.com/api/cantique/where`) à chaque ouverture, et rien n'est gardé sur le téléphone.

On veut qu'après l'installation, l'utilisateur ait toujours accès aux cantiques (textes et audio), avec ou sans réseau, sans rien faire. Quand l'équipe ajoute ou corrige des cantiques, ils arrivent tout seuls à la prochaine connexion.

## Objectifs

- Textes disponibles hors connexion **dès la toute première ouverture**, même si l'app n'a jamais eu de réseau : une copie des textes est livrée avec l'app.
- Au démarrage, l'app affiche immédiatement la copie locale, sans attendre le réseau.
- Quand le réseau est disponible, l'app récupère la liste à jour en arrière-plan, remplace la copie locale et rafraîchit l'écran. Les ajouts, les corrections et les retraits (cantiques désactivés côté serveur) sont tous pris en compte.
- L'audio (aujourd'hui 34 fichiers, 49 Mo) est téléchargé automatiquement en arrière-plan, en Wi-Fi comme en données mobiles, sans le demander à l'utilisateur.
- Le lecteur joue le fichier local s'il existe, sinon le flux en ligne.
- Quand l'utilisateur ouvre un cantique dont l'audio n'est pas encore téléchargé, ce fichier passe en tête de la file de téléchargement.

## Hors périmètre

- Aucune modification du backend Laravel ni de l'API.
- La numérisation des cantiques par scan est un projet séparé, traité ensuite.
- Pas d'écran de réglages pour l'audio (Wi-Fi seulement, pause manuelle, etc.) dans cette version.
- Pas de réécriture du code existant non concerné (code Firestore historique, écrans d'administration).

## À ne surtout pas faire

- Afficher une liste vide ou un chargement infini hors connexion.
- Écraser une bonne copie locale par une liste vide ou une erreur réseau. On ne remplace la copie locale que par une réponse HTTP 200 qui contient une vraie liste.
- Bloquer l'interface pendant les téléchargements, ou afficher des erreurs réseau à l'utilisateur pendant la synchronisation silencieuse.
- Faire planter ou griser le lecteur parce qu'un fichier local est absent ou corrompu.

## Contraintes et constats

- Volumes actuels : 107 cantiques actifs, environ 240 Ko de JSON (couplets inclus dans la réponse), 34 audios pour 49 Mo au total.
- Point d'entrée unique : `CantiqueController.geCantiques()` dans `lib/controllers/Cantique_crudControlller.dart`. Il remplit le `StateProvider` `listCantiqueRepo`, que lisent tous les écrans (accueil, liste, sommaire A-Z, recherche, favoris, lecteur).
- `CantiqueModel.fromMap` préfixe `song_url` avec `Urls.IHOST`. Le chemin serveur est relatif, par exemple `storage/cantiques/2024-04-22-6626695472855.mp3`. Le nom de fichier contient une date et un identifiant unique, donc un nouvel audio a toujours une nouvelle URL.
- **Bug existant à garder en tête** : quand `song_url` est vide côté serveur, `fromMap` produit quand même `"https://cantiquejjc.vvfinances.com/"`. Le test `song_url.isNotEmpty` du lecteur est donc toujours vrai. Le téléchargeur ne doit traiter que les cantiques dont la valeur `song_url` du serveur est non vide.
- Au démarrage, `HomePage.checkLoginAndStat()` attend `statController.getMyStat()` (réseau et Firebase Auth) **avant** de charger les cantiques. Il faut charger les cantiques en premier et lancer les statistiques sans les attendre.
- `play_music.dart` contient déjà un `download()` (désactivé) et choisit local ou en ligne selon que `song_url` contient « http ». `setAudio()` est appelé dans `build()`, ce qui recharge la source à chaque reconstruction. On le corrige seulement si c'est nécessaire pour que la lecture locale fonctionne.
- Paquets déjà présents : `dio`, `path_provider`, `shared_preferences`.

## Approches envisagées

- **A. Copie locale mise à jour à chaque connexion.** Lecture locale d'abord, rafraîchissement silencieux en ligne, audio téléchargé en arrière-plan. Aucune modification du serveur.
- **B. A, plus une copie des textes intégrée à l'app.** Ajoute la disponibilité hors connexion dès la première ouverture sans réseau. Coût : rafraîchir la copie intégrée avant chaque publication sur le Play Store ; si on oublie, la synchronisation en ligne la complète.
- **C. Synchronisation des seuls changements (delta) côté serveur.** Écartée : elle impose de modifier le backend pour économiser environ 240 Ko par synchronisation.

**Choix : A et B ensemble.**

## Conception

### 1. Stockage des textes

- On stocke la **réponse JSON brute** de `POST /cantique/where {active: 1}`, telle que le serveur la renvoie, dans un fichier `cantiques.json` du dossier documents de l'app (`path_provider`). Ainsi `CantiqueModel.fromMap` reste la seule façon de lire les données, quelle que soit leur source.
- Ordre de chargement au démarrage : le fichier local s'il existe et se lit correctement, sinon la copie intégrée `assets/data/cantiques.json`.
- La copie intégrée est un instantané de cette même réponse, ajouté aux assets dans `pubspec.yaml`. Un petit script (`tool/snapshot_cantiques.sh` ou équivalent Dart) la régénère avant chaque publication.

### 2. Synchronisation

- Un nouveau service (par exemple `lib/services/offline_sync.dart`) regroupe la lecture locale, la synchronisation en ligne et le téléchargement des audios.
- `geCantiques()` devient :
  1. Si `listCantiqueRepo` est vide, charger la copie locale (ou intégrée) et remplir `listCantiqueRepo`.
  2. Lancer la synchronisation en ligne sans l'attendre. Si la réponse est valide (HTTP 200, liste non vide), écrire `cantiques.json` en écriture atomique (fichier temporaire, puis renommage), mettre à jour `listCantiqueRepo` et démarrer le téléchargement des audios.
  3. Renvoyer la liste locale tout de suite.
- Les appels existants (tirer pour rafraîchir dans les favoris, recherche, liste) continuent de passer par `geCantiques()`.
- Une seule synchronisation à la fois : un appel pendant qu'une synchronisation tourne réutilise celle en cours.
- `HomePage.checkLoginAndStat()` charge d'abord les cantiques. Les statistiques sont lancées sans être attendues, et leurs erreurs n'empêchent jamais l'affichage.

### 3. Audio

- Fichiers rangés dans `<documents>/audios/`, nommés d'après le dernier segment du chemin serveur (par exemple `2024-04-22-6626695472855.mp3`). Comme ce nom change à chaque nouvel audio, un fichier présent est toujours à jour.
- Après chaque synchronisation réussie (et au démarrage, à partir de la copie locale), on met en file d'attente tous les cantiques actifs dont la valeur `song_url` du serveur est non vide et dont le fichier n'existe pas encore.
- Téléchargement un par un, via `dio`, d'abord dans un fichier `.part`, renommé une fois complet. Un fichier `.part` restant est supprimé et recommencé. Une erreur passe silencieusement au fichier suivant, et le fichier en échec sera retenté à la prochaine synchronisation.
- Quand l'utilisateur ouvre un cantique dont l'audio n'est pas encore local, ce fichier passe en tête de la file.
- Les fichiers audio qui ne correspondent plus à aucun cantique actif sont supprimés après une synchronisation réussie.
- Le lecteur utilise `DeviceFileSource(<chemin local>)` si le fichier existe, sinon `UrlSource(<url>)`. Hors connexion et sans fichier local, la zone du lecteur ne doit pas planter. La masquer est acceptable.

### 4. Favoris et statistiques

- Les favoris sont déjà stockés localement (SharedPreferences, par identifiant de cantique). Rien ne change.
- Statistiques : envoyées au mieux quand le réseau est là. On ne garde pas en file les statistiques produites hors connexion.

### 5. Information de l'utilisateur (validée sur maquette le 2026-12-12)

- **Bandeau sur l'Accueil uniquement**, juste sous la barre du haut, en pleine largeur, sans bouton pour le fermer. Fond bleu très clair `#E6EEF8` et texte `primaryColor_` en thème clair. Fond `#1E2A3A` et texte blanc en thème sombre.
- États :
  - **Téléchargement en cours** : icône `download_rounded`, texte « Téléchargement des cantiques pour l'écoute hors connexion », compteur `fait/total` en gras à droite, barre de progression fine (5 px, coins arrondis) dans la couleur du texte.
  - **En pause, faute de réseau** (téléchargements restants et échec réseau) : icône `wifi_off`, texte « Téléchargement en pause, reprendra avec Internet », compteur, barre orange.
  - **Terminé** (passage de « en cours » à « tout est téléchargé » pendant la session) : icône `check_circle` verte et « Tous les cantiques sont disponibles hors connexion » en gras, pendant environ 4 secondes, puis le bandeau disparaît.
  - **Rien à faire** (tout est déjà local au démarrage) : pas de bandeau du tout.
- `total` = nombre de cantiques actifs avec audio. `fait` = nombre de ces audios déjà présents sur le téléphone.
- **Lecteur** : au-dessus des boutons de lecture, une pastille verte (`offline_pin` et « Disponible hors connexion ») s'affiche seulement si l'audio de ce cantique est présent sur le téléphone. Si l'audio est en cours de téléchargement, on affiche à la place un petit indicateur discret.
- La maquette `lib/spike/download_banner_spike.dart` sert de référence visuelle. Elle est supprimée, ainsi que ses deux lignes `MAQUETTE`, lors de l'implémentation réelle.

### 6. Précisions (décisions de Claude après relecture)

- `home_page.dart:315` et `liste_cantique.dart:213` réaffectent le résultat de `geCantiques()` dans `listCantiqueRepo`. On supprime ces affectations, sinon la liste locale pourrait écraser celle qu'une synchronisation vient de mettre à jour.
- Pour que l'écran se rafraîchisse après une synchronisation, les écrans qui lisent `listCantiqueRepo` avec `ref.read` pour afficher la liste passent à `ref.watch`, partout où c'est nécessaire à l'affichage.
- Le geste « tirer pour rafraîchir » attend la fin de la synchronisation en ligne, avec un délai maximal raisonnable, avant de se terminer. Ainsi l'utilisateur voit la dernière version quand il a du réseau.
- « En arrière-plan » signifie : pendant que l'app est ouverte, sans bloquer l'interface. Pas de tâche système qui tourne quand l'app est fermée. Les téléchargements interrompus reprennent à la prochaine ouverture.
- Le code reste valable sur iOS comme sur Android. Sur iOS, le dossier `audios/` est exclu de la sauvegarde iCloud.
- Les anciens fichiers `localMusiques*` et la clé SharedPreferences `localStorageCantique` (téléchargement désactivé) sont ignorés. Le code mort de `download()` dans le lecteur peut être retiré.

## Laissé au choix du développeur

- Le nom exact et le découpage du service, et le fait d'exposer ou non l'état de synchronisation dans un provider.
- Le format du script de génération de la copie intégrée.
- Les tests : au minimum, la logique de chargement (local, puis intégré, puis remplacement après une synchronisation valide, et refus d'une réponse vide ou en erreur) et le calcul de la file d'attente audio.

## Vérification attendue

- Sur l'émulateur, en mode avion dès l'installation, les 107 cantiques s'affichent.
- Avec réseau, puis en mode avion, les textes sont présents et les audios déjà téléchargés se jouent.
- Un cantique ajouté ou modifié côté serveur apparaît après réouverture de l'app avec réseau.
