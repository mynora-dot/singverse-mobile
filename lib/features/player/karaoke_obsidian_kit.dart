import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../library/widgets.dart';

/// Smoked Obsidian Liquid Glass palette shared by Page 1 & Page 2.
abstract final class KaraokeObsidianColors {
  static const background = Color(0xFF120F15);
  static const videoSurface = Color(0xFF050507);
  static const darkInk = Color(0xFF121016);

  // Single-layer liquid glass tokens.
  static const glassFill = Color(0x12FFFFFF); // white 0.07
  static const glassSubtleFill = Color(0x0DFFFFFF); // white 0.05
  static const glassActiveFill = Color(0x21FFFFFF); // white 0.13
  static const glassBorder = Color(0x1CFFFFFF); // white 0.11
  static const glassSubtleBorder = Color(0x17FFFFFF); // white 0.09
  static const glassSpecular = Color(0x2BFFFFFF); // white 0.17

  // Edge-to-edge bottom sheet surface.
  static const sheetBackground = Color(0xE6131117);
  static const sheetBorder = Color(0x29FFFFFF); // white 0.16

  // Restrained studio crimson accent.
  static const crimsonTop = Color(0xFFC23B4D);
  static const crimsonBottom = Color(0xFF9F2B3C);
  static const crimsonDot = Color(0xFFE05262);
  static const crimsonRecBadgeDot = Color(0xFFE04F5F);
  static const crimsonWaveform = Color(0xFFD65363);

  // Low-saturation warm amber for loop segment & modified badge.
  static const amberBg = Color(0x26FDE68A);
  static const amberBorder = Color(0x4DFDE68A);
  static const amberText = Color(0xFFFEF3C7);
  static const amberHint = Color(0xCCFDE68A);
  static const amberWaveform = Color(0x7AF6D391);
  static const amberDot = Color(0xFFFCD34D);
}

/// Formats milliseconds as `m:ss` (e.g. `0:23`, `4:09`).
String formatKaraokeTime(int ms) {
  final totalSeconds = (ms <= 0 ? 0 : ms ~/ 1000);
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

/// Formats recording duration as `mm:ss` (e.g. `00:16`).
String formatRecTimer(int ms) {
  final totalSeconds = (ms <= 0 ? 0 : ms ~/ 1000);
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}

/// Low-opacity, high-blur ambient cinema glow positioned behind the 16:9 MV.
class ObsidianAmbientGlow extends StatelessWidget {
  const ObsidianAmbientGlow({
    super.key,
    required this.state,
    required this.song,
    this.centered = false,
    this.recording = false,
  });

  final AppState state;
  final Song song;
  final bool centered;
  final bool recording;

  @override
  Widget build(BuildContext context) {
    final solid = state.reduceTransparency || state.performanceMode;
    final opacity = recording ? 0.50 : 0.36;
    final hasCover = song.cover?.trim().isNotEmpty == true;

    Widget glowVisual;
    if (hasCover) {
      glowVisual = Artwork(
        state: state,
        path: song.cover,
        revision: song.coverVersion,
        label: '',
        size: 320,
      );
    } else {
      glowVisual = const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.72,
            colors: [Color(0xFF6B2838), Color(0xFF2E1A2A), Color(0x00120F15)],
          ),
        ),
      );
    }

    if (!solid) {
      glowVisual = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: 48,
          sigmaY: 48,
          tileMode: TileMode.decal,
        ),
        child: glowVisual,
      );
    }

    return IgnorePointer(
      child: AnimatedPositioned(
        duration: const Duration(milliseconds: 420),
        curve: const Cubic(0.32, 0.72, 0, 1),
        top: centered ? 150 : 72,
        left: -24,
        right: -24,
        height: 320,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 450),
          opacity: solid ? opacity * 0.45 : opacity,
          child: Transform.scale(
            scale: 1.08,
            child: ClipRect(child: SizedBox.expand(child: glowVisual)),
          ),
        ),
      ),
    );
  }
}

/// Pressable wrapper with subtle 0.94 scale feedback.
class ObsidianPressable extends StatefulWidget {
  const ObsidianPressable({
    super.key,
    required this.child,
    this.onTap,
    this.tooltip,
    this.semanticLabel,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? tooltip;
  final String? semanticLabel;
  final bool enabled;

  @override
  State<ObsidianPressable> createState() => _ObsidianPressableState();
}

class _ObsidianPressableState extends State<ObsidianPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active ? (_) => _setPressed(true) : null,
      onTapUp: active ? (_) => _setPressed(false) : null,
      onTapCancel: active ? () => _setPressed(false) : null,
      onTap: active ? widget.onTap : null,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      content = Tooltip(message: widget.tooltip!, child: content);
    }
    if (widget.semanticLabel != null && widget.semanticLabel!.isNotEmpty) {
      content = Semantics(
        button: true,
        enabled: active,
        label: widget.semanticLabel,
        child: content,
      );
    }
    return content;
  }
}

/// Single-layer Smoked Obsidian Liquid Glass circular button.
/// Never nests glass inside glass.
class ObsidianGlassCircle extends StatelessWidget {
  const ObsidianGlassCircle({
    super.key,
    required this.size,
    required this.child,
    this.onTap,
    this.subtle = false,
    this.solid = false,
    this.fillColor,
    this.borderColor,
    this.tooltip,
    this.semanticLabel,
    this.enabled = true,
  });

  final double size;
  final Widget child;
  final VoidCallback? onTap;
  final bool subtle;
  final bool solid;
  final Color? fillColor;
  final Color? borderColor;
  final String? tooltip;
  final String? semanticLabel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final bg =
        fillColor ??
        (subtle
            ? KaraokeObsidianColors.glassSubtleFill
            : KaraokeObsidianColors.glassFill);
    final border =
        borderColor ??
        (subtle
            ? KaraokeObsidianColors.glassSubtleBorder
            : KaraokeObsidianColors.glassBorder);
    final blurSigma = subtle ? 18.0 : 24.0;

    Widget surface = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: solid ? const Color(0xFF1F1C24) : bg,
        border: Border.all(color: border, width: 1),
        gradient: solid
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.24, 1.0],
                colors: [
                  Colors.white.withValues(alpha: subtle ? 0.08 : 0.12),
                  Colors.transparent,
                  Colors.transparent,
                ],
              ),
      ),
      alignment: Alignment.center,
      child: child,
    );

    if (!solid) {
      surface = ClipOval(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: surface,
        ),
      );
    } else {
      surface = ClipOval(child: surface);
    }

    return ObsidianPressable(
      onTap: onTap,
      tooltip: tooltip,
      semanticLabel: semanticLabel,
      enabled: enabled,
      child: surface,
    );
  }
}

/// Single-layer Smoked Obsidian Liquid Glass pill button (e.g. 选段).
class ObsidianGlassPill extends StatelessWidget {
  const ObsidianGlassPill({
    super.key,
    required this.child,
    this.height = 36,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.onTap,
    this.solid = false,
    this.highlighted = false,
    this.tooltip,
    this.semanticLabel,
    this.enabled = true,
  });

  final Widget child;
  final double height;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool solid;
  final bool highlighted;
  final String? tooltip;
  final String? semanticLabel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final bg = highlighted
        ? KaraokeObsidianColors.amberBg
        : KaraokeObsidianColors.glassSubtleFill;
    final border = highlighted
        ? KaraokeObsidianColors.amberBorder
        : KaraokeObsidianColors.glassSubtleBorder;

    Widget surface = Container(
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: solid
            ? (highlighted ? const Color(0xFF3A3122) : const Color(0xFF1F1C24))
            : bg,
        border: Border.all(color: border, width: 1),
      ),
      alignment: Alignment.center,
      child: child,
    );

    if (!solid) {
      surface = ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: surface,
        ),
      );
    } else {
      surface = ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: surface,
      );
    }

    return ObsidianPressable(
      onTap: onTap,
      tooltip: tooltip,
      semanticLabel: semanticLabel,
      enabled: enabled,
      child: surface,
    );
  }
}

/// 46-bar vertical acoustic waveform progress bar supporting tap & drag scrubbing.
class KaraokeWaveformScrubber extends StatefulWidget {
  const KaraokeWaveformScrubber({
    super.key,
    required this.progress,
    required this.onSeekEnd,
    this.onSeekStart,
    this.onSeekUpdate,
    this.enabled = true,
    this.height = 28,
    this.recordingAccent = false,
    this.loopEnabled = false,
    this.loopStart = 0,
    this.loopEnd = 0,
    this.semanticLabel = '播放进度',
  });

  /// Normalized progress in [0.0, 1.0].
  final double progress;
  final ValueChanged<double>? onSeekStart;
  final ValueChanged<double>? onSeekUpdate;
  final ValueChanged<double> onSeekEnd;
  final bool enabled;
  final double height;
  final bool recordingAccent;
  final bool loopEnabled;
  final double loopStart;
  final double loopEnd;
  final String semanticLabel;

  static const List<double> waveProfile = [
    0.22,
    0.28,
    0.36,
    0.24,
    0.42,
    0.58,
    0.48,
    0.34,
    0.64,
    0.76,
    0.60,
    0.44,
    0.52,
    0.82,
    0.92,
    0.70,
    0.55,
    0.46,
    0.68,
    0.88,
    0.96,
    0.78,
    0.62,
    0.48,
    0.58,
    0.74,
    0.84,
    0.66,
    0.52,
    0.72,
    0.94,
    0.86,
    0.68,
    0.54,
    0.44,
    0.62,
    0.78,
    0.64,
    0.48,
    0.38,
    0.52,
    0.60,
    0.44,
    0.34,
    0.26,
    0.20,
  ];

  @override
  State<KaraokeWaveformScrubber> createState() =>
      _KaraokeWaveformScrubberState();
}

class _KaraokeWaveformScrubberState extends State<KaraokeWaveformScrubber> {
  double? _dragFraction;

  double _fractionFor(double dx, double width) {
    if (width <= 0) return 0;
    return (dx / width).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final displayProgress = (_dragFraction ?? widget.progress).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Semantics(
          slider: true,
          enabled: widget.enabled,
          label: widget.semanticLabel,
          value: '${(displayProgress * 100).round()}%',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: widget.enabled
                ? (details) {
                    final f = _fractionFor(details.localPosition.dx, width);
                    widget.onSeekStart?.call(f);
                    widget.onSeekUpdate?.call(f);
                    widget.onSeekEnd(f);
                  }
                : null,
            onHorizontalDragStart: widget.enabled
                ? (details) {
                    final f = _fractionFor(details.localPosition.dx, width);
                    setState(() => _dragFraction = f);
                    widget.onSeekStart?.call(f);
                  }
                : null,
            onHorizontalDragUpdate: widget.enabled
                ? (details) {
                    final f = _fractionFor(details.localPosition.dx, width);
                    setState(() => _dragFraction = f);
                    widget.onSeekUpdate?.call(f);
                  }
                : null,
            onHorizontalDragEnd: widget.enabled
                ? (_) {
                    final f = _dragFraction;
                    setState(() => _dragFraction = null);
                    if (f != null) widget.onSeekEnd(f);
                  }
                : null,
            onHorizontalDragCancel: widget.enabled
                ? () {
                    final f = _dragFraction;
                    setState(() => _dragFraction = null);
                    if (f != null) widget.onSeekEnd(f);
                  }
                : null,
            child: SizedBox(
              height: widget.height,
              width: double.infinity,
              child: CustomPaint(
                painter: _WaveformPainter(
                  progress: displayProgress,
                  recordingAccent: widget.recordingAccent,
                  loopEnabled: widget.loopEnabled,
                  loopStart: widget.loopStart,
                  loopEnd: widget.loopEnd,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WaveformPainter extends CustomPainter {
  const _WaveformPainter({
    required this.progress,
    required this.recordingAccent,
    required this.loopEnabled,
    required this.loopStart,
    required this.loopEnd,
  });

  final double progress;
  final bool recordingAccent;
  final bool loopEnabled;
  final double loopStart;
  final double loopEnd;

  @override
  void paint(Canvas canvas, Size size) {
    const profile = KaraokeWaveformScrubber.waveProfile;
    final count = profile.length;
    if (count == 0 || size.width <= 0 || size.height <= 0) return;

    const gap = 2.5;
    final barWidth = ((size.width - gap * (count - 1)) / count).clamp(1.5, 6.0);
    final totalWidth = barWidth * count + gap * (count - 1);
    final startX = (size.width - totalWidth) / 2;
    final centerY = size.height / 2;

    final playedColor = recordingAccent
        ? KaraokeObsidianColors.crimsonWaveform
        : Colors.white.withValues(alpha: 0.92);
    final unplayedColor = Colors.white.withValues(alpha: 0.16);
    const loopColor = KaraokeObsidianColors.amberWaveform;

    final paint = Paint()..style = PaintingStyle.fill;
    final radius = Radius.circular(barWidth / 2);

    for (var i = 0; i < count; i++) {
      final pos = (i + 0.5) / count;
      final played = pos <= progress;
      final inLoop = loopEnabled && pos >= loopStart && pos <= loopEnd;
      if (played) {
        paint.color = playedColor;
      } else if (inLoop) {
        paint.color = loopColor;
      } else {
        paint.color = unplayedColor;
      }
      final barHeight = (size.height * profile[i].clamp(0.18, 1.0)).clamp(
        3.0,
        size.height,
      );
      final left = startX + i * (barWidth + gap);
      final rect = Rect.fromLTWH(
        left,
        centerY - barHeight / 2,
        barWidth,
        barHeight,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), paint);
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      recordingAccent != oldDelegate.recordingAccent ||
      loopEnabled != oldDelegate.loopEnabled ||
      loopStart != oldDelegate.loopStart ||
      loopEnd != oldDelegate.loopEnd;
}

/// Edge-to-edge full-width Smoked Obsidian bottom sheet.
/// Zero horizontal/bottom margins, top 28px radius, `#E6131117` frosted surface.
Future<T?> showObsidianSheet<T>({
  required BuildContext context,
  required AppState state,
  required WidgetBuilder builder,
}) {
  final solid = state.reduceTransparency || state.performanceMode;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.56),
    constraints: const BoxConstraints(maxWidth: double.infinity),
    builder: (sheetContext) {
      final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;
      Widget panel = Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: solid
              ? const Color(0xFF15131A)
              : KaraokeObsidianColors.sheetBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: const Border(
            top: BorderSide(color: KaraokeObsidianColors.sheetBorder, width: 1),
          ),
        ),
        padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Flexible(child: builder(sheetContext)),
          ],
        ),
      );

      if (!solid) {
        panel = ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 36, sigmaY: 36),
            child: panel,
          ),
        );
      }

      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.86,
        ),
        child: panel,
      );
    },
  );
}

/// Shared primary pill button used at the bottom of obsidian sheets.
class ObsidianSheetActionButton extends StatelessWidget {
  const ObsidianSheetActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return ObsidianPressable(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: primary ? Colors.white : Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: primary
              ? null
              : Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: 1,
                ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: primary ? FontWeight.w600 : FontWeight.w500,
            color: primary ? KaraokeObsidianColors.darkInk : Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Custom toggle switch matching the dark obsidian prototype.
class ObsidianToggleSwitch extends StatelessWidget {
  const ObsidianToggleSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final w = compact ? 40.0 : 44.0;
    final h = compact ? 20.0 : 24.0;
    final knob = compact ? 16.0 : 20.0;
    return GestureDetector(
      onTap: onChanged == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onChanged!(!value);
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        width: w,
        height: h,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: value
              ? Colors.white.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.15),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: knob,
            height: knob,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: KaraokeObsidianColors.darkInk,
            ),
          ),
        ),
      ),
    );
  }
}
