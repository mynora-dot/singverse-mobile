import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/design.dart';
import '../../core/app_state.dart';
import '../../core/models.dart';
import '../library/connection.dart';
import '../library/widgets.dart';
import '../singing/actions.dart';
import '../singing/works_page.dart';
import 'karaoke_obsidian_kit.dart';
import 'karaoke_player_page.dart';
import 'karaoke_studio_page.dart';
import 'player_lyrics.dart';

Widget performancePage(AppState state) => state.recording || state.countdown > 0
    ? PlayerPage(state: state)
    : state.workId.isNotEmpty
    ? ReviewPage(state: state, id: state.workId)
    : state.pendingReviewId.isNotEmpty
    ? ReviewPage(state: state, id: state.pendingReviewId)
    : PlayerPage(state: state);

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.state, this.song});
  final AppState state;
  final Song? song;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage>
    with SingleTickerProviderStateMixin {
  static const _qualities = ['1080P', '4K HDR', '720P'];

  final GlobalKey _videoViewKey = GlobalKey();
  late final AnimationController _studioTransition;
  late final Animation<double> _studioCurve;

  List<TextLine> lines = [];
  String? lyricsSong, lyricError, openError, recordingError;
  bool lyricsLoading = true;
  bool opening = false;
  bool actionBusy = false;
  bool allowPop = false;
  int lyricsGeneration = 0;
  String recordedTake = '', reviewed = '';
  bool forcedLandscape = false;
  bool landscape = false;
  bool controlsVisible = true;
  Timer? controlsTimer;

  // Dual-page shared state (Page 1 <-> Page 2).
  bool inStudio = false;
  bool expandedLyrics = false;
  bool losslessRecording = true;
  int qualityIdx = 0;

  // Studio mixer & recording UI state.
  String reverbMode = '录音棚';
  bool monitorOn = true;
  int vocalVolume = 78;
  int recElapsedMs = 0;
  bool _suppressAutoReview = false;

  // Toast overlay state.
  String? _toastMessage;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _studioTransition = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _studioCurve = CurvedAnimation(
      parent: _studioTransition,
      curve: const Cubic(0.32, 0.72, 0, 1),
      reverseCurve: const Cubic(0.32, 0.72, 0, 1),
    );

    reviewed = widget.state.takeId;
    if (widget.state.recording || widget.state.countdown > 0) {
      recordedTake = widget.state.takeId;
      inStudio = true;
      _studioTransition.value = 1.0;
    }
    widget.state.performance.addListener(_watch);
    if (widget.song != null) {
      opening = true;
      unawaited(_prepare());
    } else {
      unawaited(_loadLyrics(widget.state.current));
    }
  }

  @override
  void dispose() {
    lyricsGeneration++;
    controlsTimer?.cancel();
    _toastTimer?.cancel();
    _studioTransition.dispose();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    if (widget.state.nativeEnabled) {
      unawaited(widget.state.command('subtitleInset', .08));
    }
    widget.state.performance.removeListener(_watch);
    if (forcedLandscape) {
      unawaited(
        SystemChrome.setPreferredOrientations(DeviceOrientation.values),
      );
    }
    super.dispose();
  }

  void _showToast(String message) {
    if (!mounted) return;
    _toastTimer?.cancel();
    setState(() => _toastMessage = message);
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _toastMessage = null);
    });
  }

  bool get _ready =>
      !opening &&
      openError == null &&
      ['PLAYING', 'PAUSED', 'ENDED'].contains(widget.state.playbackState) &&
      widget.state.tracks.any((t) => t['type'] == 'audio');

  bool get _preparingPlayback =>
      opening ||
      ['PREPARING', 'BUFFERING'].contains(widget.state.playbackState);

  String? get _playbackFailure =>
      openError ??
      (['ERROR', 'AUTH_REQUIRED'].contains(widget.state.playbackState)
          ? widget.state.playbackError.isNotEmpty
                ? widget.state.playbackError
                : '歌曲暂时无法播放'
          : null);

  Future<void> _prepare({
    Song? targetSong,
    bool compatible = false,
    bool retry = false,
  }) async {
    final song = targetSong ?? widget.song ?? widget.state.current;
    if (song == null) return;
    if (mounted) {
      setState(() {
        opening = true;
        openError = null;
      });
    }
    try {
      await widget.state.play(
        song,
        force: compatible,
        reuseAttempt: retry,
        start: targetSong != null
            ? 0
            : (song.data['positionMs'] as num? ?? 0).toInt(),
      );
      if (mounted) await _loadLyrics(widget.state.current ?? song);
    } catch (e) {
      if (mounted) setState(() => openError = e.toString());
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  Future<void> _loadLyrics(Song? song) async {
    if (song == null || widget.state.workId.isNotEmpty) {
      if (mounted) setState(() => lyricsLoading = false);
      return;
    }
    final generation = ++lyricsGeneration;
    lyricsSong = song.id;
    if (mounted) {
      setState(() {
        lyricsLoading = true;
        lyricError = null;
        lines = [];
      });
    }
    try {
      final data = await widget.state.get(
        '/api/v1/mobile/library/songs/${Uri.encodeComponent(song.id)}/text-tracks',
      ) as Json;
      if (mounted && generation == lyricsGeneration) {
        final display = PlayerLyrics.fromTracks(
          (data['items'] as List).cast<Json>(),
          song,
        );
        setState(() {
          lines = display.lines;
        });
      }
    } catch (_) {
      if (mounted && generation == lyricsGeneration) {
        setState(() => lyricError = '歌词暂不可读');
      }
    } finally {
      if (mounted && generation == lyricsGeneration) {
        setState(() => lyricsLoading = false);
      }
    }
  }

  void _watch() {
    final state = widget.state;
    if (!opening && state.current?.id != lyricsSong && state.workId.isEmpty) {
      unawaited(_loadLyrics(state.current));
    }
    if (state.recording) {
      recordedTake = state.takeId;
      final nativeMs = (state.singing['recordedMs'] as num?)?.toInt() ?? 0;
      if (nativeMs > recElapsedMs) {
        recElapsedMs = nativeMs;
      }
    }
    if (!_suppressAutoReview &&
        !inStudio &&
        state.countdown == 0 &&
        recordedTake.isNotEmpty &&
        state.takeId == recordedTake &&
        reviewed != state.takeId &&
        ['FINALIZING', 'PREVIEW', 'FAILED'].contains(state.singingPhase)) {
      final id = state.takeId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            state.takeId == id &&
            reviewed != id &&
            ModalRoute.of(context)?.isCurrent == true) {
          reviewed = id;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: 'review'),
              builder: (_) => ReviewPage(state: state, id: id),
            ),
          );
        }
      });
    }
  }

  Future<void> _close() async {
    if (widget.state.countdown > 0) {
      await widget.state.command('cancelCountdown');
    }
    if (!mounted) return;
    if (widget.state.recording) {
      _showToast('仍在录音，可通过底部播放器返回');
    }
    setState(() => allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _toggleOrientation() async {
    forcedLandscape = true;
    await SystemChrome.setPreferredOrientations(
      MediaQuery.orientationOf(context) == Orientation.landscape
          ? [DeviceOrientation.portraitUp]
          : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
  }

  void _updateLandscapeMode(bool wide) {
    if (landscape == wide) return;
    landscape = wide;
    controlsVisible = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          wide ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
        ),
      );
      _armLandscapeControls();
    });
  }

  void _armLandscapeControls() {
    controlsTimer?.cancel();
    if (!mounted || !landscape || !controlsVisible || !widget.state.isPlaying) {
      return;
    }
    controlsTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted && landscape && widget.state.isPlaying) {
        setState(() => controlsVisible = false);
      }
    });
  }

  Future<void> _togglePlay() => uiTask(context, () async {
    final state = widget.state;
    if (!_ready || state.taking) return;
    await state.command(state.isPlaying ? 'pause' : 'play');
  });

  Future<void> _seekTo(int ms) => uiTask(context, () async {
    final state = widget.state;
    if (!_ready || state.taking) return;
    await state.command('seek', ms.clamp(0, state.durationMs));
  });

  Future<void> _toggleVocal({bool studio = false}) => uiTask(context, () async {
    final state = widget.state;
    if (!_ready || state.taking) return;
    final wantBacking = state.audioRole != 'backing';
    if (wantBacking && state.backingMapped) {
      await state.command('useRole', 'backing');
      _showToast(studio ? '已切回纯伴奏' : '已切换至纯伴奏');
    } else if (!wantBacking && state.originalMapped) {
      await state.command('useRole', 'original');
      _showToast(studio ? '已开启原唱导唱' : '已切换至原唱');
    } else if (state.backingMapped) {
      await state.command('useRole', 'backing');
      _showToast(studio ? '已切回纯伴奏' : '已切换至纯伴奏');
    } else if (state.originalMapped) {
      await state.command('useRole', 'original');
      _showToast(studio ? '已开启原唱导唱' : '已切换至原唱');
    } else {
      _showToast('此歌曲暂无可切换音轨');
    }
  });

  Future<void> _toggleFavorite(Song song) => uiTask(context, () async {
    final wasFav = widget.state.isFavorite(song);
    await widget.state.favorite(song);
    _showToast(wasFav ? '已取消收藏' : '已收藏到喜欢歌单');
  });

  Future<void> _selectSong(Song song) async {
    await _prepare(targetSong: song);
    _showToast('已切换：${song.title}');
  }

  Future<void> _retryPlayback({bool compatible = false}) async {
    if (!widget.state.authenticated) {
      await openConnection(context, widget.state);
      if (!mounted || !widget.state.authenticated) return;
    }
    await _prepare(compatible: compatible, retry: true);
  }

  // -------------------- Page 1 <-> Page 2 Transitions --------------------

  Future<void> _enterStudio() async {
    final state = widget.state;
    if (state.backingMapped && state.audioRole != 'backing' && !state.taking) {
      unawaited(state.command('useRole', 'backing'));
    }
    if (state.isPlaying && !state.taking) {
      unawaited(state.command('pause'));
    }
    setState(() {
      inStudio = true;
      _suppressAutoReview = true;
    });
    unawaited(_studioTransition.forward());
    _showToast('已进入录唱棚，自动切至伴奏');
  }

  Future<void> _exitStudio() async {
    final state = widget.state;
    if (state.countdown > 0) {
      await state.command('cancelCountdown');
    }
    if (state.recording) {
      await state.endTake();
    }
    if (state.isPlaying) {
      unawaited(state.command('pause'));
    }
    if (!mounted) return;
    setState(() {
      inStudio = false;
      recElapsedMs = 0;
      _suppressAutoReview = false;
    });
    unawaited(_studioTransition.reverse());
  }

  // -------------------- Page 2 Studio Recording Actions --------------------

  Future<void> _toggleStudioRecord() => uiTask(context, () async {
    if (actionBusy) return;
    setState(() {
      actionBusy = true;
      recordingError = null;
    });
    final state = widget.state;
    try {
      if (state.countdown > 0) {
        await state.command('cancelCountdown');
        return;
      }
      if (state.recording) {
        final nativeMs = (state.singing['recordedMs'] as num?)?.toInt() ?? 0;
        recElapsedMs = math.max(recElapsedMs, math.max(nativeMs, 1000));
        await state.endTake();
        _showToast('已暂停录唱，可继续或点右侧完成');
        return;
      }
      if (await confirmRecording(context, state)) {
        reviewed = state.takeId;
        await state.command('record', true);
        _showToast('正在录唱…');
      }
    } catch (e) {
      if (mounted) {
        final msg = e is FormatException
            ? e.message
            : e is PlatformException
            ? e.message ?? '录音准备失败，请重试。'
            : e.toString();
        setState(() => recordingError = msg);
        _showToast(msg);
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  });

  Future<void> _toggleLoop() => uiTask(context, () async {
    final state = widget.state;
    if (state.durationMs <= 0 || state.taking) return;
    if (state.rangeB > state.rangeA) {
      await state.command('range', {'a': 0, 'b': 0});
      _showToast('已切换为全曲录唱');
      return;
    }
    final dur = state.durationMs;
    final loopA = (dur * 0.25).round().clamp(0, dur);
    final loopB = (dur * 0.50).round().clamp(loopA + 1000, dur);
    await state.command('range', {'a': loopA, 'b': loopB});
    await state.command('seek', loopA);
    _showToast('已开启高潮片段唱');
  });

  Future<void> _restartStudio() => uiTask(context, () async {
    final state = widget.state;
    if (state.countdown > 0) {
      await state.command('cancelCountdown');
    }
    if (state.recording) {
      await state.endTake();
    }
    final hasLoop = state.rangeB > state.rangeA;
    final target = hasLoop ? state.rangeA : 0;
    await state.command('restart', target);
    if (mounted) {
      setState(() => recElapsedMs = 0);
    }
    _showToast(hasLoop ? '已回到选段起点准备重录' : '已重置进度准备重录');
  });

  Future<void> _handleStudioFinishTap() async {
    final state = widget.state;
    final nativeMs = (state.singing['recordedMs'] as num?)?.toInt() ?? 0;
    final totalRec = math.max(nativeMs, recElapsedMs);
    if (!state.recording && totalRec <= 0) {
      _showToast('请先点击中间红色按钮开始录唱');
      return;
    }
    if (state.recording) {
      recElapsedMs = math.max(totalRec, 1000);
      await state.endTake();
    }
  }

  Future<void> _discardAndReRecord() async {
    await _restartStudio();
    _showToast('已准备好重新录制');
  }

  Future<void> _saveAndReturn() async {
    final state = widget.state;
    final pendingId = state.pendingReviewId.isNotEmpty
        ? state.pendingReviewId
        : (recordedTake.isNotEmpty ? recordedTake : '');
    if (pendingId.isNotEmpty &&
        ['FINALIZING', 'PREVIEW'].contains(state.singingPhase)) {
      reviewed = pendingId;
      if (!mounted) return;
      unawaited(
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'review'),
            builder: (_) => ReviewPage(state: state, id: pendingId),
          ),
        ),
      );
      return;
    }
    await _exitStudio();
    _showToast('作品已保存至草稿箱');
  }

  // -------------------- Shared Video & Overlays --------------------

  Widget _buildVideoSurface(Song song) {
    final state = widget.state;
    final isVideo = song.mediaType == 'VIDEO';
    return Stack(
      key: const ValueKey('player-video'),
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: KaraokeObsidianColors.videoSurface,
          child: isVideo
              ? Center(
                  child: AspectRatio(
                    aspectRatio: state.videoAspect,
                    child: state.nativeEnabled
                        ? AndroidView(
                            key: _videoViewKey,
                            viewType: 'singverse/video',
                          )
                        : const Center(
                            child: Icon(
                              Icons.music_video_rounded,
                              size: 56,
                              color: Colors.white38,
                            ),
                          ),
                  ),
                )
              : Center(
                  child: Artwork(
                    state: state,
                    path: song.cover,
                    revision: song.coverVersion,
                    label: song.title,
                    size: 180,
                  ),
                ),
        ),
        if (_playbackFailure != null || _preparingPlayback)
          ColoredBox(
            key: const ValueKey('player-video-feedback'),
            color: KaraokeObsidianColors.background.withValues(alpha: 0.92),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _buildPlaybackFeedback(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPlaybackFeedback() {
    final failure = _playbackFailure;
    if (failure != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            failure,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: _retryPlayback,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: Text(widget.state.authenticated ? '重试播放' : '登录后重试'),
              ),
              if (widget.state.authenticated)
                TextButton(
                  onPressed: () => _retryPlayback(compatible: true),
                  style: TextButton.styleFrom(foregroundColor: Colors.white70),
                  child: const Text('兼容播放'),
                ),
            ],
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          widget.state.playbackState == 'BUFFERING' ? '正在缓冲…' : '正在准备歌曲…',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildCountdownOverlay() => ColoredBox(
    color: const Color(0xD80A0A12),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '准备好，跟着音乐唱',
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withValues(alpha: 0.80),
            ),
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: Text(
              '${widget.state.countdown}',
              key: ValueKey(widget.state.countdown),
              style: const TextStyle(
                fontSize: 84,
                fontWeight: FontWeight.w700,
                height: 1.05,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '倒数结束后开始录音',
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.60),
            ),
          ),
          const SizedBox(height: 22),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white12,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.26)),
              shape: const StadiumBorder(),
            ),
            onPressed: _toggleStudioRecord,
            child: const Text('取消录音'),
          ),
        ],
      ),
    ),
  );

  Widget _buildLandscapeOverlay(Song song) {
    final state = widget.state;
    final isOriginal = state.audioRole != 'backing';
    final nativeRecMs = (state.singing['recordedMs'] as num?)?.toInt() ?? 0;
    final activeRecMs = math.max(nativeRecMs, recElapsedMs);

    return Stack(
      fit: StackFit.expand,
      children: [
        _buildVideoSurface(song),
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              setState(() => controlsVisible = !controlsVisible);
              if (controlsVisible) _armLandscapeControls();
            },
            child: const SizedBox.expand(),
          ),
        ),
        IgnorePointer(
          ignoring: !controlsVisible,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: controlsVisible ? 1 : 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.35, 0.65, 1.0],
                  colors: [
                    Color(0x99000000),
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xBF000000),
                  ],
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          ObsidianGlassCircle(
                            size: 36,
                            solid:
                                state.reduceTransparency ||
                                state.performanceMode,
                            onTap: _toggleOrientation,
                            tooltip: '退出横屏',
                            child: const Icon(
                              Icons.close_fullscreen_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  song.artist.isEmpty ? '歌手未知' : song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white.withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ObsidianGlassPill(
                            height: 32,
                            solid:
                                state.reduceTransparency ||
                                state.performanceMode,
                            onTap: () => _toggleVocal(studio: inStudio),
                            child: Text(
                              isOriginal ? '原唱' : '伴奏',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ObsidianPressable(
                            onTap: () async {
                              if (!inStudio) {
                                await _toggleOrientation();
                                await _enterStudio();
                              } else {
                                await _toggleStudioRecord();
                              }
                            },
                            child: Container(
                              height: 32,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    KaraokeObsidianColors.crimsonTop,
                                    KaraokeObsidianColors.crimsonBottom,
                                  ],
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                inStudio
                                    ? (state.recording
                                          ? '暂停 ${formatRecTimer(activeRecMs)}'
                                          : '开始录唱')
                                    : '进入录唱',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: ListenableBuilder(
                              listenable: state.playback,
                              builder: (context, _) {
                                if (lines.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                final w = resolveLyricWindow(
                                  lines,
                                  state.positionMs,
                                );
                                return Text(
                                  w.curr,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black87,
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          ObsidianPressable(
                            onTap: _ready ? _togglePlay : null,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                state.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 22,
                                color: KaraokeObsidianColors.darkInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (state.countdown > 0)
          Positioned.fill(child: _buildCountdownOverlay()),
      ],
    );
  }

  Widget _buildToastOverlay() {
    final msg = _toastMessage;
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 56,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: Center(
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            offset: msg != null ? Offset.zero : const Offset(0, -0.35),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: msg != null ? 1.0 : 0.0,
              child: msg == null
                  ? const SizedBox.shrink()
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Text(
                            msg,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark(useMaterial3: true)
          .copyWith(scaffoldBackgroundColor: KaraokeObsidianColors.background),
      child: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final state = widget.state;
          final song = opening || openError != null
              ? widget.song ?? state.current
              : state.current ?? widget.song;

          return PopScope(
            canPop: allowPop,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) {
                if (inStudio) {
                  unawaited(_exitStudio());
                } else {
                  unawaited(_close());
                }
              }
            },
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light,
              child: Scaffold(
                backgroundColor: KaraokeObsidianColors.background,
                body: song == null
                    ? SafeArea(
                        child: Notice(
                          '还没有正在演唱的歌曲。',
                          action: _close,
                          label: '返回曲库',
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, size) {
                          final wide = size.maxWidth > size.maxHeight;
                          _updateLandscapeMode(wide);
                          if (wide) {
                            return _buildLandscapeOverlay(song);
                          }
                          final inactiveVideoBox = const ColoredBox(
                            color: KaraokeObsidianColors.videoSurface,
                          );

                          return AnimatedBuilder(
                            animation: _studioCurve,
                            builder: (context, _) {
                              final t = _studioCurve.value;
                              final showStudio = inStudio || t > 0.001;
                              final p1Scale = ui.lerpDouble(1.0, 0.95, t)!;
                              final p1Opacity = ui.lerpDouble(1.0, 0.35, t)!;

                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  // Page 1: MV 伴唱播放页 (scales & dims underneath P2).
                                  IgnorePointer(
                                    ignoring: inStudio,
                                    child: Opacity(
                                      opacity: p1Opacity,
                                      child: Transform.scale(
                                        scale: p1Scale,
                                        child: KaraokePlayerPage(
                                          state: state,
                                          song: song,
                                          lines: lines,
                                          videoView: inStudio
                                              ? inactiveVideoBox
                                              : _buildVideoSurface(song),
                                          ready: _ready,
                                          preparingPlayback: _preparingPlayback,
                                          playbackFailure: _playbackFailure,
                                          expandedLyrics: expandedLyrics,
                                          losslessRecording: losslessRecording,
                                          qualityLabel: _qualities[qualityIdx],
                                          onClose: _close,
                                          onSelectSong: _selectSong,
                                          onTogglePlay: _togglePlay,
                                          onSeek: _seekTo,
                                          onToggleFavorite: () =>
                                              _toggleFavorite(song),
                                          onToggleVocal: () =>
                                              _toggleVocal(studio: false),
                                          onFullscreen: _toggleOrientation,
                                          onEnterStudio: _enterStudio,
                                          onCycleQuality: () {
                                            setState(() {
                                              qualityIdx =
                                                  (qualityIdx + 1) %
                                                  _qualities.length;
                                            });
                                            _showToast(
                                              'MV 画质已切至 ${_qualities[qualityIdx]}',
                                            );
                                          },
                                          onToggleExpandedLyrics: (v) =>
                                              setState(
                                                () => expandedLyrics = v,
                                              ),
                                          onToggleLossless: (v) {
                                            setState(
                                              () => losslessRecording = v,
                                            );
                                            _showToast(
                                              v ? '已开启 48kHz 无损干声' : '已切换为标准录制',
                                            );
                                          },
                                          onOpenAudioSettings: () =>
                                              audioSettings(context, state),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Page 2: 专属录唱棚 (slides up smoothly from bottom).
                                  if (showStudio)
                                    FractionalTranslation(
                                      translation: Offset(0, 1.0 - t),
                                      child: Opacity(
                                        opacity: t.clamp(0.0, 1.0),
                                        child: KaraokeStudioPage(
                                          state: state,
                                          song: song,
                                          lines: lines,
                                          videoView: inStudio
                                              ? _buildVideoSurface(song)
                                              : inactiveVideoBox,
                                          ready: _ready,
                                          actionBusy: actionBusy,
                                          reverbMode: reverbMode,
                                          monitorOn: monitorOn,
                                          vocalVolume: vocalVolume,
                                          recElapsedMs: recElapsedMs,
                                          onExitStudio: _exitStudio,
                                          onToggleLoop: _toggleLoop,
                                          onFullscreen: _toggleOrientation,
                                          onSeek: _seekTo,
                                          onToggleVocal: () =>
                                              _toggleVocal(studio: true),
                                          onToggleRecord: _toggleStudioRecord,
                                          onRestart: _restartStudio,
                                          onFinish: _handleStudioFinishTap,
                                          onDiscardAndReRecord:
                                              _discardAndReRecord,
                                          onSaveAndReturn: _saveAndReturn,
                                          onSetMonitor: (v) {
                                            setState(() => monitorOn = v);
                                            _showToast(
                                              v ? '已开启耳机返听' : '已关闭耳机返听',
                                            );
                                          },
                                          onSetReverb: (r) =>
                                              setState(() => reverbMode = r),
                                          onSetVocalVolume: (v) =>
                                              setState(() => vocalVolume = v),
                                          onSetInstVolume: (v) => uiTask(
                                            context,
                                            () => state.command(
                                              'volume',
                                              (v / 100.0).clamp(0.0, 1.0),
                                            ),
                                          ),
                                          onSetKeyShift: (k) => uiTask(
                                            context,
                                            () => state.command('pitch', k),
                                          ),
                                          onResetMixer: () {
                                            setState(() {
                                              reverbMode = '录音棚';
                                              vocalVolume = 78;
                                              monitorOn = true;
                                            });
                                            unawaited(
                                              uiTask(context, () async {
                                                await state.command(
                                                  'volume',
                                                  0.65,
                                                );
                                                if (!state.taking &&
                                                    state.pitch != 0) {
                                                  await state.command(
                                                    'pitch',
                                                    0,
                                                  );
                                                }
                                              }),
                                            );
                                            _showToast('调音已恢复默认');
                                          },
                                        ),
                                      ),
                                    ),
                                  if (state.countdown > 0)
                                    Positioned.fill(
                                      child: _buildCountdownOverlay(),
                                    ),
                                  _buildToastOverlay(),
                                ],
                              );
                            },
                          );
                        },
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}
