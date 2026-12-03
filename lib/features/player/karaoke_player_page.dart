import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../library/widgets.dart';
import 'karaoke_obsidian_kit.dart';

/// Helper that extracts (prev, curr, next) lyric lines for [positionMs].
({String prev, String curr, String next}) resolveLyricWindow(
  List<TextLine> lines,
  int positionMs,
) {
  if (lines.isEmpty) return (prev: '', curr: '', next: '');
  final timed = lines.any((line) => line.startMs != null);
  int idx = 0;
  if (timed) {
    final active = lines.lastIndexWhere(
      (line) => line.startMs != null && line.startMs! <= positionMs,
    );
    idx = active < 0 ? 0 : active;
  }
  return (
    prev: idx > 0 ? lines[idx - 1].text : '',
    curr: lines[idx].text,
    next: idx < lines.length - 1 ? lines[idx + 1].text : '',
  );
}

/// Page 1: MV 伴唱播放页（极致轻净，观看完整 16:9 MV、跟唱、原/伴切换与收藏）。
class KaraokePlayerPage extends StatefulWidget {
  const KaraokePlayerPage({
    super.key,
    required this.state,
    required this.song,
    required this.lines,
    required this.videoView,
    required this.ready,
    required this.preparingPlayback,
    required this.playbackFailure,
    required this.expandedLyrics,
    required this.losslessRecording,
    required this.qualityLabel,
    required this.onClose,
    required this.onSelectSong,
    required this.onTogglePlay,
    required this.onSeek,
    required this.onToggleFavorite,
    required this.onToggleVocal,
    required this.onFullscreen,
    required this.onEnterStudio,
    required this.onCycleQuality,
    required this.onToggleExpandedLyrics,
    required this.onToggleLossless,
    this.onOpenAudioSettings,
    this.onLyricTap,
  });

  final AppState state;
  final Song song;
  final List<TextLine> lines;
  final Widget videoView;
  final bool ready;
  final bool preparingPlayback;
  final String? playbackFailure;
  final bool expandedLyrics;
  final bool losslessRecording;
  final String qualityLabel;

  final VoidCallback onClose;
  final ValueChanged<Song> onSelectSong;
  final VoidCallback onTogglePlay;
  final ValueChanged<int> onSeek;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggleVocal;
  final VoidCallback onFullscreen;
  final VoidCallback onEnterStudio;
  final VoidCallback onCycleQuality;
  final ValueChanged<bool> onToggleExpandedLyrics;
  final ValueChanged<bool> onToggleLossless;
  final VoidCallback? onOpenAudioSettings;
  final VoidCallback? onLyricTap;

  @override
  State<KaraokePlayerPage> createState() => _KaraokePlayerPageState();
}

class _KaraokePlayerPageState extends State<KaraokePlayerPage> {
  double? _scrubFraction;

  bool get _solid =>
      widget.state.reduceTransparency || widget.state.performanceMode;

  List<Song> _queueSongs() {
    final seen = <String>{};
    final result = <Song>[];
    void add(Song s) {
      if (seen.add(s.id)) result.add(s);
    }

    add(widget.song);
    for (final s in widget.state.history) {
      add(s);
    }
    for (final s in widget.state.favorites) {
      add(s);
    }
    return result;
  }

  Future<void> _openTrackSheet() async {
    final queue = _queueSongs();
    await showObsidianSheet<void>(
      context: context,
      state: widget.state,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '已点歌单',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              Text(
                '${queue.length} 首待唱',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.45),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: queue.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 1,
                color: Colors.white.withValues(alpha: 0.06),
              ),
              itemBuilder: (context, index) {
                final item = queue[index];
                final active = item.id == widget.song.id;
                final durationMs =
                    (item.data['durationMs'] as num?)?.toInt() ??
                    (active ? widget.state.durationMs : 0);
                return ObsidianPressable(
                  onTap: () {
                    Navigator.pop(sheetContext);
                    if (!active) widget.onSelectSong(item);
                  },
                  child: SizedBox(
                    height: 60,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: active
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.75),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.artist.isEmpty ? '歌手未知' : item.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withValues(alpha: 0.45),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (durationMs > 0)
                            Text(
                              formatKaraokeTime(durationMs),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.40),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          if (active) ...[
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                '当前',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          ObsidianSheetActionButton(
            label: '关闭',
            onTap: () => Navigator.pop(sheetContext),
          ),
        ],
      ),
    );
  }

  Future<void> _openMoreSettingsSheet() async {
    var expanded = widget.expandedLyrics;
    var lossless = widget.losslessRecording;
    var quality = widget.qualityLabel;

    await showObsidianSheet<void>(
      context: context,
      state: widget.state,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final divider = Divider(
            height: 1,
            thickness: 1,
            color: Colors.white.withValues(alpha: 0.07),
          );
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '播放设置',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MV 清晰度',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withValues(alpha: 0.90),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '当前播放画质',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ObsidianPressable(
                        onTap: () {
                          widget.onCycleQuality();
                          setSheetState(() {
                            const list = ['1080P', '4K HDR', '720P'];
                            final next =
                                (list.indexOf(quality) + 1) % list.length;
                            quality = list[next];
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Text(
                            quality,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                divider,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '展开三行外挂歌词',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withValues(alpha: 0.90),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '适用于无内嵌字幕的纯 MV 片源',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      ObsidianToggleSwitch(
                        value: expanded,
                        onChanged: (next) {
                          setSheetState(() => expanded = next);
                          widget.onToggleExpandedLyrics(next);
                        },
                      ),
                    ],
                  ),
                ),
                divider,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '无损干声录制 (48kHz)',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withValues(alpha: 0.90),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '进入录唱棚时默认启用无损录制',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      ObsidianToggleSwitch(
                        value: lossless,
                        onChanged: (next) {
                          setSheetState(() => lossless = next);
                          widget.onToggleLossless(next);
                        },
                      ),
                    ],
                  ),
                ),
                if (widget.onOpenAudioSettings != null) ...[
                  divider,
                  ObsidianPressable(
                    onTap: () {
                      Navigator.pop(sheetContext);
                      widget.onOpenAudioSettings!();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '音轨与声道设置',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withValues(alpha: 0.90),
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ObsidianSheetActionButton(
                  label: '完成',
                  onTap: () => Navigator.pop(sheetContext),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTopBar() {
    final song = widget.song;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Row(
        children: [
          ObsidianGlassCircle(
            size: 36,
            subtle: true,
            solid: _solid,
            tooltip: '收起页面',
            semanticLabel: '收起页面',
            onTap: widget.onClose,
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 22,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ObsidianPressable(
              onTap: _openTrackSheet,
              semanticLabel: '切换已点歌曲',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                          width: 1,
                        ),
                      ),
                      child: ClipOval(
                        child: Artwork(
                          state: widget.state,
                          path: song.cover,
                          revision: song.coverVersion,
                          label: song.title,
                          size: 28,
                          round: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 15,
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ],
                          ),
                          const SizedBox(height: 1),
                          Text(
                            song.artist.isEmpty ? '歌手未知' : song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.50),
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ObsidianGlassCircle(
            size: 36,
            subtle: true,
            solid: _solid,
            tooltip: '播放设置',
            semanticLabel: '播放设置',
            onTap: _openMoreSettingsSheet,
            child: Icon(
              Icons.more_horiz_rounded,
              size: 18,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoStage() {
    final state = widget.state;
    final showPauseIndicator =
        !state.isPlaying &&
        widget.playbackFailure == null &&
        !widget.preparingPlayback;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: KaraokeObsidianColors.videoSurface,
        border: Border.symmetric(
          horizontal: BorderSide(
            color: Colors.white.withValues(alpha: 0.07),
            width: 1,
          ),
        ),
      ),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Uncropped 16:9 media content (BoxFit.contain).
            widget.videoView,
            // Tap video area to toggle play/pause.
            if (widget.playbackFailure == null && !widget.preparingPlayback)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: widget.ready ? widget.onTogglePlay : null,
                  child: const SizedBox.expand(),
                ),
              ),
            // Center play icon when paused; fades out automatically when playing.
            IgnorePointer(
              child: Center(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 240),
                  opacity: showPauseIndicator ? 1.0 : 0.0,
                  child: _buildOverlayCircle(
                    size: 48,
                    borderAlpha: 0.20,
                    child: const Padding(
                      padding: EdgeInsets.only(left: 2),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 26,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Single bottom-right 32x32 fullscreen button.
            Positioned(
              right: 14,
              bottom: 12,
              child: ObsidianPressable(
                onTap: widget.onFullscreen,
                tooltip: '横屏全屏MV',
                semanticLabel: '横屏全屏MV',
                child: _buildOverlayCircle(
                  size: 32,
                  borderAlpha: 0.14,
                  child: Icon(
                    Icons.open_in_full_rounded,
                    size: 14,
                    color: Colors.white.withValues(alpha: 0.90),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverlayCircle({
    required double size,
    required double borderAlpha,
    required Widget child,
  }) {
    final container = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withValues(alpha: 0.45),
        border: Border.all(
          color: Colors.white.withValues(alpha: borderAlpha),
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: child,
    );
    if (_solid) return ClipOval(child: container);
    return ClipOval(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: container,
      ),
    );
  }

  Widget _buildLyricsZone() {
    return Expanded(
      child: ListenableBuilder(
        listenable: widget.state.playback,
        builder: (context, _) {
          final window = resolveLyricWindow(
            widget.lines,
            widget.state.positionMs,
          );
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            child: Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onLyricTap,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: widget.expandedLyrics
                      ? ShaderMask(
                          key: const ValueKey('p1-lyrics-expanded'),
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (bounds) => const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.0, 0.16, 0.36, 0.70, 0.90, 1.0],
                            colors: [
                              Colors.transparent,
                              Color(0x66000000),
                              Colors.black,
                              Colors.black,
                              Color(0x59000000),
                              Colors.transparent,
                            ],
                          ).createShader(bounds),
                          child: SizedBox(
                            width: double.infinity,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  window.prev.isEmpty ? ' ' : window.prev,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.30),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  window.curr,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    height: 1.3,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  window.next.isEmpty ? ' ' : window.next,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.45),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Column(
                          key: const ValueKey('p1-lyrics-minimal'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              window.curr,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.3,
                                height: 1.5,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            if (window.next.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                '下一句 · ${window.next}',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.35),
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBottomDeck() {
    final state = widget.state;
    final isFavorite = state.isFavorite(widget.song);
    final isOriginal = state.audioRole != 'backing';

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Layer 1: 46-bar waveform scrubber + tabular timestamps.
          ListenableBuilder(
            listenable: state.playback,
            builder: (context, _) {
              final durationMs = state.durationMs > 0 ? state.durationMs : 1;
              final progress =
                  _scrubFraction ??
                  (state.positionMs / durationMs).clamp(0.0, 1.0);
              final shownPositionMs = _scrubFraction != null
                  ? (_scrubFraction! * durationMs).round()
                  : state.positionMs;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KaraokeWaveformScrubber(
                    key: const ValueKey('player-progress'),
                    progress: progress,
                    height: 28,
                    enabled: widget.ready && !state.taking,
                    onSeekStart: (f) => setState(() => _scrubFraction = f),
                    onSeekUpdate: (f) => setState(() => _scrubFraction = f),
                    onSeekEnd: (f) {
                      setState(() => _scrubFraction = null);
                      widget.onSeek((f * durationMs).round());
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        formatKaraokeTime(shownPositionMs),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.45),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        formatKaraokeTime(state.durationMs),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.45),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          // Layer 2: 3-button centered playback row (40px spacing).
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ObsidianGlassCircle(
                size: 48,
                solid: _solid,
                tooltip: isFavorite ? '取消收藏' : '收藏歌曲',
                semanticLabel: isFavorite ? '取消收藏' : '收藏歌曲',
                onTap: widget.onToggleFavorite,
                child: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                  color: isFavorite
                      ? KaraokeObsidianColors.crimsonDot
                      : Colors.white.withValues(alpha: 0.80),
                ),
              ),
              const SizedBox(width: 40),
              ObsidianPressable(
                onTap: widget.ready ? widget.onTogglePlay : null,
                tooltip: state.isPlaying ? '暂停' : '播放',
                semanticLabel: state.isPlaying ? '暂停音乐' : '播放音乐',
                child: Container(
                  key: const ValueKey('player-play'),
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.ready
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.35),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.16),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    widget.preparingPlayback
                        ? Icons.hourglass_empty_rounded
                        : state.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 28,
                    color: KaraokeObsidianColors.darkInk,
                  ),
                ),
              ),
              const SizedBox(width: 40),
              ObsidianGlassCircle(
                size: 48,
                solid: _solid,
                fillColor: isOriginal
                    ? KaraokeObsidianColors.glassActiveFill
                    : KaraokeObsidianColors.glassFill,
                tooltip: '切换原唱与伴奏',
                semanticLabel: isOriginal ? '当前原唱，点击切至伴奏' : '当前伴奏，点击切至原唱',
                onTap: widget.ready ? widget.onToggleVocal : null,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isOriginal ? Icons.mic_rounded : Icons.music_note_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isOriginal ? '原唱' : '伴奏',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        height: 1.0,
                        letterSpacing: 0.3,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          // Layer 3: Borderless minimal「进入录唱」entry (NO capsule/border!).
          ObsidianPressable(
            onTap: widget.onEnterStudio,
            semanticLabel: '进入录唱',
            child: ConstrainedBox(
              key: const ValueKey('btn-enter-studio'),
              constraints: const BoxConstraints(minHeight: 42),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 11,
                      height: 11,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: KaraokeObsidianColors.crimsonDot
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: KaraokeObsidianColors.crimsonDot,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '进入录唱',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.4,
                        color: Colors.white.withValues(alpha: 0.80),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.40),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasLyrics = widget.lines.isNotEmpty;
    return ColoredBox(
      color: KaraokeObsidianColors.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ObsidianAmbientGlow(
            state: widget.state,
            song: widget.song,
            centered: !hasLyrics,
          ),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                // Adaptive stage: centers 16:9 MV vertically when lyrics.isEmpty!
                Expanded(
                  child: Column(
                    mainAxisAlignment: hasLyrics
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 4),
                      _buildVideoStage(),
                      if (hasLyrics) _buildLyricsZone(),
                    ],
                  ),
                ),
                _buildBottomDeck(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
