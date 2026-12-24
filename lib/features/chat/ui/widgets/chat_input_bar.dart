import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/strings/app_color_manager.dart';
import 'package:fitness_admin_chat/core/strings/enum_manager.dart';
import 'package:fitness_admin_chat/core/util/snack_bar_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_sound/flutter_sound.dart' hide PlayerState;
import 'package:image_multi_type/image_multi_type_pakage.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class ChatInputBar extends StatefulWidget {
  const ChatInputBar({
    super.key,
    required this.onSendPressed,
    required this.onSendAudio,
    this.onAttachmentPressed,
    this.isAttachmentUploading = false,
    this.canSendMedia = true,
  });

  final void Function(types.PartialText) onSendPressed;
  final void Function(File audioFile, Duration duration) onSendAudio;
  final VoidCallback? onAttachmentPressed;
  final bool isAttachmentUploading;
  final bool canSendMedia;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> with SingleTickerProviderStateMixin {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  FlutterSoundRecorder? _recorder;
  AudioPlayer? _previewPlayer;
  StreamSubscription<RecordingDisposition>? _recorderSub;
  StreamSubscription<Duration>? _previewPosSub;
  StreamSubscription<Duration?>? _previewDurSub;
  StreamSubscription<PlayerState>? _previewStateSub;

  late final AnimationController _pulseController;

  bool _hasText = false;
  bool _isRecorderOpen = false;
  bool _isRecording = false;
  bool _isLocked = false;
  bool _isRecorded = false;
  bool _isPlayingPreview = false;

  Timer? _timer;
  int _seconds = 0;
  String? _filePath;
  Offset? _pointerOrigin;
  double _dragOffsetX = 0;
  double _dragOffsetY = 0;
  final List<double> _liveAmplitudes = List<double>.filled(20, 0.2, growable: true);

  Duration _previewPosition = Duration.zero;
  Duration _previewDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _textController.addListener(() {
      final hasText = _textController.text.trim().isNotEmpty;
      if (hasText != _hasText) {
        setState(() => _hasText = hasText);
      }
    });
  }

  Future<void> _ensureRecorderInitialized() async {
    _recorder ??= FlutterSoundRecorder();
    if (!_isRecorderOpen) {
      await _recorder!.openRecorder();
      await _recorder!.setSubscriptionDuration(const Duration(milliseconds: 80));
      _isRecorderOpen = true;
    }
  }

  Future<void> _ensurePreviewPlayerInitialized() async {
    if (_previewPlayer != null) return;
    _previewPlayer = AudioPlayer();
    _previewPosSub = _previewPlayer!.positionStream.listen((pos) {
      if (mounted) setState(() => _previewPosition = pos);
    });
    _previewDurSub = _previewPlayer!.durationStream.listen((dur) {
      if (dur != null && mounted) setState(() => _previewDuration = dur);
    });
    _previewStateSub = _previewPlayer!.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed && mounted) {
        _previewPlayer?.pause();
        _previewPlayer?.seek(Duration.zero);
        setState(() {
          _isPlayingPreview = false;
          _previewPosition = Duration.zero;
        });
      }
    });
  }

  Future<void> _startRecording({bool locked = false, Offset? origin}) async {
    if (_isRecording) return;
    _pointerOrigin = origin;
    try {
      final status = await Permission.microphone.request();
      if (status != PermissionStatus.granted) {
        throw RecordingPermissionException('Microphone permission not granted');
      }
      await _ensureRecorderInitialized();

      final tempDir = await getTemporaryDirectory();
      _filePath = '${tempDir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.aac';

      await _recorder!.startRecorder(
        toFile: _filePath,
        codec: Codec.aacADTS,
        sampleRate: 24000,
        bitRate: 48000,
        numChannels: 1,
      );

      _recorderSub?.cancel();
      _recorderSub = _recorder!.onProgress?.listen((event) {
        if (!mounted) return;
        final db = event.decibels ?? 0.0;
        final normalized = ((db - 20) / 50).clamp(0.18, 1.0);
        setState(() {
          _liveAmplitudes.removeAt(0);
          _liveAmplitudes.add(normalized);
        });
      });

      HapticFeedback.mediumImpact();
      setState(() {
        _isRecording = true;
        _isLocked = locked;
        _isRecorded = false;
        _seconds = 0;
        _dragOffsetX = 0;
        _dragOffsetY = 0;
      });

      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _seconds++);
        }
      });
    } catch (e) {
      if (mounted) {
        NoteMessage.showErrorSnackBar(context: context, message: e.toString());
      }
    }
  }

  Future<void> _stopRecording({bool preparePreview = false, bool autoSend = false}) async {
    if (!_isRecording) return;
    _timer?.cancel();
    _recorderSub?.cancel();
    try {
      await _recorder?.stopRecorder();
    } catch (_) {}

    if (autoSend && _filePath != null) {
      final file = File(_filePath!);
      final duration = Duration(seconds: _seconds > 0 ? _seconds : 1);
      setState(() {
        _isRecording = false;
        _isLocked = false;
        _isRecorded = false;
        _seconds = 0;
      });
      if (await file.exists() && await file.length() > 0) {
        widget.onSendAudio(file, duration);
      }
      _filePath = null;
      return;
    }

    if (preparePreview && _filePath != null) {
      await _ensurePreviewPlayerInitialized();
      await _previewPlayer!.setFilePath(_filePath!);
      setState(() {
        _isRecording = false;
        _isRecorded = true;
      });
    } else {
      await _cancelRecording();
    }
  }

  Future<void> _cancelRecording() async {
    _timer?.cancel();
    _recorderSub?.cancel();
    if (_isRecording) {
      try {
        await _recorder?.stopRecorder();
      } catch (_) {}
    }
    await _previewPlayer?.stop();
    if (_filePath != null) {
      try {
        final f = File(_filePath!);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _filePath = null;
        _seconds = 0;
        _isRecording = false;
        _isLocked = false;
        _isRecorded = false;
        _isPlayingPreview = false;
        _previewPosition = Duration.zero;
        _previewDuration = Duration.zero;
        _pointerOrigin = null;
        _dragOffsetX = 0;
        _dragOffsetY = 0;
      });
    }
  }

  Future<void> _sendRecordedPreview() async {
    if (_filePath == null) return;
    await _previewPlayer?.stop();
    final file = File(_filePath!);
    final duration = _previewDuration > Duration.zero
        ? _previewDuration
        : Duration(seconds: _seconds > 0 ? _seconds : 1);
    setState(() {
      _filePath = null;
      _seconds = 0;
      _isRecording = false;
      _isLocked = false;
      _isRecorded = false;
      _isPlayingPreview = false;
    });
    if (await file.exists()) {
      widget.onSendAudio(file, duration);
    }
  }

  Future<void> _togglePreviewPlay() async {
    if (_previewPlayer == null || _filePath == null) return;
    if (_isPlayingPreview) {
      await _previewPlayer!.pause();
      setState(() => _isPlayingPreview = false);
    } else {
      setState(() => _isPlayingPreview = true);
      await _previewPlayer!.play();
    }
  }

  void _handleSendText() {
    final trimmed = _textController.text.trim();
    if (trimmed.isEmpty) return;
    widget.onSendPressed(types.PartialText(text: trimmed));
    _textController.clear();
  }

  String _formatSeconds(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorderSub?.cancel();
    _previewPosSub?.cancel();
    _previewDurSub?.cancel();
    _previewStateSub?.cancel();
    _pulseController.dispose();
    _textController.dispose();
    _focusNode.dispose();
    if (_isRecorderOpen) {
      _recorder?.closeRecorder();
    }
    _previewPlayer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerMove: (event) {
        if (!_isRecording || _isLocked || _pointerOrigin == null) return;
        final dx = event.position.dx - _pointerOrigin!.dx;
        final dy = event.position.dy - _pointerOrigin!.dy;
        setState(() {
          _dragOffsetX = dx;
          _dragOffsetY = dy;
        });
        if (dy < -60) {
          HapticFeedback.selectionClick();
          _pointerOrigin = null;
          setState(() => _isLocked = true);
        } else if (dx.abs() > 90) {
          HapticFeedback.lightImpact();
          _pointerOrigin = null;
          _cancelRecording();
        }
      },
      onPointerUp: (_) {
        if (_isRecording && !_isLocked) {
          _pointerOrigin = null;
          if (_seconds < 1) {
            _cancelRecording();
          } else {
            _stopRecording(autoSend: true);
          }
        }
      },
      onPointerCancel: (_) {
        if (_isRecording && !_isLocked) {
          _pointerOrigin = null;
          _cancelRecording();
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
            child: _isRecorded
                ? _buildPreviewBar(context)
                : _isRecording
                    ? _buildRecordingBar(context)
                    : _buildNormalInputBar(context),
          ),
        ),
      ),
    );
  }

  Widget _buildNormalInputBar(BuildContext context) {
    return Row(
      crossAxisAlignment: .end,
      children: [
        if (widget.canSendMedia && widget.onAttachmentPressed != null)
          Padding(
            padding: EdgeInsets.only(bottom: 3.h),
            child: GestureDetector(
              onTap: widget.isAttachmentUploading ? null : widget.onAttachmentPressed,
              child: Container(
                width: 40.r,
                height: 40.r,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  shape: .circle,
                ),
                alignment: .center,
                child: widget.isAttachmentUploading
                    ? SizedBox(
                        width: 20.r,
                        height: 20.r,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColorManager.mainColor,
                        ),
                      )
                    : ImageMultiType(
                        url: Icons.add_rounded,
                        width: 24.r,
                        height: 24.r,
                        color: AppColorManager.mainColor,
                      ),
              ),
            ),
          ),
        8.horizontalSpace,
        Expanded(
          child: Container(
            constraints: BoxConstraints(maxHeight: 120.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(24.r),
            ),
            child: TextField(
              controller: _textController,
              focusNode: _focusNode,
              maxLines: 5,
              minLines: 1,
              textCapitalization: .sentences,
              cursorColor: AppColorManager.mainColor,
              style: TextStyle(
                color: const Color(0xFF1E293B),
                fontSize: 14.sp,
                height: 1.4,
              ),
              decoration: InputDecoration(
                hintText: 'اكتب رسالة...',
                hintStyle: TextStyle(
                  color: const Color(0xFF94A3B8),
                  fontSize: 13.5.sp,
                ),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
              ),
            ),
          ),
        ),
        8.horizontalSpace,
        Padding(
          padding: EdgeInsets.only(bottom: 2.h),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
            child: _hasText || !widget.canSendMedia
                ? GestureDetector(
                    key: const ValueKey('send_btn'),
                    onTap: _handleSendText,
                    child: Container(
                      width: 42.r,
                      height: 42.r,
                      decoration: const BoxDecoration(
                        color: AppColorManager.mainColor,
                        shape: .circle,
                      ),
                      alignment: .center,
                      child: ImageMultiType(
                        url: Icons.send_rounded,
                        width: 20.r,
                        height: 20.r,
                        color: Colors.white,
                      ),
                    ),
                  )
                : GestureDetector(
                    key: const ValueKey('mic_btn'),
                    onTap: () => _startRecording(locked: true),
                    onLongPressStart: (details) => _startRecording(
                      locked: false,
                      origin: details.globalPosition,
                    ),
                    child: Container(
                      width: 42.r,
                      height: 42.r,
                      decoration: const BoxDecoration(
                        color: AppColorManager.mainColor,
                        shape: .circle,
                      ),
                      alignment: .center,
                      child: ImageMultiType(
                        url: Icons.mic_rounded,
                        width: 22.r,
                        height: 22.r,
                        color: Colors.white,
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecordingBar(BuildContext context) {
    final lockProgress = (-_dragOffsetY / 65).clamp(0.0, 1.0);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: Colors.red.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          FadeTransition(
            opacity: _pulseController,
            child: Container(
              width: 10.r,
              height: 10.r,
              decoration: const BoxDecoration(
                color: Colors.redAccent,
                shape: .circle,
              ),
            ),
          ),
          8.horizontalSpace,
          DrawableText(
            text: _formatSeconds(_seconds),
            size: 14.sp,
            fontWeight: .bold,
            color: const Color(0xFF1E293B),
          ),
          10.horizontalSpace,
          Expanded(
            child: _isLocked
                ? SizedBox(
                    height: 26.h,
                    child: Row(
                      mainAxisAlignment: .spaceEvenly,
                      children: _liveAmplitudes.map((amp) {
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 80),
                          width: 2.5.w,
                          height: (24.h * amp).clamp(4.h, 24.h),
                          decoration: BoxDecoration(
                            color: AppColorManager.mainColor,
                            borderRadius: BorderRadius.circular(2.r),
                          ),
                        );
                      }).toList(),
                    ),
                  )
                : Transform.translate(
                    offset: Offset(_dragOffsetX.clamp(-80.0, 80.0), 0),
                    child: Row(
                      mainAxisAlignment: .center,
                      children: [
                        ImageMultiType(
                          url: Icons.chevron_left_rounded,
                          width: 18.r,
                          height: 18.r,
                          color: const Color(0xFF64748B),
                        ),
                        4.horizontalSpace,
                        Flexible(
                          child: DrawableText(
                            text: 'اسحب للإلغاء',
                            size: 12.sp,
                            color: const Color(0xFF64748B),
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          if (_isLocked) ...[
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: _cancelRecording,
              icon: ImageMultiType(
                url: Icons.delete_outline_rounded,
                width: 22.r,
                height: 22.r,
                color: Colors.redAccent,
              ),
            ),
            10.horizontalSpace,
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _stopRecording(preparePreview: true),
              icon: ImageMultiType(
                url: Icons.pause_circle_outline_rounded,
                width: 24.r,
                height: 24.r,
                color: AppColorManager.mainColor,
              ),
            ),
            10.horizontalSpace,
            GestureDetector(
              onTap: () => _stopRecording(autoSend: true),
              child: Container(
                width: 36.r,
                height: 36.r,
                decoration: const BoxDecoration(
                  color: AppColorManager.mainColor,
                  shape: .circle,
                ),
                alignment: .center,
                child: ImageMultiType(
                  url: Icons.send_rounded,
                  width: 18.r,
                  height: 18.r,
                  color: Colors.white,
                ),
              ),
            ),
          ] else ...[
            Transform.translate(
              offset: Offset(0, -math.min(14.0, lockProgress * 14)),
              child: Container(
                padding: EdgeInsets.all(6.r),
                decoration: BoxDecoration(
                  color: AppColorManager.mainColor.withValues(alpha: 0.12),
                  shape: .circle,
                ),
                child: ImageMultiType(
                  url: Icons.lock_outline_rounded,
                  width: 16.r,
                  height: 16.r,
                  color: AppColorManager.mainColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreviewBar(BuildContext context) {
    final maxSecs = _previewDuration.inSeconds > 0 ? _previewDuration.inSeconds.toDouble() : 1.0;
    final currentSecs = _previewPosition.inSeconds.toDouble().clamp(0.0, maxSecs);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: AppColorManager.mainColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _cancelRecording,
            child: ImageMultiType(
              url: Icons.delete_outline_rounded,
              width: 24.r,
              height: 24.r,
              color: Colors.redAccent,
            ),
          ),
          8.horizontalSpace,
          GestureDetector(
            onTap: _togglePreviewPlay,
            child: ImageMultiType(
              url: _isPlayingPreview ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
              width: 32.r,
              height: 32.r,
              color: AppColorManager.mainColor,
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 3.h,
                thumbShape: RoundSliderThumbShape(enabledThumbRadius: 5.r),
                overlayShape: RoundSliderOverlayShape(overlayRadius: 10.r),
                activeTrackColor: AppColorManager.mainColor,
                inactiveTrackColor: AppColorManager.mainColor.withValues(alpha: 0.25),
                thumbColor: AppColorManager.mainColor,
              ),
              child: Slider(
                min: 0,
                max: maxSecs,
                value: currentSecs,
                onChanged: (val) async {
                  await _previewPlayer?.seek(Duration(seconds: val.toInt()));
                },
              ),
            ),
          ),
          DrawableText(
            text: _isPlayingPreview || _previewPosition.inSeconds > 0
                ? _formatDuration(_previewPosition)
                : _formatSeconds(_seconds),
            size: 11.5.sp,
            fontWeight: .w600,
            color: AppColorManager.mainColor,
          ),
          10.horizontalSpace,
          GestureDetector(
            onTap: _sendRecordedPreview,
            child: Container(
              width: 36.r,
              height: 36.r,
              decoration: const BoxDecoration(
                color: AppColorManager.mainColor,
                shape: .circle,
              ),
              alignment: .center,
              child: ImageMultiType(
                url: Icons.send_rounded,
                width: 18.r,
                height: 18.r,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

