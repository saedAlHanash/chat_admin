import 'dart:async';
import 'dart:math' as math;

import 'package:drawable_text/drawable_text.dart';
import '../../../../core/strings/app_color_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/circle_image_widget.dart';
import 'package:image_multi_type/image_multi_type.dart';
import 'package:just_audio/just_audio.dart';

/// Coordinates active audio playback so only one voice note plays at a time.
class ChatAudioPlaybackManager {
  ChatAudioPlaybackManager._();
  static final ChatAudioPlaybackManager instance = ChatAudioPlaybackManager._();

  AudioPlayer? _activePlayer;
  VoidCallback? _onPausePrevious;

  void claimPlayback(AudioPlayer player, VoidCallback onPause) {
    if (_activePlayer != null && _activePlayer != player) {
      _activePlayer?.pause();
      _onPausePrevious?.call();
    }
    _activePlayer = player;
    _onPausePrevious = onPause;
  }

  void release(AudioPlayer player) {
    if (_activePlayer == player) {
      _activePlayer = null;
      _onPausePrevious = null;
    }
  }
}

class WhatsappVoiceMessageWidget extends StatefulWidget {
  final String audioUrl;
  final String? userAvatar;
  final bool isSender;
  final Duration? initialDuration;

  const WhatsappVoiceMessageWidget({
    super.key,
    required this.audioUrl,
    this.userAvatar,
    this.isSender = true,
    this.initialDuration,
  });

  @override
  State<WhatsappVoiceMessageWidget> createState() => _WhatsappVoiceMessageWidgetState();
}

class _WhatsappVoiceMessageWidgetState extends State<WhatsappVoiceMessageWidget> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<Duration>? _positionSub;

  bool _isPlaying = false;
  bool _isLoading = true;
  bool _hasError = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  double _playbackSpeed = 1.0;

  late final List<double> _waveformBars;
  static const int _barCount = 28;
  static const List<double> _speeds = [1.0, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    if (widget.initialDuration != null && widget.initialDuration! > Duration.zero) {
      _duration = widget.initialDuration!;
    }
    _waveformBars = _generateWaveformBars(widget.audioUrl);
    _initAudio();

    _playerStateSub = _audioPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _resetAudio();
      }
    });
  }

  List<double> _generateWaveformBars(String seed) {
    final random = math.Random(seed.hashCode);
    return List<double>.generate(_barCount, (index) {
      final wave = (math.sin(index * 0.45) + 1) * 0.25;
      final jitter = random.nextDouble() * 0.55;
      return (0.22 + wave + jitter).clamp(0.22, 1.0);
    });
  }

  Future<void> _initAudio() async {
    try {
      final path = await _getCachedAudioPath(widget.audioUrl);
      final dur = await _audioPlayer.setFilePath(path);
      if (dur != null && mounted) {
        setState(() => _duration = dur);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _hasError = true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }

    _durationSub = _audioPlayer.durationStream.listen((d) {
      if (d != null && d > Duration.zero && mounted) {
        setState(() => _duration = d);
      }
    });

    _positionSub = _audioPlayer.positionStream.listen((p) {
      if (mounted) setState(() => _position = p);
    });
  }

  Future<String> _getCachedAudioPath(String url) async {
    final file = await DefaultCacheManager().getSingleFile(url);
    return file.path;
  }

  Future<void> _playPause() async {
    if (_hasError) {
      setState(() {
        _hasError = false;
        _isLoading = true;
      });
      await _initAudio();
      if (_hasError) return;
    }

    if (_audioPlayer.playing) {
      setState(() => _isPlaying = false);
      await _audioPlayer.pause();
    } else {
      ChatAudioPlaybackManager.instance.claimPlayback(_audioPlayer, () {
        if (mounted) setState(() => _isPlaying = false);
      });
      setState(() => _isPlaying = true);
      await _audioPlayer.play();
    }
  }

  void _resetAudio() {
    _audioPlayer.pause();
    _audioPlayer.seek(Duration.zero);
    ChatAudioPlaybackManager.instance.release(_audioPlayer);
    if (mounted) {
      setState(() {
        _isPlaying = false;
        _position = Duration.zero;
      });
    }
  }

  void _toggleSpeed() {
    final currentIndex = _speeds.indexOf(_playbackSpeed);
    final nextIndex = (currentIndex + 1) % _speeds.length;
    final nextSpeed = _speeds[nextIndex];
    _audioPlayer.setSpeed(nextSpeed);
    setState(() => _playbackSpeed = nextSpeed);
  }

  Future<void> _seekToRatio(double ratio) async {
    if (_duration <= Duration.zero) return;
    final clamped = ratio.clamp(0.0, 1.0);
    final target = Duration(milliseconds: (_duration.inMilliseconds * clamped).round());
    await _audioPlayer.seek(target);
    if (mounted) setState(() => _position = target);
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes);
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _playerStateSub?.cancel();
    _durationSub?.cancel();
    _positionSub?.cancel();
    ChatAudioPlaybackManager.instance.release(_audioPlayer);
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final iconColor = widget.isSender ? Colors.white : AppColorManager.mainColor;
    final activeBarColor = widget.isSender ? Colors.white : AppColorManager.mainColor;
    final inactiveBarColor = widget.isSender
        ? Colors.white.withValues(alpha: 0.32)
        : const Color(0xFFCBD5E1);
    final textColor = widget.isSender
        ? Colors.white.withValues(alpha: 0.9)
        : const Color(0xFF64748B);

    final progress = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      constraints: BoxConstraints(maxWidth: 270.w),
      child: Row(
        mainAxisSize: .min,
        children: [
          Stack(
            clipBehavior: .none,
            children: [
              CircleImageWidget(
                url: widget.userAvatar,
                size: 40.r,
              ),
              PositionedDirectional(
                bottom: -2,
                end: -2,
                child: Container(
                  padding: EdgeInsets.all(2.r),
                  decoration: BoxDecoration(
                    color: widget.isSender ? AppColorManager.mainColor : Colors.white,
                    shape: .circle,
                  ),
                  child: ImageMultiType(
                    url: Icons.mic,
                    width: 12.r,
                    height: 12.r,
                    color: widget.isSender ? Colors.greenAccent : AppColorManager.mainColor,
                  ),
                ),
              ),
            ],
          ),
          8.horizontalSpace,
          GestureDetector(
            onTap: _isLoading ? null : _playPause,
            child: Container(
              width: 34.r,
              height: 34.r,
              decoration: BoxDecoration(
                color: widget.isSender
                    ? Colors.white.withValues(alpha: 0.18)
                    : AppColorManager.mainColor.withValues(alpha: 0.1),
                shape: .circle,
              ),
              alignment: .center,
              child: _isLoading
                  ? SizedBox(
                      width: 18.r,
                      height: 18.r,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(iconColor),
                      ),
                    )
                  : ImageMultiType(
                      url: _hasError
                          ? Icons.refresh_rounded
                          : (_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      width: 22.r,
                      height: 22.r,
                      color: iconColor,
                    ),
            ),
          ),
          8.horizontalSpace,
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              mainAxisSize: .min,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    return GestureDetector(
                      behavior: .opaque,
                      onTapDown: (details) {
                        if (constraints.maxWidth > 0) {
                          _seekToRatio(details.localPosition.dx / constraints.maxWidth);
                        }
                      },
                      onHorizontalDragUpdate: (details) {
                        if (constraints.maxWidth > 0) {
                          _seekToRatio(details.localPosition.dx / constraints.maxWidth);
                        }
                      },
                      child: SizedBox(
                        height: 28.h,
                        child: Row(
                          mainAxisAlignment: .spaceBetween,
                          crossAxisAlignment: .center,
                          children: List.generate(_barCount, (index) {
                            final barProgress = (index + 1) / _barCount;
                            final isActive = barProgress <= progress;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              width: 2.5.w,
                              height: (24.h * _waveformBars[index]).clamp(5.h, 24.h),
                              decoration: BoxDecoration(
                                color: isActive ? activeBarColor : inactiveBarColor,
                                borderRadius: BorderRadius.circular(2.r),
                              ),
                            );
                          }),
                        ),
                      ),
                    );
                  },
                ),
                4.verticalSpace,
                Row(
                  mainAxisAlignment: .spaceBetween,
                  children: [
                    DrawableText(
                      text: _isPlaying || _position.inSeconds > 0
                          ? _formatDuration(_position)
                          : _formatDuration(_duration),
                      color: textColor,
                      size: 10.5.sp,
                    ),
                    if (_isPlaying || _playbackSpeed != 1.0)
                      GestureDetector(
                        onTap: _toggleSpeed,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: widget.isSender
                                ? Colors.white.withValues(alpha: 0.2)
                                : AppColorManager.mainColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: DrawableText(
                            text: '${_playbackSpeed.toStringAsFixed(_playbackSpeed == 1.5 ? 1 : 0)}x',
                            color: widget.isSender ? Colors.white : AppColorManager.mainColor,
                            size: 10.sp,
                            fontWeight: .w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
