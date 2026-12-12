# Cantiques hors connexion : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Les textes et l'audio des cantiques restent disponibles sans Internet. L'app se met à jour en silence quand le réseau revient, et un bandeau informe l'utilisateur de l'avancement du téléchargement.

**Architecture:** Un dossier `lib/offline/` regroupe quatre éléments :
- un stockage de la réponse JSON brute de l'API (fichier local, sinon copie intégrée dans les assets) ;
- une synchronisation à un seul appel simultané ;
- un téléchargeur d'audio en file d'attente, qui publie son état ;
- le câblage Riverpod.

Les écrans continuent de lire `listCantiqueRepo`. La synchronisation le met à jour, et les écrans le surveillent (`watch`) pour se rafraîchir. La logique est en classes Dart pures, avec réseau et système de fichiers injectés, et testée en tests unitaires.

**Tech Stack:** Flutter 3.50 / Dart 3.14, flutter_riverpod 3 (import `legacy.dart` pour `StateProvider`), dio, path_provider, audioplayers 6, flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-12-hors-connexion-design.md`

## Global Constraints

- **Contrainte SDK du pubspec** : `>=2.15.0 <4.0.0`. Le niveau de langage est 2.15, donc **pas** de super-paramètres (`{super.key}`), pas de `switch` en expression, pas de records ni de patterns. Écrire `({Key? key}) : super(key: key)`.
- `StateProvider` s'importe de `package:flutter_riverpod/legacy.dart`.
- Aucune modification du backend Laravel ni de l'API.
- Requête source : `POST Urls.CANTIQUE_URL + Urls.WHERE_URL` avec `FormData.fromMap({"active": 1})`, via `ref.read(dio)`, qui envoie déjà l'en-tête `auth`.
- Une réponse n'est valide que si c'est HTTP 200 **et** une `List` non vide. Sinon on ne touche pas à la copie locale.
- Fichier local des textes : `<documents>/cantiques.json`, en écriture atomique (`.tmp`, puis `rename`). Copie intégrée : `assets/data/cantiques.json`.
- Audio : dossier `<base>/audios/`, où `<base>` est `getApplicationDocumentsDirectory()` sur Android et `getApplicationCacheDirectory()` sur iOS (pas sauvegardé sur iCloud). Nom du fichier = dernier segment du `song_url` serveur. Téléchargement dans `<nom>.part`, puis `rename`.
- Un cantique a de l'audio si son `song_url` **serveur** (JSON brut) est non vide. Côté modèle, ça correspond à `c.song_url != Urls.IHOST`.
- Textes exacts du bandeau :
  - « Téléchargement des cantiques pour l'écoute hors connexion »
  - « Téléchargement en pause, reprendra avec Internet »
  - « Tous les cantiques sont disponibles hors connexion »
- Textes exacts du lecteur : « Disponible hors connexion » et « Téléchargement de l'audio… ».
- Couleurs du bandeau : fond `#E6EEF8` et texte `primaryColor_` en thème clair ; fond `#1E2A3A` et texte blanc en thème sombre. Barre de 5 px, orange en pause. L'état « terminé » s'affiche 4 s.
- La maquette `lib/spike/download_banner_spike.dart` sert de référence visuelle. Elle est supprimée à la tâche 6.

## Review Focus

1. **`cantiques.json` local corrompu** (écriture coupée, contenu illisible) : l'app retombe sur la copie intégrée sans planter. Testé à la tâche 1 (`falls back to bundled when local file is corrupt`).
2. **Le serveur répond 200 avec `[]`, un objet ou du HTML** (maintenance, erreur PHP) : la copie locale est conservée et la liste affichée ne change pas. Testé à la tâche 1 (`rejects empty list / non-list`) et à la tâche 3 (`keeps list when server returns invalid body`).
3. **Le réseau coupe en plein téléchargement** : le `.part` est jeté, l'état passe à `paused`, et un nouvel essai après 30 s reprend sans compter le fichier deux fois. Testé à la tâche 2 (`network failure pauses and retry resumes`).
4. **Cantique sans audio** (`song_url` vide côté serveur) : il n'est jamais mis en file, il n'entre pas dans le `total`, et le lecteur n'affiche pas de pastille. Testé à la tâche 2 (`ignores cantiques without audio`) et à la tâche 5 (`hasAudio`).
5. **Deux synchronisations en même temps** (ouverture de l'Accueil, plus « tirer pour rafraîchir » dans la seconde qui suit) : une seule requête réseau part. Testé à la tâche 3 (`concurrent sync calls share one request`).

---

### Task 1: Stockage des textes (local, sinon copie intégrée) et instantané intégré

**Files:**
- Create: `lib/offline/cantique_store.dart`
- Create: `tool/snapshot_cantiques.sh`
- Create: `assets/data/cantiques.json` (généré par le script)
- Modify: `pubspec.yaml` (ajouter `- assets/data/` sous `assets:`)
- Delete: `test/widget_test.dart` (test du compteur du modèle Flutter, cassé, sans rapport avec l'app)
- Test: `test/offline/cantique_store_test.dart`

**Interfaces:**
- Produces:
  - `class CantiqueStore { CantiqueStore({required Directory dir, required Future<String> Function() loadBundled}); Future<List<dynamic>> load(); Future<bool> saveIfValid(dynamic body); static bool isValid(dynamic body); }`
  - `load()` renvoie le JSON local s'il se lit et qu'il est valide, sinon le JSON intégré, sinon `[]`.

- [ ] **Step 1: Write the failing tests** dans `test/offline/cantique_store_test.dart`, avec un `Directory.systemTemp.createTempSync()` par test et `loadBundled` qui renvoie `'[{"id":1}]'` :
  - `loads bundled when no local file` : `expect(await store.load(), [{'id': 1}])`
  - `prefers local file after saveIfValid` : `saveIfValid([{'id': 2}])` renvoie `true`, puis `load()` vaut `[{'id': 2}]`
  - `falls back to bundled when local file is corrupt` : écrire `'[{"id":'` dans `cantiques.json`, puis `load()` vaut `[{'id': 1}]`
  - `rejects empty list / non-list` : `saveIfValid([])`, `saveIfValid({'error': 'x'})` et `saveIfValid('<html>')` renvoient tous `false`, et le fichier n'existe pas
  - `no tmp file left after save` : après `saveIfValid([{'id': 3}])`, `File('${dir.path}/cantiques.json.tmp').existsSync()` est `false`

- [ ] **Step 2: Run** `flutter test test/offline/cantique_store_test.dart`. Attendu : FAIL (`CantiqueStore` introuvable).

- [ ] **Step 3: Implement `CantiqueStore`** comme décrit dans Interfaces : `jsonDecode` dans un `try`, `isValid` = `body is List && body.isNotEmpty`, écriture dans `cantiques.json.tmp` suivie de `rename`.

- [ ] **Step 4: Run** le même test. Attendu : PASS.

- [ ] **Step 5: Create `tool/snapshot_cantiques.sh`** : un `curl -fsS -X POST -H "auth: gxey9ui8konpsB0QZFKy3KYk1Ct1LF" -d active=1 https://cantiquejjc.vvfinances.com/api/cantique/where` vers un fichier temporaire, une vérification avec `python3 -c` que c'est une liste non vide (sinon `exit 1` et le fichier existant n'est pas touché), puis un `mv` vers `assets/data/cantiques.json`. Le rendre exécutable, le lancer, ajouter `- assets/data/` dans `pubspec.yaml`, et lancer `flutter pub get`.
  Vérifier : `python3 -c "import json;print(len(json.load(open('assets/data/cantiques.json'))))"` affiche `107` (ou le nombre actuel, ≥ 100).

- [ ] **Step 6: Commit** : `feat(offline): stockage local des cantiques + instantané intégré`

---

### Task 2: Téléchargeur d'audio en file d'attente

**Files:**
- Create: `lib/offline/audio_downloader.dart`
- Test: `test/offline/audio_downloader_test.dart`

**Interfaces:**
- Produces:
  - `enum DownloadPhase { idle, downloading, paused, finished }`
  - `class DownloadStatus { final int done; final int total; final DownloadPhase phase; const DownloadStatus(this.done, this.total, this.phase); static const empty = DownloadStatus(0, 0, DownloadPhase.idle); }`
  - `String audioFileName(String serverPath)` : dernier segment après `/`. `''` si le chemin est vide.
  - `class AudioDownloader { AudioDownloader({required Directory dir, required String host, required Future<void> Function(String url, String savePath) fetch, required void Function(DownloadStatus) onStatus, Duration retryDelay = const Duration(seconds: 30)}); void start(List<dynamic> raw); void prioritize(String fileName); bool isLocal(String fileName); String pathFor(String fileName); void deleteOrphans(List<dynamic> raw); void dispose(); }`
  - L'URL téléchargée vaut `host + serverPath`, où `host` = `Urls.IHOST`.

**Comportement** (non déterminé par la signature) :
- `start(raw)` : `total` = nombre d'entrées dont `song_url` est non vide, et `done` = nombre de ces fichiers déjà présents.
  - Si `done == total`, l'état est `idle`, avec ou sans téléchargement précédent dans cette session. Sinon, mettre en file les fichiers manquants, dans l'ordre de `raw`, et passer en `downloading`.
  - Un appel pendant qu'une file tourne remplace la file sans lancer une seconde boucle.
- La boucle traite un fichier à la fois et supprime d'abord tout `.part` restant. En cas de succès : `rename`, `done++` et publication de l'état.
- Une exception de `fetch` provoque : suppression du `.part`, passage en `paused`, puis un nouvel essai de la file restante après `retryDelay`.
- File vide après au moins un téléchargement réussi pendant ce passage : `finished`.
- `prioritize(name)` déplace `name` en tête de la file s'il y est. Sinon, rien.
- `deleteOrphans(raw)` supprime les fichiers de `audios/` (hors `.part`) qui ne correspondent à aucun `audioFileName` de `raw`.

- [ ] **Step 1: Write the failing tests.** `fetch` est un faux qui écrit `'x'` dans `savePath`, ou qui lève une exception selon une liste `failOn`. `onStatus` ajoute chaque état à une liste `states`. `retryDelay` vaut `Duration(milliseconds: 10)`. Données : `raw = [{'id':1,'song_url':'storage/a.mp3'},{'id':2,'song_url':''},{'id':3,'song_url':'storage/b.mp3'}]`.
  - `audioFileName` : `audioFileName('storage/cantiques/x.mp3') == 'x.mp3'` et `audioFileName('') == ''`
  - `ignores cantiques without audio` : après la fin, le dernier état a `total == 2` et `done == 2`, et `fetch` a été appelé exactement pour `host+'storage/a.mp3'` et `host+'storage/b.mp3'`
  - `downloads missing files then finished` : `a.mp3` et `b.mp3` existent, et le dernier `phase == DownloadPhase.finished`
  - `nothing to do is idle` : avec `a.mp3` et `b.mp3` déjà présents, un seul état est publié : `DownloadStatus(2, 2, idle)`, et `fetch` n'est jamais appelé
  - `network failure pauses and retry resumes` : `fetch` échoue au premier appel pour `a.mp3` seulement. Les états contiennent `paused` avec `done == 0`, puis l'état final est `finished` avec `done == 2`, et aucun fichier `.part` ne reste
  - `prioritize moves file to front` : `fetch` bloqué sur un `Completer` pour le premier fichier. Pendant ce temps, on démarre avec trois fichiers et on appelle `prioritize('c.mp3')`. Le 2ᵉ fichier téléchargé est `c.mp3`
  - `deleteOrphans removes unknown files` : avec `old.mp3` et `a.mp3` présents, `deleteOrphans(raw)` laisse seulement `a.mp3`

  Attendre la fin avec un helper `await pumpUntil(() => states.last.phase == ...)` qui boucle sur `Future.delayed(Duration(milliseconds: 5))`, avec un timeout de 2 s.

- [ ] **Step 2: Run** `flutter test test/offline/audio_downloader_test.dart`. Attendu : FAIL.

- [ ] **Step 3: Implement** `lib/offline/audio_downloader.dart` selon Interfaces et Comportement.

- [ ] **Step 4: Run** le même test. Attendu : PASS.

- [ ] **Step 5: Commit** : `feat(offline): téléchargeur d'audio en file d'attente`

---

### Task 3: Synchronisation avec un seul appel à la fois, câblage Riverpod et `geCantiques()`

**Files:**
- Create: `lib/offline/cantique_sync.dart` (logique pure)
- Create: `lib/offline/offline_providers.dart` (câblage)
- Modify: `lib/repositories/cantique_repo.dart` (ajouter `getWhereRaw`)
- Modify: `lib/controllers/Cantique_crudControlller.dart:256-261` (`geCantiques`)
- Test: `test/offline/cantique_sync_test.dart`

**Interfaces:**
- Consumes: `CantiqueStore` (tâche 1), `AudioDownloader`, `DownloadStatus` (tâche 2).
- Produces:
  - `class CantiqueSync { CantiqueSync({required CantiqueStore store, required Future<dynamic> Function() fetchRaw, required void Function(List<dynamic> raw) onRaw}); Future<List<dynamic>> loadLocal(); Future<bool> sync(); }`
    - `sync()` : un seul appel réseau à la fois, et les appels simultanés reçoivent le même `Future`. Si `fetchRaw` lève une exception ou que `saveIfValid` renvoie `false`, `sync()` renvoie `false` sans appeler `onRaw`. Sinon, il appelle `onRaw(raw)` et renvoie `true`.
  - `Future<dynamic> CantiqueModelRepo.getWhereRaw(Map<String, dynamic> where)` : `value.data` si le statut est 200, sinon `null`. Les exceptions sont propagées.
  - Dans `offline_providers.dart` :
    - `final downloadStatusProvider = StateProvider<DownloadStatus>((ref) => DownloadStatus.empty);`
    - `final offlineProvider = Provider<OfflineService>((ref) => OfflineService(ref));`
    - `class OfflineService { Future<void> ensureLoaded(); Future<bool> sync(); bool hasAudio(CantiqueModel c); String? localAudioPath(CantiqueModel c); void prioritize(CantiqueModel c); }`
  - `Future<List<CantiqueModel>> CantiqueController.geCantiques({bool waitForServer = false})`

**Comportement d'`OfflineService`** :
- Il initialise paresseusement, une seule fois, les dossiers (`path_provider`), `CantiqueStore` (`loadBundled` = `rootBundle.loadString('assets/data/cantiques.json')`), `AudioDownloader` (`fetch` = `Dio().download(url, savePath)`, `onStatus` écrit dans `downloadStatusProvider`) et `CantiqueSync`.
- `onRaw(raw)` remplit `listCantiqueRepo` avec `raw.map(CantiqueModel.fromMap)`, puis appelle `downloader.start(raw)` et `downloader.deleteOrphans(raw)`.
- `ensureLoaded()` : si `listCantiqueRepo` est vide, il charge `loadLocal()`, remplit `listCantiqueRepo` et appelle `downloader.start(raw)` (sans `deleteOrphans`, car la copie peut être ancienne).
- `hasAudio(c)` = `c.song_url != Urls.IHOST`.
- `localAudioPath(c)` renvoie le chemin si `hasAudio` et que le fichier existe, sinon `null`.

**`geCantiques`** :
1. `await ref.read(offlineProvider).ensureLoaded();`
2. `final s = ref.read(offlineProvider).sync();`
3. Si `waitForServer`, `await s.timeout(Duration(seconds: 20), onTimeout: () => false)`.
4. `return ref.read(listCantiqueRepo);`

- [ ] **Step 1: Write the failing tests**, avec un vrai `CantiqueStore` sur un dossier temporaire et `loadBundled` qui renvoie `'[{"id":1}]'` :
  - `loadLocal returns bundled first` : `await sync.loadLocal()` vaut `[{'id': 1}]`
  - `successful sync saves and calls onRaw` : `fetchRaw` renvoie `[{'id': 2}]`. `sync()` renvoie `true`, `onRaw` a reçu `[{'id': 2}]`, et `loadLocal()` vaut maintenant `[{'id': 2}]`
  - `keeps list when server returns invalid body` : pour chacun de `[]`, `{'message': 'error'}` et `null`, `sync()` renvoie `false`, `onRaw` n'est pas appelé, et `loadLocal()` vaut toujours `[{'id': 1}]`
  - `network exception returns false` : `fetchRaw` lève `Exception('offline')`, `sync()` renvoie `false` et ne propage pas l'exception
  - `concurrent sync calls share one request` : `fetchRaw` compte ses appels et attend un `Completer`. Avec `final a = sync.sync(); final b = sync.sync();`, puis complétion, on a `calls == 1` et `await a == await b`. Un troisième `sync()` après la fin refait un appel (`calls == 2`)

- [ ] **Step 2: Run** `flutter test test/offline/cantique_sync_test.dart`. Attendu : FAIL.

- [ ] **Step 3: Implement** `CantiqueSync`, `getWhereRaw`, `offline_providers.dart` et le nouveau `geCantiques` comme décrit ci-dessus.

- [ ] **Step 4: Run** `flutter test test/offline/` et `flutter analyze lib`. Attendu : tous les tests PASS et `0` erreur.

- [ ] **Step 5: Commit** : `feat(offline): synchronisation silencieuse et chargement local d'abord`

---

### Task 4: Écrans : démarrage sans attendre le réseau, rafraîchissement automatique, « tirer pour rafraîchir »

**Files:**
- Modify: `lib/screens/home_page.dart:312-317` (`checkLoginAndStat`)
- Modify: `lib/screens/simple_user/liste_cantique.dart:35,103,121,210-214`
- Modify: `lib/screens/simple_user/recherche.dart:35,96,104-110,121`
- Modify: `lib/screens/simple_user/liste_favorite.dart:37-40`

**Interfaces:**
- Consumes: `geCantiques({bool waitForServer})` (tâche 3).

- [ ] **Step 1: `checkLoginAndStat`** devient `await ref.read(CantiqueCrudController).geCantiques();`, suivi des statistiques lancées **sans** `await` : `ref.read(statController).getMyStat().then((_) => ref.read(statController).updateStat(0, 1)).catchError((e) => log(e));`. Supprimer la réaffectation `ref.read(listCantiqueRepo.notifier).state = allCantique;`, ici comme dans `liste_cantique.dart:213`.

- [ ] **Step 2: Écrans de liste.** Là où une liste affichée provient de `ref.read(listCantiqueRepo)` dans `build` ou dans `ListOfResults(...)`, utiliser `ref.watch(listCantiqueRepo)`. Le filtrage de la recherche continue d'utiliser `ref.read` dans ses callbacks. Les `onRefresh` (favoris, liste) appellent `geCantiques(waitForServer: true)` avec `await`. Les écrans favoris et sommaire A-Z, qui passent par un `FutureBuilder` ou un `FutureProvider` sur `getFavoriteCantique` ou `getAbcCantique`, recalculent quand `listCantiqueRepo` change : ajouter un `ref.watch(listCantiqueRepo)` dans `build` pour déclencher la reconstruction.

- [ ] **Step 3: Vérification manuelle sur l'émulateur** (le projet n'a pas de tests de widgets) :
  1. `adb shell cmd connectivity airplane-mode enable`
  2. `adb shell pm clear com.pirc.cantique`
  3. `flutter run`

  Attendu : l'Accueil s'affiche, « Cantiques » liste 107 entrées, et le numéro `1` puis GO ouvre « Mi wa na mi 'nọ pọ do sẹn Jesu ». Désactiver ensuite le mode avion et faire « tirer pour rafraîchir » dans les favoris : pas d'erreur, et la liste reste pleine.

- [ ] **Step 4: Commit** : `feat(offline): écrans en lecture locale, statistiques non bloquantes`

---

### Task 5: Lecteur : audio local d'abord, priorité de téléchargement et pastille

**Files:**
- Create: `lib/offline/audio_badge.dart`
- Modify: `lib/screens/simple_user/play_music.dart` (`initState`, `setAudio` vers la ligne 64, zone du lecteur vers la ligne 243, suppression de `download()` vers les lignes 509-531 et de l'ancien bloc commenté vers les lignes 356-400)
- Test: `test/offline/cantique_sync_test.dart` (ajout du test `hasAudio`)

**Interfaces:**
- Consumes: `offlineProvider` (`hasAudio`, `localAudioPath`, `prioritize`) et `downloadStatusProvider` (tâche 3).
- Produces: `class AudioOfflineBadge extends ConsumerWidget { const AudioOfflineBadge({Key? key, required this.cantique}) : super(key: key); final CantiqueModel cantique; }`

- [ ] **Step 1: Test `hasAudio`.** Rendre la règle testable sans `Ref` en l'extrayant dans `bool cantiqueHasAudio(CantiqueModel c)`, dans `offline_providers.dart` (utilisée par `OfflineService.hasAudio`). Tests :
  - `CantiqueModel.fromMap({'id':1,'numero':1,'title':'t','song_url':'','melodie':'*','active':1})` donne `false`
  - la même chose avec `'song_url':'storage/a.mp3'` donne `true`

  Lancer le test : FAIL, puis implémenter, puis PASS.

- [ ] **Step 2: `setAudio`** : `final local = ref.read(offlineProvider).localAudioPath(widget.cantique);` puis `setSource(local != null ? DeviceFileSource(local) : UrlSource(widget.cantique.song_url))`. Dans `initState`, si `hasAudio` et pas de fichier local, appeler `ref.read(offlineProvider).prioritize(widget.cantique)`. Le test `if (widget.cantique.song_url.isNotEmpty)` de la ligne 243 devient `if (ref.read(offlineProvider).hasAudio(widget.cantique))`.

- [ ] **Step 3: `AudioOfflineBadge`** : il fait `ref.watch(downloadStatusProvider)` pour se reconstruire.
  - Si `localAudioPath != null` : `Icon(Icons.offline_pin, color: Colors.green, size: 18)` et le texte « Disponible hors connexion » (vert, taille 12), centrés, avec un padding bas de 10. Reprendre la maquette.
  - Sinon, si `phase == downloading` : un `SizedBox(12x12, CircularProgressIndicator(strokeWidth: 2))` et « Téléchargement de l'audio… » (taille 12).
  - Sinon : `SizedBox.shrink()`.

  Il remplace `AudioOfflineBadgeSpike` dans `play_music.dart`.

- [ ] **Step 4: Run** `flutter test test/offline/` et `flutter analyze lib`. Attendu : PASS et `0` erreur.

- [ ] **Step 5: Vérification manuelle** :
  1. Avec réseau, ouvrir le cantique n°1 et attendre la pastille verte.
  2. `adb shell cmd connectivity airplane-mode enable`.
  3. Rouvrir le cantique n°1 et appuyer sur lecture.

  Attendu : le son joue, et `adb shell run-as com.pirc.cantique ls files/audios` (ou `app_flutter/audios`) liste le fichier.

- [ ] **Step 6: Commit** : `feat(offline): lecture de l'audio local et pastille hors connexion`

---

### Task 6: Bandeau de l'Accueil et retrait de la maquette

**Files:**
- Create: `lib/offline/download_banner.dart`
- Modify: `lib/screens/home_page.dart` (remplacer `DownloadBannerSpike` et son import)
- Modify: `lib/screens/simple_user/play_music.dart` (retirer l'import de la maquette)
- Delete: `lib/spike/download_banner_spike.dart`

**Interfaces:**
- Consumes: `downloadStatusProvider`, `DownloadPhase` (tâches 2 et 3).
- Produces: `class DownloadBanner extends ConsumerStatefulWidget { const DownloadBanner({Key? key}) : super(key: key); }`

**Comportement :**
- Il fait `ref.watch(downloadStatusProvider)`.
- `downloading` et `paused` : même rendu que les états correspondants de la maquette (icônes `download_rounded` et `wifi_off`, textes exacts, compteur `done/total`, barre `done/total`, orange en pause).
- `finished` : la coche verte et le message s'affichent, et un `Timer` de 4 s met `downloadStatusProvider` à `DownloadStatus(done, total, DownloadPhase.idle)`. Annuler le timer dans `dispose`.
- `idle` : `SizedBox.shrink()`.
- Il est enveloppé dans un `AnimatedSize` de 250 ms.

- [ ] **Step 1: Implement `DownloadBanner`** en reprenant le rendu de la maquette, puis remplacer la maquette dans `home_page.dart`, supprimer `lib/spike/`, et vérifier que `grep -rn "MAQUETTE\|spike" lib` ne renvoie rien.

- [ ] **Step 2: Run** `flutter analyze lib` et `flutter test test/offline/`. Attendu : `0` erreur et PASS.

- [ ] **Step 3: Vérification de bout en bout sur l'émulateur :**
  1. `adb shell pm clear com.pirc.cantique`, puis `flutter run`, avec réseau. Le bandeau défile jusqu'à `34/34`, affiche « Tous les cantiques sont disponibles hors connexion » puis disparaît. Capture d'écran.
  2. Pendant un nouveau téléchargement (après un nouveau `pm clear`), activer le mode avion vers 10/34 : le bandeau passe en pause (orange). Désactiver le mode avion : il reprend en 30 s au plus.
  3. Relancer l'app avec tout déjà téléchargé : pas de bandeau.
  4. En mode avion, relancer l'app : la liste est complète et un audio joue.

- [ ] **Step 4: Commit** : `feat(offline): bandeau de téléchargement sur l'Accueil`
