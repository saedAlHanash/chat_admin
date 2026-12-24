import 'dart:async';
import 'dart:io';

import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/strings/app_color_manager.dart';
import 'package:fitness_admin_chat/core/strings/enum_manager.dart';
import 'package:fitness_admin_chat/core/util/snack_bar_message.dart';
import 'package:fitness_admin_chat/core/widgets/my_button.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:fitness_admin_chat/features/chat/ui/widgets/whatsapp_voice_message_widget.dart';

class AudioRecorderWidget extends StatefulWidget {
  const AudioRecorderWidget({super.key, required this.onSendAudio});

  final Function(File?) onSendAudio;

  @override
  State createState() => _AudioRecorderWidgetState();
}

class _AudioRecorderWidgetState extends State<AudioRecorderWidget> {
  FlutterSoundRecorder? _recorder;
  AudioPlayer? _previewPlayer;
  bool _isRecording = false;
  bool _isLocked = false;
  bool _isRecorded = false;
  bool _isPlayingPreview = false;

  Timer? _timer;
  int _seconds = 0;
  String? _filePath;

  Duration _previewPosition = Duration.zero;
  Duration _previewDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _recorder = FlutterSoundRecorder();
    _previewPlayer = AudioPlayer();
    _initRecorder();

    _previewPlayer!.positionStream.listen((pos) {
      if (mounted) setState(() => _previewPosition = pos);
    });
    _previewPlayer!.durationStream.listen((dur) {
      if (dur != null && mounted) setState(() => _previewDuration = dur);
    });
    _previewPlayer!.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed && mounted) {
        setState(() {
          _isPlayingPreview = false;
          _previewPosition = Duration.zero;
        });
      }
    });
  }

  Future<void> _initRecorder() async {
    await _recorder!.openRecorder();
  }

  Future<void> _startRecording() async {
    try {
      var status = await Permission.microphone.request();
      if (status != PermissionStatus.granted) {
        throw RecordingPermissionException('Microphone permission not granted');
      }
      Directory tempDir = await getTemporaryDirectory();
      _filePath = '${tempDir.path}/recorded_audio_${DateTime.now().millisecondsSinceEpoch}.aac';

      await _recorder!.startRecorder(
        toFile: _filePath,
        codec: Codec.aacADTS,
        sampleRate: 24000,
        bitRate: 48000,
        numChannels: 1,
      );

      setState(() {
        _isRecording = true;
        _isLocked = false;
        _isRecorded = false;
        _seconds = 0;
      });

      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() {
            _seconds++;
          });
        }
      });
    } catch (e) {
      if (!mounted || !context.mounted) return;
      NoteMessage.showErrorDialog(context, text: e.toString());
    }
  }

  Future<void> _stopRecording({bool preparePreview = true}) async {
    if (!_isRecording) return;
    await _recorder!.stopRecorder();
    _timer?.cancel();

    if (preparePreview && _filePath != null) {
      await _previewPlayer!.setFilePath(_filePath!);
      setState(() {
        _isRecording = false;
        _isRecorded = true;
      });
    } else {
      setState(() {
        _isRecording = false;
        _isRecorded = false;
      });
    }
  }

  void _resetRecording() async {
    if (_filePath != null) {
      try {
        await File(_filePath!).delete();
      } catch (_) {}
    }
    _previewPlayer?.stop();
    setState(() {
      _filePath = null;
      _seconds = 0;
      _isRecording = false;
      _isLocked = false;
      _isRecorded = false;
      _isPlayingPreview = false;
    });
  }

  void _togglePreviewPlay() async {
    if (_previewPlayer == null || _filePath == null) return;
    if (_isPlayingPreview) {
      await _previewPlayer!.pause();
      setState(() => _isPlayingPreview = false);
    } else {
      setState(() => _isPlayingPreview = true);
      await _previewPlayer!.play();
    }
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final minutes = twoDigits(duration.inMinutes);
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  @override
  void dispose() {
    _recorder?.closeRecorder();
    _previewPlayer?.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_isRecorded) ...[
          // Preview player UI before sending
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: AppColorManager.mainColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: _togglePreviewPlay,
                  icon: Icon(
                    _isPlayingPreview ? Icons.pause_circle_filled : Icons.play_circle_filled,
                    size: 38.r,
                    color: AppColorManager.mainColor,
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 4.h,
                      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6.r),
                      activeTrackColor: AppColorManager.mainColor,
                      inactiveTrackColor: AppColorManager.grey.withValues(alpha: 0.3),
                      thumbColor: AppColorManager.mainColor,
                    ),
                    child: Slider(
                      min: 0,
                      max: _previewDuration.inSeconds > 0 ? _previewDuration.inSeconds.toDouble() : 1.0,
                      value: _previewPosition.inSeconds.toDouble().clamp(
                        0.0,
                        _previewDuration.inSeconds > 0 ? _previewDuration.inSeconds.toDouble() : 1.0,
                      ),
                      onChanged: (val) async {
                        final pos = Duration(seconds: val.toInt());
                        await _previewPlayer?.seek(pos);
                      },
                    ),
                  ),
                ),
                DrawableText(
                  text: _isPlayingPreview || _previewPosition.inSeconds > 0
                      ? _formatDuration(_previewPosition)
                      : _formatTime(_seconds),
                  color: AppColorManager.mainColor,
                  size: 13.sp,
                  fontWeight: .bold,
                ),
              ],
            ),
          ),
          20.verticalSpace,
          Row(
            children: [
              Expanded(
                child: MyButton(
                  onTap: _resetRecording,
                  icon: ImageMultiType(url: Icons.delete, color: Colors.white),
                  text: 'حذف',
                  color: Colors.red,
                ),
              ),
              15.horizontalSpace,
              Expanded(
                child: MyButton(
                  iconAlignment: IconAlignment.end,
                  onTap: () async {
                    if (_filePath != null) {
                      final file = File(_filePath!);
                      if (kDebugMode) {
                        final bytes = await file.length();
                        final kb = (bytes / 1024).toStringAsFixed(2);
                        final mb = (bytes / (1024 * 1024)).toStringAsFixed(2);
                        debugPrint('ðŸŽ™ï¸ Recorded Voice Note Size: $bytes bytes ($kb KB / $mb MB)');
                      }
                      widget.onSendAudio(file);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                  icon: ImageMultiType(url: Icons.send, color: Colors.white),
                  text: 'إرسال',
                  color: AppColorManager.mainColor,
                ),
              ),
            ],
          ),
        ] else ...[
          // Recording & Gesture control UI
          DrawableText(
            text: _formatTime(_seconds),
            color: _isRecording ? Colors.red : Colors.black,
            size: 36.sp,
            fontWeight: .bold,
          ),
          15.verticalSpace,

          if (_isRecording && _isLocked)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _resetRecording,
                  icon: Icon(Icons.delete_outline, color: Colors.red, size: 28.r),
                ),
                15.horizontalSpace,
                IconButton(
                  onPressed: () => _stopRecording(preparePreview: true),
                  icon: Icon(Icons.stop_circle_outlined, color: AppColorManager.mainColor, size: 36.r),
                ),
                15.horizontalSpace,
                IconButton(
                  onPressed: () async {
                    await _stopRecording(preparePreview: false);
                    if (_filePath != null && context.mounted) {
                      final file = File(_filePath!);
                      if (kDebugMode) {
                        final bytes = await file.length();
                        final kb = (bytes / 1024).toStringAsFixed(2);
                        final mb = (bytes / (1024 * 1024)).toStringAsFixed(2);
                        debugPrint('ðŸŽ™ï¸ Recorded Voice Note Size: $bytes bytes ($kb KB / $mb MB)');
                      }
                      widget.onSendAudio(file);
                      if (mounted && context.mounted) Navigator.of(context).pop();
                    }
                  },
                  icon: Icon(Icons.send, color: AppColorManager.secondColor, size: 28.r),
                ),
              ],
            )
          else
            GestureDetector(
              onTap: () {
                if (_isRecording) {
                  _stopRecording(preparePreview: true);
                } else if (!_isRecording && !_isRecorded) {
                  _startRecording();
                }
              },
              onLongPressStart: (_) {
                if (!_isRecording) _startRecording();
              },
              onLongPressMoveUpdate: (details) {
                if (!_isRecording || _isLocked) return;
                if (details.localOffsetFromOrigin.dy < -60) {
                  setState(() => _isLocked = true);
                }
              },
              onLongPressEnd: (_) {
                if (_isRecording && !_isLocked) {
                  _stopRecording(preparePreview: true);
                }
              },
              child: Container(
                padding: EdgeInsets.all(20.r),
                decoration: BoxDecoration(
                  color: _isRecording ? Colors.red : AppColorManager.mainColor,
                  shape: BoxShape.circle,
                  boxShadow: _isRecording
                      ? [
                          BoxShadow(
                            color: Colors.red.withValues(alpha: 0.4),
                            blurRadius: 15,
                            spreadRadius: 5,
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  _isRecording ? Icons.mic : Icons.mic_none,
                  color: Colors.white,
                  size: 36.r,
                ),
              ),
            ),
          10.verticalSpace,
        ],
      ],
    );
  }
}

class AudioMessageBuilder extends StatelessWidget {
  final String audioUrl;
  final String? userAvatar;
  final bool isSender;
  final Duration? initialDuration;

  const AudioMessageBuilder({
    super.key,
    required this.audioUrl,
    this.userAvatar,
    this.isSender = true,
    this.initialDuration,
  });

  @override
  Widget build(BuildContext context) {
    return WhatsappVoiceMessageWidget(
      audioUrl: audioUrl,
      userAvatar: userAvatar,
      isSender: isSender,
      initialDuration: initialDuration,
    );
  }
}

