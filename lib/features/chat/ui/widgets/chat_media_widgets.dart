import 'dart:io';

import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/strings/app_color_manager.dart';
import 'package:fitness_admin_chat/services/compress_service/compress_config.dart';
import 'package:fitness_admin_chat/services/compress_service/compress_service.dart';
import 'package:fitness_admin_chat/services/compress_service/video_compressor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';
import 'package:fitness_admin_chat/core/helper/launcher_helper.dart';
import 'package:video_compress/video_compress.dart';

String formatChatFileSize(num bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '${bytes.toInt()} B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(2)} MB';
}

bool isVideoAttachment({String? mimeType, String? name, String? uri}) {
  if (mimeType != null && mimeType.toLowerCase().startsWith('video/')) {
    return true;
  }
  final target = (name ?? uri ?? '').toLowerCase();
  return target.endsWith('.mp4') ||
      target.endsWith('.mov') ||
      target.endsWith('.avi') ||
      target.endsWith('.mkv') ||
      target.endsWith('.webm') ||
      target.endsWith('.m4v');
}

class ChatAttachmentSheet extends StatelessWidget {
  const ChatAttachmentSheet({
    super.key,
    required this.onCameraTap,
    required this.onGalleryTap,
    required this.onVideoTap,
    required this.onDocumentTap,
  });

  final VoidCallback onCameraTap;
  final VoidCallback onGalleryTap;
  final VoidCallback onVideoTap;
  final VoidCallback onDocumentTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 24.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        child: Column(
          mainAxisSize: .min,
          children: [
            Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            16.verticalSpace,
            DrawableText(
              text: 'اختر نوع المرفق للإرسال',
              size: 16.sp,
              fontWeight: .bold,
              color: const Color(0xFF1E293B),
            ),
            20.verticalSpace,
            Row(
              mainAxisAlignment: .spaceAround,
              children: [
                _AttachmentOptionItem(
                  icon: Icons.camera_alt_rounded,
                  label: 'الكاميرا',
                  color: const Color(0xFFEC4899),
                  onTap: () {
                    Navigator.pop(context);
                    onCameraTap();
                  },
                ),
                _AttachmentOptionItem(
                  icon: Icons.photo_library_rounded,
                  label: 'المعرض',
                  color: const Color(0xFF8B5CF6),
                  onTap: () {
                    Navigator.pop(context);
                    onGalleryTap();
                  },
                ),
                _AttachmentOptionItem(
                  icon: Icons.videocam_rounded,
                  label: 'فيديو',
                  color: const Color(0xFFF59E0B),
                  onTap: () {
                    Navigator.pop(context);
                    onVideoTap();
                  },
                ),
                _AttachmentOptionItem(
                  icon: Icons.insert_drive_file_rounded,
                  label: 'مستند',
                  color: const Color(0xFF3B82F6),
                  onTap: () {
                    Navigator.pop(context);
                    onDocumentTap();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentOptionItem extends StatelessWidget {
  const _AttachmentOptionItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: .min,
        children: [
          Container(
            width: 56.r,
            height: 56.r,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: .circle,
            ),
            alignment: .center,
            child: ImageMultiType(
              url: icon,
              width: 26.r,
              height: 26.r,
              color: color,
            ),
          ),
          8.verticalSpace,
          DrawableText(
            text: label,
            size: 12.sp,
            fontWeight: .w600,
            color: const Color(0xFF334155),
          ),
        ],
      ),
    );
  }
}

class ChatMediaPreviewResult {
  const ChatMediaPreviewResult({
    required this.file,
    required this.fileSizeBytes,
    required this.compressed,
  });

  final File file;
  final int fileSizeBytes;
  final bool compressed;
}

class ChatMediaPreviewDialog extends StatefulWidget {
  const ChatMediaPreviewDialog({
    super.key,
    required this.file,
    required this.isVideo,
    required this.fileSizeBytes,
  });

  final File file;
  final bool isVideo;
  final int fileSizeBytes;

  static Future<ChatMediaPreviewResult?> show(
    BuildContext context, {
    required File file,
    required bool isVideo,
    required int fileSizeBytes,
  }) {
    return showDialog<ChatMediaPreviewResult>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black87,
      builder: (_) => ChatMediaPreviewDialog(
        file: file,
        isVideo: isVideo,
        fileSizeBytes: fileSizeBytes,
      ),
    );
  }

  @override
  State<ChatMediaPreviewDialog> createState() => _ChatMediaPreviewDialogState();
}

class _ChatMediaPreviewDialogState extends State<ChatMediaPreviewDialog> {
  bool _compressEnabled = true;
  VideoCompressionLevel _selectedLevel = .medium;
  bool _isCompressing = false;
  double _progress = 0;
  File? _thumbnailFile;
  MediaInfo? _mediaInfo;
  Subscription? _progressSub;

  @override
  void initState() {
    super.initState();
    if (widget.isVideo) {
      _loadVideoMetadata();
    }
  }

  @override
  void dispose() {
    _progressSub?.unsubscribe();
    super.dispose();
  }

  Future<void> _loadVideoMetadata() async {
    try {
      final results = await Future.wait([
        VideoCompressor.getThumbnail(widget.file.path),
        VideoCompressor.getMediaInfo(widget.file.path),
      ]);
      if (!mounted) return;
      setState(() {
        _thumbnailFile = results[0] as File;
        _mediaInfo = results[1] as MediaInfo;
      });
    } catch (_) {}
  }

  String _formatDuration(double? ms) {
    if (ms == null || ms <= 0) return '';
    final totalSeconds = (ms / 1000).round();
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _handleCancel() async {
    if (_isCompressing) {
      await VideoCompressor.cancel();
      _progressSub?.unsubscribe();
      if (mounted) {
        setState(() {
          _isCompressing = false;
          _progress = 0;
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(null);
  }

  Future<void> _handleSend() async {
    if (!widget.isVideo || !_compressEnabled) {
      Navigator.of(context).pop(
        ChatMediaPreviewResult(
          file: widget.file,
          fileSizeBytes: widget.fileSizeBytes,
          compressed: !widget.isVideo,
        ),
      );
      return;
    }

    setState(() {
      _isCompressing = true;
      _progress = 0;
    });

    _progressSub?.unsubscribe();
    _progressSub = VideoCompressor.subscribeProgress((value) {
      if (!mounted) return;
      setState(() => _progress = value.clamp(0, 100));
    });

    final resultFile = await CompressService.compressFile(
      widget.file,
      config: VideoCompressConfig(level: _selectedLevel),
    );
    _progressSub?.unsubscribe();

    if (!mounted || !_isCompressing) return;

    final resultSize = await resultFile.length();
    if (!mounted) return;

    Navigator.of(context).pop(
      ChatMediaPreviewResult(
        file: resultFile,
        fileSizeBytes: resultSize,
        compressed: resultFile.path != widget.file.path,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estimatedBytes = (widget.fileSizeBytes * _selectedLevel.estimatedRatio).round();
    final savedPercent = ((1 - _selectedLevel.estimatedRatio) * 100).round();

    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 24.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      child: Column(
        mainAxisSize: .min,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            child: Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                DrawableText(
                  text: widget.isVideo ? 'فيديو' : 'صورة',
                  color: Colors.white,
                  size: 15.sp,
                  fontWeight: .bold,
                ),
                GestureDetector(
                  onTap: _handleCancel,
                  child: ImageMultiType(
                    url: Icons.close_rounded,
                    width: 22.r,
                    height: 22.r,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 280.h, minHeight: 160.h),
            child: widget.isVideo
                ? _buildVideoPreviewBox(context)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(12.r),
                    child: ImageMultiType(
                      url: widget.file,
                      fit: .contain,
                      width: double.infinity,
                    ),
                  ),
          ),
          if (widget.isVideo) ...[
            12.verticalSpace,
            _buildCompressionControls(
              context,
              estimatedBytes: estimatedBytes,
              savedPercent: savedPercent,
            ),
          ],
          if (_isCompressing) ...[
            12.verticalSpace,
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  Row(
                    mainAxisAlignment: .spaceBetween,
                    children: [
                      DrawableText(
                        text: 'جارٍ ضغط الفيديو...',
                        color: Colors.white70,
                        size: 12.sp,
                      ),
                      DrawableText(
                        text: '${_progress.toStringAsFixed(0)}%',
                        color: AppColorManager.mainColor,
                        size: 12.sp,
                        fontWeight: .bold,
                      ),
                    ],
                  ),
                  6.verticalSpace,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6.r),
                    child: LinearProgressIndicator(
                      value: _progress > 0 ? _progress / 100 : null,
                      minHeight: 6.h,
                      backgroundColor: Colors.white12,
                      color: AppColorManager.mainColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
          Padding(
            padding: EdgeInsets.all(16.r),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                    onPressed: _handleCancel,
                    child: DrawableText(
                      text: 'إلغاء',
                      color: Colors.white70,
                      size: 13.5.sp,
                      fontWeight: .w600,
                    ),
                  ),
                ),
                12.horizontalSpace,
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColorManager.mainColor,
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                    onPressed: _isCompressing ? null : _handleSend,
                    child: DrawableText(
                      text: 'إرسال',
                      color: Colors.white,
                      size: 13.5.sp,
                      fontWeight: .bold,
                      drawablePadding: 6.w,
                      drawableEnd: ImageMultiType(
                        url: Icons.send_rounded,
                        width: 16.r,
                        height: 16.r,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoPreviewBox(BuildContext context) {
    final durationStr = _formatDuration(_mediaInfo?.duration);
    final resStr = (_mediaInfo?.width != null && _mediaInfo?.height != null)
        ? '${_mediaInfo!.width}x${_mediaInfo!.height}'
        : '';

    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14.r),
      ),
      clipBehavior: .antiAlias,
      child: Stack(
        alignment: .center,
        children: [
          if (_thumbnailFile != null)
            ImageMultiType(
              url: _thumbnailFile!,
              width: double.infinity,
              height: 220.h,
              fit: .cover,
            )
          else
            SizedBox(
              height: 220.h,
              child: Center(
                child: Container(
                  width: 64.r,
                  height: 64.r,
                  decoration: BoxDecoration(
                    color: AppColorManager.mainColor.withValues(alpha: 0.2),
                    shape: .circle,
                  ),
                  alignment: .center,
                  child: ImageMultiType(
                    url: Icons.videocam_rounded,
                    width: 34.r,
                    height: 34.r,
                    color: AppColorManager.mainColor,
                  ),
                ),
              ),
            ),
          if (_thumbnailFile != null)
            Container(
              width: 52.r,
              height: 52.r,
              decoration: BoxDecoration(
                color: Colors.black54,
                shape: .circle,
                border: Border.all(color: Colors.white38),
              ),
              alignment: .center,
              child: ImageMultiType(
                url: Icons.videocam_rounded,
                width: 26.r,
                height: 26.r,
                color: Colors.white,
              ),
            ),
          Positioned(
            bottom: 8.h,
            left: 10.w,
            right: 10.w,
            child: Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                if (durationStr.isNotEmpty || resStr.isNotEmpty)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: DrawableText(
                      text: [durationStr, resStr].where((e) => e.isNotEmpty).join(' â€¢ '),
                      color: Colors.white,
                      size: 11.sp,
                      fontWeight: .w600,
                    ),
                  ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: DrawableText(
                    text: formatChatFileSize(widget.fileSizeBytes),
                    color: Colors.white,
                    size: 11.sp,
                    fontWeight: .w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompressionControls(
    BuildContext context, {
    required int estimatedBytes,
    required int savedPercent,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              DrawableText(
                text: 'ضغط الفيديو',
                color: Colors.white,
                size: 13.5.sp,
                fontWeight: .w600,
                drawablePadding: 8.w,
                drawableStart: ImageMultiType(
                  url: Icons.compress_rounded,
                  width: 18.r,
                  height: 18.r,
                  color: AppColorManager.mainColor,
                ),
              ),
              Switch.adaptive(
                value: _compressEnabled,
                activeTrackColor: AppColorManager.mainColor,
                onChanged: _isCompressing
                    ? null
                    : (val) => setState(() => _compressEnabled = val),
              ),
            ],
          ),
          if (_compressEnabled) ...[
            8.verticalSpace,
            DrawableText(
              text: 'جودة الضغط',
              color: Colors.white70,
              size: 11.5.sp,
            ),
            8.verticalSpace,
            Row(
              children: [
                _QualityChip(
                  label: 'منخفضة',
                  selected: _selectedLevel == .low,
                  onTap: _isCompressing ? null : () => setState(() => _selectedLevel = .low),
                ),
                6.horizontalSpace,
                _QualityChip(
                  label: 'متوسطة',
                  badge: 'موصى بها',
                  selected: _selectedLevel == .medium,
                  onTap: _isCompressing ? null : () => setState(() => _selectedLevel = .medium),
                ),
                6.horizontalSpace,
                _QualityChip(
                  label: 'عالية',
                  selected: _selectedLevel == .high,
                  onTap: _isCompressing ? null : () => setState(() => _selectedLevel = .high),
                ),
              ],
            ),
            10.verticalSpace,
            Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                DrawableText(
                  text: 'الحجم الأصلي: ${formatChatFileSize(widget.fileSizeBytes)}',
                  color: Colors.white54,
                  size: 11.sp,
                ),
                DrawableText(
                  text:
                      'الحجم المتوقع: ~${formatChatFileSize(estimatedBytes)} (توفير $savedPercent%)',
                  color: const Color(0xFF34D399),
                  size: 11.sp,
                  fontWeight: .w600,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QualityChip extends StatelessWidget {
  const _QualityChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 6.w),
          decoration: BoxDecoration(
            color: selected
                ? AppColorManager.mainColor.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(
              color: selected ? AppColorManager.mainColor : Colors.white12,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: .min,
            children: [
              DrawableText(
                text: label,
                color: selected ? Colors.white : Colors.white70,
                size: 11.sp,
                fontWeight: selected ? .bold : .w500,
                textAlign: .center,
                maxLines: 1,
              ),
              if (badge != null) ...[
                2.verticalSpace,
                DrawableText(
                  text: badge!,
                  color: AppColorManager.mainColor,
                  size: 9.sp,
                  fontWeight: .w600,
                  textAlign: .center,
                  maxLines: 1,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ChatImageViewerPage extends StatelessWidget {
  const ChatImageViewerPage({
    super.key,
    required this.imageUrl,
  });

  final String imageUrl;

  static void open(BuildContext context, String imageUrl) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatImageViewerPage(imageUrl: imageUrl),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: ImageMultiType(
            url: Icons.arrow_back_ios_new_rounded,
            width: 20.r,
            height: 20.r,
            color: Colors.white,
          ),
        ),
        title: DrawableText(
          text: 'عارض الصور',
          color: Colors.white,
          size: 16.sp,
          fontWeight: .w600,
        ),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.7,
          maxScale: 4.0,
          child: ImageMultiType(
            url: imageUrl,
            fit: .contain,
            width: double.infinity,
            height: double.infinity,
          ),
        ),
      ),
    );
  }
}

class ChatVideoPlayerPage {
  const ChatVideoPlayerPage._();

  static void open(BuildContext context, {required String videoUrl, String? title}) {
    LauncherHelper.openPage(videoUrl);
  }
}

class ChatVideoMessageCard extends StatelessWidget {
  const ChatVideoMessageCard({
    super.key,
    required this.videoUrl,
    required this.fileName,
    required this.fileSize,
    required this.isMe,
  });

  final String videoUrl;
  final String fileName;
  final num fileSize;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => ChatVideoPlayerPage.open(
        context,
        videoUrl: videoUrl,
        title: fileName,
      ),
      child: Container(
        width: 230.w,
        padding: EdgeInsets.all(10.r),
        child: Column(
          crossAxisAlignment: .start,
          mainAxisSize: .min,
          children: [
            Container(
              height: 125.h,
              width: double.infinity,
              decoration: BoxDecoration(
                color: isMe
                    ? Colors.black.withValues(alpha: 0.25)
                    : const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(12.r),
              ),
              alignment: .center,
              child: Column(
                mainAxisAlignment: .center,
                children: [
                  Container(
                    width: 48.r,
                    height: 48.r,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      shape: .circle,
                    ),
                    alignment: .center,
                    child: ImageMultiType(
                      url: Icons.play_arrow_rounded,
                      width: 30.r,
                      height: 30.r,
                      color: AppColorManager.mainColor,
                    ),
                  ),
                  8.verticalSpace,
                  DrawableText(
                    text: 'اضغط لتشغيل الفيديو',
                    color: Colors.white.withValues(alpha: 0.85),
                    size: 11.sp,
                    fontWeight: .w500,
                  ),
                ],
              ),
            ),
            8.verticalSpace,
            DrawableText(
              text: fileName,
              color: isMe ? Colors.white : const Color(0xFF1E293B),
              size: 12.5.sp,
              fontWeight: .w600,
              maxLines: 1,
            ),
            if (fileSize > 0) ...[
              2.verticalSpace,
              DrawableText(
                text: formatChatFileSize(fileSize),
                color: isMe ? Colors.white70 : const Color(0xFF64748B),
                size: 10.5.sp,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ChatFileMessageCard extends StatelessWidget {
  const ChatFileMessageCard({
    super.key,
    required this.fileName,
    required this.fileSize,
    required this.isMe,
    this.isDownloading = false,
  });

  final String fileName;
  final num fileSize;
  final bool isMe;
  final bool isDownloading;

  ({IconData icon, Color color}) _fileStyle() {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) {
      return (icon: Icons.picture_as_pdf_rounded, color: const Color(0xFFEF4444));
    }
    if (lower.endsWith('.doc') || lower.endsWith('.docx')) {
      return (icon: Icons.description_rounded, color: const Color(0xFF2563EB));
    }
    if (lower.endsWith('.xls') || lower.endsWith('.xlsx') || lower.endsWith('.csv')) {
      return (icon: Icons.table_chart_rounded, color: const Color(0xFF16A34A));
    }
    if (lower.endsWith('.zip') || lower.endsWith('.rar')) {
      return (icon: Icons.folder_zip_rounded, color: const Color(0xFFD97706));
    }
    return (icon: Icons.insert_drive_file_rounded, color: AppColorManager.mainColor);
  }

  @override
  Widget build(BuildContext context) {
    final style = _fileStyle();
    return Container(
      constraints: BoxConstraints(maxWidth: 245.w),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      child: Row(
        mainAxisSize: .min,
        children: [
          Container(
            width: 42.r,
            height: 42.r,
            decoration: BoxDecoration(
              color: isMe
                  ? Colors.white.withValues(alpha: 0.2)
                  : style.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10.r),
            ),
            alignment: .center,
            child: isDownloading
                ? SizedBox(
                    width: 20.r,
                    height: 20.r,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: isMe ? Colors.white : style.color,
                    ),
                  )
                : ImageMultiType(
                    url: style.icon,
                    width: 22.r,
                    height: 22.r,
                    color: isMe ? Colors.white : style.color,
                  ),
          ),
          10.horizontalSpace,
          Flexible(
            child: Column(
              crossAxisAlignment: .start,
              mainAxisSize: .min,
              children: [
                DrawableText(
                  text: fileName,
                  color: isMe ? Colors.white : const Color(0xFF1E293B),
                  size: 13.sp,
                  fontWeight: .w600,
                  maxLines: 2,
                ),
                3.verticalSpace,
                DrawableText(
                  text: fileSize > 0
                      ? '${formatChatFileSize(fileSize)} â€¢ ${'اضغط لفتح الملف'}'
                      : 'اضغط لفتح الملف',
                  color: isMe ? Colors.white70 : const Color(0xFF64748B),
                  size: 10.5.sp,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

