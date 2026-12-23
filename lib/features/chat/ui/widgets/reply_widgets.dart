import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/strings/app_color_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';

Map<String, dynamic> buildReplyMetadata(
  types.Message message, {
  String? fallbackAuthorName,
}) {
  String preview;
  if (message is types.TextMessage) {
    preview = message.text.trim();
    if (preview.length > 100) {
      preview = '${preview.substring(0, 100)}...';
    }
  } else if (message is types.ImageMessage) {
    preview = 'صورة';
  } else if (message is types.AudioMessage) {
    preview = 'رسالة صوتية';
  } else if (message is types.VideoMessage) {
    preview = 'فيديو';
  } else if (message is types.FileMessage) {
    preview = message.name;
  } else {
    preview = 'رسالة';
  }

  final rawName = '${message.author.firstName ?? ''} ${message.author.lastName ?? ''}'.trim();
  final authorName = rawName.isNotEmpty ? rawName : (fallbackAuthorName ?? '');

  return {
    'id': message.id,
    'authorId': message.author.id,
    'authorName': authorName,
    'type': message.type.name,
    'text': preview,
  };
}

class ReplyQuoteBubble extends StatelessWidget {
  const ReplyQuoteBubble({
    super.key,
    required this.replyData,
    required this.isMe,
    required this.onTap,
  });

  final Map<String, dynamic> replyData;
  final bool isMe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final authorName = replyData['authorName']?.toString().trim() ?? '';
    final text = replyData['text']?.toString().trim() ?? '';
    final type = replyData['type']?.toString() ?? 'text';

    IconData? icon;
    if (type == 'image') icon = Icons.image_outlined;
    if (type == 'audio') icon = Icons.mic_none_rounded;
    if (type == 'video') icon = Icons.videocam_outlined;
    if (type == 'file') icon = Icons.insert_drive_file_outlined;

    final barColor = isMe ? Colors.white.withValues(alpha: 0.9) : AppColorManager.mainColor;
    final bgColor = isMe
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0xFF6340D6).withValues(alpha: 0.07);
    final nameColor = isMe ? Colors.white : const Color(0xFF5336B3);
    final textColor = isMe ? Colors.white.withValues(alpha: 0.88) : const Color(0xFF475569);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: EdgeInsets.fromLTRB(8.w, 8.h, 8.w, 2.h),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8.r),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3.5.w, color: barColor),
              Flexible(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 6.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (authorName.isNotEmpty)
                        DrawableText(
                          text: authorName,
                          size: 11.sp,
                          fontWeight: FontWeight.bold,
                          color: nameColor,
                          maxLines: 1,
                        ),
                      DrawableText(
                        text: text.isEmpty ? 'رسالة' : text,
                        size: 11.5.sp,
                        color: textColor,
                        maxLines: 2,
                        drawablePadding: 4.w,
                        drawableStart: icon != null
                            ? ImageMultiType(
                                url: icon,
                                width: 13.r,
                                height: 13.r,
                                color: textColor,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReplyPreviewBar extends StatelessWidget {
  const ReplyPreviewBar({
    super.key,
    required this.message,
    required this.onCancel,
    this.fallbackAuthorName,
  });

  final types.Message message;
  final VoidCallback onCancel;
  final String? fallbackAuthorName;

  @override
  Widget build(BuildContext context) {
    final data = buildReplyMetadata(message, fallbackAuthorName: fallbackAuthorName);
    final authorName = data['authorName']?.toString().trim() ?? '';
    final preview = data['text']?.toString().trim() ?? '';

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: BorderDirectional(
          start: BorderSide(color: AppColorManager.mainColor, width: 3.5.w),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          ImageMultiType(
            url: Icons.reply_rounded,
            width: 18.r,
            height: 18.r,
            color: AppColorManager.mainColor,
          ),
          8.horizontalSpace,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DrawableText(
                  text: authorName.isNotEmpty ? 'رد على $authorName' : 'رد على الرسالة',
                  size: 11.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColorManager.mainColor,
                  maxLines: 1,
                ),
                DrawableText(
                  text: preview,
                  size: 12.sp,
                  color: const Color(0xFF475569),
                  maxLines: 1,
                ),
              ],
            ),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: 28.r, height: 28.r),
            tooltip: 'إلغاء الرد',
            onPressed: onCancel,
            icon: ImageMultiType(
              url: Icons.close_rounded,
              width: 18.r,
              height: 18.r,
              color: Colors.grey[600]!,
            ),
          ),
        ],
      ),
    );
  }
}
