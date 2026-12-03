import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import 'karaoke_obsidian_kit.dart';
import 'karaoke_player_page.dart';

/// Page 2: 专属录唱棚（专业专注：音准导引、选段、调音台、快门录唱、重录与完成）。
class KaraokeStudioPage extends StatefulWidget {
  const KaraokeStudioPage({
    super.key,
    required this.state,
    required this.song,
    required this.lines,
    required this.videoView,
    required this.ready,
    required this.actionBusy,
    required this.reverbMode,
    required this.monitorOn,
    required this.vocalVolume,
    required this.recElapsedMs,
    required this.onExitStudio,
    required this.onToggleLoop,
    required this.onFullscreen,
    required this.onSeek,
    required this.onToggleVocal,
    required this.onToggleRecord,
    required this.onRestart,
    required this.onFinish,
    required this.onDiscardAndReRecord,
    required this.onSaveAndReturn,
    required this.onSetMonitor,
    required this.onSetReverb,
    required this.onSetVocalVolume,
    required this.onSetInstVolume,
    required this.onSetKeyShift,
    required this.onResetMixer,
  });

  final AppState state;
  final Song song;
  final List<TextLine> lines;
  final Widget videoView;
  final bool ready;
  final bool actionBusy;
  final String reverbMode;
  final bool monitorOn;
  final int vocalVolume;
  final int recElapsedMs;

  final VoidCallback onExitStudio;
  final VoidCallback onToggleLoop;
  final VoidCallback onFullscreen;
  final ValueChanged<int> onSeek;
  final VoidCallback onToggleVocal;
  final VoidCallback onToggleRecord;
  final VoidCallback onRestart;
  final VoidCallback onFinish;
  final VoidCallback onDiscardAndReRecord;
  final VoidCallback onSaveAndReturn;
  final ValueChanged<bool> onSetMonitor;
  final ValueChanged<String> onSetReverb;
  final ValueChanged<int> onSetVocalVolume;
  final ValueChanged<int> onSetInstVolume;
  final ValueChanged<int> onSetKeyShift;
  final VoidCallback onResetMixer;

  @override
  State<KaraokeStudioPage> createState() => _KaraokeStudioPageState();
}

class _KaraokeStudioPageState extends State<KaraokeStudioPage>
    with SingleTickerProviderStateMixin {
  static const _reverbs = ['原声', '录音棚', '音乐厅', 'KTV'];

  late final AnimationController _pulseController;
  double? _scrubFraction;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  bool get _solid =>
      widget.state.reduceTransparency || widget.state.performanceMode;

  bool get _loopEnabled => widget.state.rangeB > widget.state.rangeA;

  int get _effectiveRecMs {
    final nativeRecMs =
        (widget.state.singing['recordedMs'] as num?)?.toInt() ?? 0;
    return math.max(nativeRecMs, widget.recElapsedMs);
  }

  bool get _mixerModified =>
      widget.state.pitch != 0 ||
      widget.reverbMode != '录音棚' ||
      widget.vocalVolume != 78;

  Future<void> _openMixerSheet() async {
    var monitor = widget.monitorOn;
    var reverb = widget.reverbMode;
    var vocalVol = widget.vocalVolume;
    var instVol = (widget.state.volume * 100).round().clamp(0, 100);
    var keyShift = widget.state.pitch.clamp(-6, 6);

    await showObsidianSheet<void>(
      context: context,
      state: widget.state,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final sliderTheme = SliderThemeData(
            trackHeight: 4,
            activeTrackColor: Colors.white.withValues(alpha: 0.78),
            inactiveTrackColor: Colors.white.withValues(alpha: 0.16),
            thumbColor: Colors.white,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            overlayColor: Colors.white.withValues(alpha: 0.12),
          );
          final locked = widget.state.taking;

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '录唱调音台',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    ObsidianPressable(
                      onTap: () {
                        setSheetState(() {
                          monitor = true;
                          reverb = '录音棚';
                          vocalVol = 78;
                          instVol = 65;
                          keyShift = 0;
                        });
                        widget.onResetMixer();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Text(
                          '恢复默认',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.50),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // 耳机实时返听开关
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.headphones_rounded,
                        size: 18,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '耳机实时返听',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.90),
                          ),
                        ),
                      ),
                      ObsidianToggleSwitch(
                        compact: true,
                        value: monitor,
                        onChanged: (next) {
                          setSheetState(() => monitor = next);
                          widget.onSetMonitor(next);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                // 4 种空间混响预设
                Text(
                  '空间混响',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.50),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i < _reverbs.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: ObsidianPressable(
                          onTap: () {
                            setSheetState(() => reverb = _reverbs[i]);
                            widget.onSetReverb(_reverbs[i]);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: reverb == _reverbs[i]
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : Colors.white.withValues(alpha: 0.05),
                              border: Border.all(
                                color: reverb == _reverbs[i]
                                    ? Colors.white.withValues(alpha: 0.25)
                                    : Colors.white.withValues(alpha: 0.10),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _reverbs[i],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: reverb == _reverbs[i]
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
                // 人声音量滑块
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '人声音量',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                    Text(
                      '$vocalVol%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.60),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: sliderTheme,
                  child: Slider(
                    value: vocalVol.toDouble(),
                    min: 0,
                    max: 100,
                    onChanged: (v) {
                      final rounded = v.round();
                      setSheetState(() => vocalVol = rounded);
                      widget.onSetVocalVolume(rounded);
                    },
                  ),
                ),
                const SizedBox(height: 6),
                // 伴奏音量滑块
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '伴奏音量',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                    Text(
                      '$instVol%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.60),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: sliderTheme,
                  child: Slider(
                    value: instVol.toDouble(),
                    min: 0,
                    max: 100,
                    onChanged: (v) {
                      final rounded = v.round();
                      setSheetState(() => instVol = rounded);
                      widget.onSetInstVolume(rounded);
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                const SizedBox(height: 14),
                // -6 ~ +6 升降调步进器
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '升降调',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.80),
                      ),
                    ),
                    Row(
                      children: [
                        ObsidianPressable(
                          enabled: !locked && keyShift > -6,
                          onTap: () {
                            final next = (keyShift - 1).clamp(-6, 6);
                            setSheetState(() => keyShift = next);
                            widget.onSetKeyShift(next);
                          },
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.08),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.10),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.remove_rounded,
                              size: 16,
                              color: locked || keyShift <= -6
                                  ? Colors.white.withValues(alpha: 0.30)
                                  : Colors.white,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            keyShift == 0
                                ? '原调'
                                : '${keyShift > 0 ? '+' : ''}$keyShift',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        ObsidianPressable(
                          enabled: !locked && keyShift < 6,
                          onTap: () {
                            final next = (keyShift + 1).clamp(-6, 6);
                            setSheetState(() => keyShift = next);
                            widget.onSetKeyShift(next);
                          },
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.08),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.10),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: locked || keyShift >= 6
                                  ? Colors.white.withValues(alpha: 0.30)
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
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

  Future<void> _openRecCompleteSheet() async {
    final recDuration = _effectiveRecMs;
    widget.onFinish();
    await showObsidianSheet<void>(
      context: context,
      state: widget.state,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 4),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.check_rounded,
              size: 26,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '录唱已完成',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${widget.song.title} · 录制时长 ${formatRecTimer(recDuration)} · ${widget.reverbMode}混响',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.60),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: ObsidianSheetActionButton(
                  label: '继续重录',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    widget.onDiscardAndReRecord();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ObsidianSheetActionButton(
                  label: '保存并返回',
                  primary: true,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    widget.onSaveAndReturn();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    final state = widget.state;
    final pitch = state.pitch;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Row(
        children: [
          ObsidianGlassCircle(
            size: 36,
            subtle: true,
            solid: _solid,
            tooltip: '退出录唱棚',
            semanticLabel: '退出录唱棚',
            onTap: widget.onExitStudio,
            child: Icon(
              Icons.close_rounded,
              size: 18,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '录唱棚 · ${widget.reverbMode}混响',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withValues(alpha: 0.50),
                          ),
                        ),
                      ),
                      if (pitch != 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '· ${pitch > 0 ? '+' : ''}${pitch}Key',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: KaraokeObsidianColors.amberHint,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          ObsidianGlassPill(
            height: 36,
            solid: _solid,
            highlighted: _loopEnabled,
            tooltip: _loopEnabled ? '关闭高潮片段循环' : '开启高潮片段循环',
            semanticLabel: _loopEnabled ? '高潮段循环已开启' : '选段录制',
            onTap: state.taking ? null : widget.onToggleLoop,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.content_cut_rounded,
                  size: 14,
                  color: _loopEnabled
                      ? KaraokeObsidianColors.amberText
                      : Colors.white.withValues(alpha: 0.80),
                ),
                const SizedBox(width: 4),
                Text(
                  _loopEnabled ? '高潮段' : '选段',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _loopEnabled
                        ? KaraokeObsidianColors.amberText
                        : Colors.white.withValues(alpha: 0.80),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoStage() {
    final state = widget.state;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: KaraokeObsidianColors.videoSurface,
        border: Border.symmetric(
          horizontal: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
      ),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.videoView,
            // Top-left live recording timer badge: ONLY visible while recording!
            if (state.recording)
              Positioned(
                top: 12,
                left: 16,
                child: ListenableBuilder(
                  listenable: state.playback,
                  builder: (context, _) {
                    final badge = Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FadeTransition(
                            opacity: Tween<double>(
                              begin: 0.45,
                              end: 1.0,
                            ).animate(_pulseController),
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: KaraokeObsidianColors.crimsonRecBadgeDot,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            formatRecTimer(_effectiveRecMs),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    );
                    if (_solid) return badge;
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: badge,
                      ),
                    );
                  },
                ),
              ),
            // Bottom-right 32x32 fullscreen button.
            Positioned(
              right: 14,
              bottom: 12,
              child: ObsidianPressable(
                onTap: widget.onFullscreen,
                tooltip: '横屏全屏录唱',
                semanticLabel: '横屏全屏录唱',
                child: _buildOverlayCircle(
                  size: 32,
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

  Widget _buildOverlayCircle({required double size, required Widget child}) {
    final container = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withValues(alpha: 0.45),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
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

  Widget _buildPitchGuideRibbon() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 4),
      child: ListenableBuilder(
        listenable: widget.state.playback,
        builder: (context, _) {
          final isRecording = widget.state.recording;
          final level =
              (widget.state.singing['level'] as num?)?.toDouble() ?? 0.0;
          final recSeconds = _effectiveRecMs / 1000.0;
          final normalizedX = isRecording
              ? (0.14 + ((recSeconds * 0.09) % 0.72)).clamp(0.08, 0.92)
              : 0.14;
          final verticalOffset = isRecording
              ? ((level.clamp(0.0, 0.3) / 0.3) - 0.5) * 6.0
              : 0.0;

          return Row(
            children: [
              Text(
                '音准',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.8,
                  color: Colors.white.withValues(alpha: 0.40),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    return SizedBox(
                      height: 16,
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        clipBehavior: Clip.none,
                        children: [
                          // 2px horizontal pitch track with faint target segments.
                          Container(
                            width: w,
                            height: 2,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  left: w * 0.14,
                                  width: w * 0.24,
                                  top: 0,
                                  bottom: 0,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.35,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: w * 0.44,
                                  width: w * 0.28,
                                  top: 0,
                                  bottom: 0,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.45,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: w * 0.78,
                                  width: w * 0.14,
                                  top: 0,
                                  bottom: 0,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.30,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Real-time moving white dot.
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                            left: (w * normalizedX - 5).clamp(0.0, w - 10),
                            top: (3.0 - verticalOffset).clamp(0.0, 6.0),
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.88),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.white.withValues(alpha: 0.65),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Text(
                widget.monitorOn ? '返听开' : '返听关',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.white.withValues(alpha: 0.45),
                ),
              ),
            ],
          );
        },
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
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    window.curr,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                      height: 1.45,
                      color: Colors.white,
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
                        color: Colors.white.withValues(alpha: 0.40),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRecordShutter() {
    final state = widget.state;
    final isRecording = state.recording;
    final recMs = _effectiveRecMs;
    final durationMs = state.durationMs > 0 ? state.durationMs : 240000;
    final progress = (isRecording || recMs > 0)
        ? (recMs / durationMs).clamp(0.05, 1.0)
        : 0.0;
    final enabled =
        !widget.actionBusy &&
        (widget.ready || state.recording || state.countdown > 0);

    return ObsidianPressable(
      enabled: enabled,
      onTap: widget.onToggleRecord,
      tooltip: isRecording ? '停止录唱' : '开始录唱',
      semanticLabel: isRecording ? '停止录唱' : '开始录唱',
      child: SizedBox(
        key: const ValueKey('player-record'),
        width: 72,
        height: 72,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Outer semi-transparent glass ring.
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.055),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.19),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.42),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
            ),
            // Crimson circular progress arc painted with CustomPainter.
            if (progress > 0)
              Positioned.fill(
                child: CustomPaint(
                  painter: _ShutterProgressArcPainter(progress: progress),
                ),
              ),
            // Morphing crimson core: 54x54 circle <-> 26x26 rounded square (r=7).
            AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: const Cubic(0.32, 0.72, 0, 1),
              width: isRecording ? 26 : 54,
              height: isRecording ? 26 : 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(isRecording ? 7 : 27),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    KaraokeObsidianColors.crimsonTop,
                    KaraokeObsidianColors.crimsonBottom,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFAF2A38)
                        .withValues(alpha: isRecording ? 0.55 : 0.42),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 160),
                opacity: isRecording ? 0.0 : 1.0,
                child: Text(
                  recMs > 0 ? '继续' : '开始',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomDeck() {
    final state = widget.state;
    final isOriginal = state.audioRole == 'original';

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 22),
      child: ListenableBuilder(
        listenable: state.playback,
        builder: (context, _) {
          final durationMs = state.durationMs > 0 ? state.durationMs : 1;
          final progress =
              _scrubFraction ?? (state.positionMs / durationMs).clamp(0.0, 1.0);
          final shownPositionMs = _scrubFraction != null
              ? (_scrubFraction! * durationMs).round()
              : state.positionMs;
          final loopStart = (state.rangeA / durationMs).clamp(0.0, 1.0);
          final loopEnd = (state.rangeB / durationMs).clamp(0.0, 1.0);
          final recMs = _effectiveRecMs;
          final hasRecorded = state.recording || recMs > 0;

          final centerHint = _loopEnabled
              ? '选段 ${formatKaraokeTime(state.rangeA)}–${formatKaraokeTime(state.rangeB)}'
              : state.recording
              ? '正在录唱中…'
              : '拖动声波可补录片段';

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Layer 1: Studio acoustic waveform scrubber.
              KaraokeWaveformScrubber(
                progress: progress,
                height: 32,
                enabled: widget.ready && !state.taking,
                recordingAccent: hasRecorded,
                loopEnabled: _loopEnabled,
                loopStart: loopStart,
                loopEnd: loopEnd,
                semanticLabel: '录唱进度',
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
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        centerHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: _loopEnabled
                              ? KaraokeObsidianColors.amberHint
                              : Colors.white.withValues(alpha: 0.35),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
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
              const SizedBox(height: 20),
              // Layer 2: 5-button studio main control row (aligned to 28px edges).
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // 1. 调音
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ObsidianGlassCircle(
                        size: 44,
                        solid: _solid,
                        tooltip: '调音台',
                        semanticLabel: '打开录唱调音台',
                        onTap: _openMixerSheet,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 16,
                              color: Colors.white.withValues(alpha: 0.82),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '调音',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                                height: 1.0,
                                color: Colors.white.withValues(alpha: 0.82),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_mixerModified)
                        Positioned(
                          top: 5,
                          right: 6,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: KaraokeObsidianColors.amberDot,
                            ),
                          ),
                        ),
                    ],
                  ),
                  // 2. 导唱 / 伴奏
                  ObsidianGlassCircle(
                    size: 44,
                    solid: _solid,
                    fillColor: isOriginal
                        ? KaraokeObsidianColors.glassActiveFill
                        : KaraokeObsidianColors.glassFill,
                    tooltip: '切换导唱与伴奏',
                    semanticLabel: isOriginal ? '当前导唱，点击切回伴奏' : '当前伴奏，点击开启导唱',
                    onTap: widget.ready && !state.taking
                        ? widget.onToggleVocal
                        : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isOriginal
                              ? Icons.mic_rounded
                              : Icons.music_note_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isOriginal ? '导唱' : '伴奏',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            height: 1.0,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 3. 居中快门式录唱主按钮 (72x72)
                  _buildRecordShutter(),
                  // 4. 重录
                  ObsidianGlassCircle(
                    size: 44,
                    solid: _solid,
                    tooltip: '重录',
                    semanticLabel: '重录',
                    onTap: widget.ready ? widget.onRestart : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.replay_rounded,
                          size: 16,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '重录',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            height: 1.0,
                            color: Colors.white.withValues(alpha: 0.82),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 5. 完成
                  hasRecorded
                      ? ObsidianPressable(
                          onTap: _openRecCompleteSheet,
                          tooltip: '完成录唱',
                          semanticLabel: '完成录唱',
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: KaraokeObsidianColors.darkInk,
                                ),
                                SizedBox(height: 2),
                                Text(
                                  '完成',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    height: 1.0,
                                    color: KaraokeObsidianColors.darkInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ObsidianGlassCircle(
                          size: 44,
                          solid: _solid,
                          tooltip: '请先开始录唱',
                          semanticLabel: '完成录唱（尚未录音）',
                          onTap: widget.onFinish,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '完成',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  height: 1.0,
                                  color: Colors.white.withValues(alpha: 0.35),
                                ),
                              ),
                            ],
                          ),
                        ),
                ],
              ),
            ],
          );
        },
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
            recording: widget.state.recording,
          ),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                // Adaptive stage: collapses lyrics when empty and centers MV + pitch ribbon.
                Expanded(
                  child: Column(
                    mainAxisAlignment: hasLyrics
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 4),
                      _buildVideoStage(),
                      _buildPitchGuideRibbon(),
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

/// CustomPainter for the crimson circular recording progress arc around the 72x72 shutter.
class _ShutterProgressArcPainter extends CustomPainter {
  const _ShutterProgressArcPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = 2.5;
    final rect = Offset.zero & size;
    final deflated = rect.deflate(strokeWidth / 2);
    final paint = Paint()
      ..color = KaraokeObsidianColors.crimsonDot
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
    canvas.drawArc(deflated, -math.pi / 2, sweepAngle, false, paint);
  }

  @override
  bool shouldRepaint(_ShutterProgressArcPainter oldDelegate) =>
      progress != oldDelegate.progress;
}
