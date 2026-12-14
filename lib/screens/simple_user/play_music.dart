import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cantique/components/app_text.dart';
import 'package:cantique/controllers/Cantique_crudControlller.dart';
import 'package:cantique/controllers/settings_controller.dart';
import 'package:cantique/models/cantique_model.dart';
import 'package:cantique/utils/app_const.dart';
import 'package:cantique/utils/app_func.dart';
import 'package:cantique/utils/app_styles.dart';
import 'package:cantique/utils/providers.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../offline/audio_badge.dart';
import '../../offline/audio_labels.dart';
import '../../utils/couplet_labels.dart';
import '../../utils/share_text.dart';
import '../../offline/offline_providers.dart';


class PlayMusics extends ConsumerStatefulWidget {
  PlayMusics({Key? key, required this.cantique}) : super(key: key);
  CantiqueModel cantique;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _PlayMusicsState();
}

class _PlayMusicsState extends ConsumerState<PlayMusics> {
  //late Future<ListResult> futuresFiles;

  TextEditingController controller = TextEditingController();
  final audiPlayer = AudioPlayer();
  bool isPlaying = false;
  Duration duration = Duration.zero;
  Duration position = Duration.zero;
  final List<StreamSubscription> _audioSubs = [];
  int? _audioLoadedFor;
  bool _sourceReady = false;
  bool _sourceIsLocal = false;

  final TransformationController _controller1 = TransformationController();

  @override
  void dispose() {
    controller.dispose();
    _controller1.dispose();
    for (final sub in _audioSubs) {
      sub.cancel();
    }
    audiPlayer.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    setDernierQuantique();
    checkMyFavorite();

    _audioSubs.add(audiPlayer.onPlayerStateChanged.listen((event) {
      if (!mounted) return;
      setState(() {
        isPlaying = event == PlayerState.playing;
      });
    }));
    _audioSubs.add(audiPlayer.onDurationChanged.listen((event) {
      if (!mounted) return;
      setState(() {
        duration = event;
      });
    }));
    _audioSubs.add(audiPlayer.onPositionChanged.listen((event) {
      if (!mounted) return;
      setState(() {
        position = event;
      });
    }));
  }

  double scale = 1;

  /// Charge la source une seule fois par cantique : fichier local s'il existe, sinon flux en ligne.
  Future setAudio() async {
    final offline = ref.read(offlineProvider);
    final cantique = widget.cantique;
    if (_audioLoadedFor == cantique.id) return;
    final switching = _audioLoadedFor != null;
    _audioLoadedFor = cantique.id;
    if (switching) {
      // Changement de cantique (suivant / précédent) : couper l'ancien audio et remettre le compteur à zéro.
      position = Duration.zero;
      duration = Duration.zero;
      isPlaying = false;
      await audiPlayer.stop();
    }
    _sourceReady = false;
    _sourceIsLocal = false;
    if (!offline.hasAudio(cantique)) return;
    final local = offline.localAudioPath(cantique);
    if (local == null) offline.prioritize(cantique);
    try {
      await audiPlayer.setSource(local != null ? DeviceFileSource(local) : UrlSource(cantique.song_url));
      _sourceReady = true;
      _sourceIsLocal = local != null;
    } catch (e) {
      // Sans Internet et sans fichier local : on réessaiera au moment d'appuyer sur lecture.
      log("audio non chargé: $e");
    }
  }

  /// Lecture : passe au fichier local s'il vient d'être téléchargé, sinon réessaie la source ;
  /// prévient l'utilisateur si la musique n'est pas encore sur le téléphone et qu'il n'y a pas Internet.
  Future<void> _play() async {
    final local = ref.read(offlineProvider).localAudioPath(widget.cantique);
    try {
      if (local == null) {
        // Le lecteur ne signale pas l'échec d'un flux sans Internet : on vérifie d'abord que le serveur répond.
        await Dio(BaseOptions(connectTimeout: const Duration(seconds: 6), receiveTimeout: const Duration(seconds: 6)))
            .head(widget.cantique.song_url);
      }
      if (local != null && !_sourceIsLocal) {
        await audiPlayer.setSource(DeviceFileSource(local));
        _sourceReady = true;
        _sourceIsLocal = true;
      } else if (!_sourceReady) {
        await audiPlayer.setSource(UrlSource(widget.cantique.song_url));
        _sourceReady = true;
      }
      await audiPlayer.resume();
    } catch (e) {
      _sourceReady = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(playUnavailableMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    widget.cantique.couplets!.sort((e,b)=>e.ordre.compareTo(b.ordre));
    setAudio();
    return Scaffold(
      appBar: AppBar(
        title: Text(StringData.lyrics),
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            //color: getWhite(context),
          ),
          onPressed: (() => Navigator.pop(context)),
        ),
        actions: [
          ref.watch(darkFutureProvider).when(
              data: (data) {
                return IconButton(
                  onPressed: (() async {
                    ref.read(settingsController).saveDark(!data);
                  }),
                  icon: Icon(data ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
                );
              },
              error: errorLoading,
              loading: loadingError),
          IconButton(
            tooltip: "Partager le texte",
            onPressed: (() {
              SharePlus.instance.share(ShareParams(
                text: cantiqueShareText(widget.cantique),
                subject: "Cantique ${widget.cantique.numero} – ${widget.cantique.title}",
              ));
            }),
            icon: const Icon(Icons.share),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: InteractiveViewer(
          //clipBehavior: Clip.none,
          transformationController: _controller1,
          //panEnabled: false,
          scaleEnabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
            const SizedBox(
              height: 20,
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: getSize(context).width * 0.07),

              //color: Colors.green[100],
              /*    child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 60,
                    width: getSize(context).width * 0.6,
                    child: TextFormField(
                      controller: controller,
                      decoration: InputDecoration(
                        hintText: StringData.entrerNumero,
                        hintStyle: TextStyle(
                          color: getPrimaryColor(context),
                        ),
                        focusColor: getPrimaryColor(context),
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 3,
                  ),
                  AppButton(
                    height: 35,
                    width: 75,
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(2.0),
                            child: AppText(
                              StringData.go,
                              color: getWhite(context),
                              isNormal: false,
                              size: 20,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 1.0, top: 1),
                            child: Icon(
                              CupertinoIcons.forward,
                              color: getWhite(context),
                            ),
                          ),
                        ]),
                    onTap: () => log("go button taped"),
                  ),
                ],
              ),*/
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: AppText(
                widget.cantique.numero.toString() + "- " + widget.cantique.title,
                size: 25,
                color: getPrimaryColor(context),
                isNormal: false,
                maxLines: 2,
                align: TextAlign.center,
                weight: FontWeight.bold,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(
              height: 15,
            ),
            AppText(
              "Mélodie: ${widget.cantique.melodie}",
              size: 20,
              align: TextAlign.center,
              color: getPrimaryColor(context),
              isNormal: false,
            ),
            const SizedBox(
              height: 20,
            ),
            ...List.generate(widget.cantique.couplets!.length, (index) {
              var couplet = widget.cantique.couplets![index];
              // Recalculé à chaque affichage : reste juste après « suivant » / « précédent ».
              String key = coupletLabels(widget.cantique.couplets!)[index];
              String content = couplet.contenu;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  AppText(
                    key,
                    align: TextAlign.center,
                    weight: FontWeight.bold,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: AppText(
                      content,
                      size: 16,
                      align: TextAlign.center,
                    ),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                ],
              );
            }).toList(),
            const SizedBox(
              height: 20,
            ),
            if (ref.read(offlineProvider).hasAudio(widget.cantique))
              Column(
                children: [
                  AudioOfflineBadge(cantique: widget.cantique),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(formatTime(position)),
                        Slider(
                            min: 0,
                            max: 100,
                            value: duration.inSeconds == 0
                                ? 0
                                : position.inSeconds.toDouble() * 100 / duration.inSeconds.toDouble(),
                            onChanged: ((value) async {
                              final position = Duration(seconds: value * duration.inSeconds.toDouble() ~/ 100);
                              await audiPlayer.seek(position);
                              await audiPlayer.resume();
                            })),
                        Text(formatTime(duration - position)),
                      ],
                    ),
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      InkWell(
                        onTap: (() async {
                          if (!isPlaying) {
                            await _play();
                          }
                        }),
                        child: Container(
                          height: 30,
                          width: 70,
                          padding: const EdgeInsets.only(
                            bottom: 8,
                            top: 6,
                          ),
                          decoration: BoxDecoration(
                            color: !isPlaying ? Colors.green : Colors.grey,
                            shape: BoxShape.rectangle,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          //child: IconButton(
                          child: Icon(
                            Icons.play_arrow,
                            color: getWhite(context),
                            size: 20,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: (() async {
                          if (isPlaying) {
                            await audiPlayer.pause();
                          }
                        }),
                        child: Container(
                          height: 30,
                          width: 70,
                          padding: const EdgeInsets.only(
                            bottom: 8,
                            top: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isPlaying ? getBackCont(context) : Colors.grey,
                            shape: BoxShape.rectangle,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          //child: IconButton(
                          child: Icon(
                            Icons.pause,
                            color: getWhite(context),
                            size: 20,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: (() async {
                          if (isPlaying || position.inSeconds != 0) {
                            await audiPlayer.seek(const Duration(seconds: 0));
                            await audiPlayer.pause();
                          }
                        }),
                        child: Container(
                          height: 30,
                          width: 70,
                          padding: const EdgeInsets.only(
                            bottom: 8,
                            top: 6,
                          ),
                          decoration: BoxDecoration(
                            color: (isPlaying || position.inSeconds != 0) ? Colors.red : Colors.grey,
                            shape: BoxShape.rectangle,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Icon(
                            Icons.square,
                            color: getWhite(context),
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                ],
              ),
          ]),
        ),
      ),
      bottomNavigationBar: Container(
        height: 60,
        color: getBackCont(context),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconButton(
                onPressed: (() async {
                  int currentId = ref.read(listCantiqueRepo).indexOf(widget.cantique);

                  if (currentId>0) {
                    setState(() {
                      widget.cantique = ref.read(listCantiqueRepo)[currentId-1];
                      checkMyFavorite();
                    });
                  } else {
                    showFlushBar(context, "Recherche", "Vous êtes sur le premier cantique");
                  }
                }),
                icon: Icon(
                  Icons.arrow_back_ios,
                  color: getWhite(context),
                )),
            IconButton(
                onPressed: (() {
                  setState(() {
                    scale -= 0.1;
                    _controller1.value = Matrix4.identity()..scale(scale);
                  });
                }),
                icon: Icon(
                  Icons.zoom_out,
                  color: getWhite(context),
                )),
            IconButton(
                onPressed: (() async {
                  StringData.addToFavorite = !isFavorite;
                  StringData.favoriteId = widget.cantique.id;
                  await ref.read(CantiqueCrudController).likeOrUnlikeCantique();
                  checkMyFavorite();
                }),
                icon: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: getWhite(context),
                )),
            IconButton(
              onPressed: (() {
                setState(() {
                  scale += 0.1;
                  _controller1.value = Matrix4.identity()..scale(scale);
                });
              }),
              icon: const Icon(Icons.zoom_in),
              color: getWhite(context),
            ),
            IconButton(
              onPressed: (() async {
                StringData.id = widget.cantique.id + 1;
                int currentId = ref.read(listCantiqueRepo).indexOf(widget.cantique);

                if (currentId<ref.read(listCantiqueRepo).length-1) {
                  setState(() {
                    widget.cantique = ref.read(listCantiqueRepo)[currentId+1];
                    checkMyFavorite();
                  });
                } else {
                  showFlushBar(context, "Recherche", "Vous êtes sur le dernier cantique");
                }
              }),
              icon: Icon(
                Icons.arrow_forward_ios,
                color: getWhite(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String formatTime(Duration position) {
    int seconds = position.inSeconds.toInt();

    String minuteString = '${(seconds / 60).floor() < 10 ? 0 : ''}${(seconds / 60).floor()}';
    String secondString = '${seconds % 60 < 10 ? 0 : ''}${seconds % 60}';
    return '$minuteString:$secondString';
  }

  Map<String, String> treatContent(contenu) {
    List<String> c = contenu.toString().split(separator2);
    if (int.tryParse(c[0]) is int) {
      return {(int.tryParse(c[0])).toString(): c[1]};
    }

    return {"Refrain": c[1]};
  }

  bool isFavorite = false;
  checkMyFavorite() async {
    List<CantiqueModel> list = await ref.read(CantiqueCrudController).getFavoriteCantique();
    isFavorite = list.where((element) => element.id==widget.cantique.id).isNotEmpty;
    setState(() {

    });
  }

  void setDernierQuantique() {
    ref.read(statController).updateStat(widget.cantique.id, 0);
  }
}
