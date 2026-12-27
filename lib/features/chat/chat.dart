import 'dart:io';

import 'package:chat_lib/chat_lib.dart';
import 'package:collection/collection.dart';
import 'package:drawable_text/drawable_text.dart';
import 'package:file_picker/file_picker.dart' as fp;
import 'package:fitness_admin_chat/core/api_manager/api_service.dart';
import 'package:fitness_admin_chat/core/extensions/extensions.dart';
import 'package:fitness_admin_chat/features/chat/sound_record.dart';
import 'package:fitness_admin_chat/features/chat/util.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';

import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/helper/launcher_helper.dart';
import '../../core/strings/app_color_manager.dart';
import 'ui/widgets/chat_input_bar.dart';
import 'ui/widgets/chat_media_widgets.dart';
import 'ui/widgets/chat_pattern_background.dart';
import 'ui/widgets/message_actions_popup.dart';
import 'ui/widgets/quick_replies_sheet.dart';
import 'ui/widgets/reply_widgets.dart';
import 'ui/widgets/room_info_sheet.dart';
import 'group_session_bloc/group_session_rooms_cubit.dart';
import 'rooms_bloc/rooms_cubit.dart';
import 'ui/widgets/whatsapp_voice_message_widget.dart';
import '../../core/util/my_style.dart';
import '../../core/util/snack_bar_message.dart';
import '../../core/widgets/app_avatar.dart';
import '../../core/widgets/app_bar/app_bar_widget.dart';
import '../../services/files_service/uploade_cloudinary.dart';
import 'messages_bloc/messages_cubit.dart';
import 'my_room_object.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.room});

  final types.Room room;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final MyRoomObject myRoomObject;
  late final MessagesCubit _messagesCubit;
  late final int _messagesSessionId;
  final GlobalKey<ChatState> _chatKey = GlobalKey<ChatState>();
  types.Message? _replyingTo;
  bool _isMuted = false;

  bool get isGroup => widget.room.isGroup;

  String _resolveAuthorName(types.Message message) {
    final user = widget.room.users.firstWhereOrNull((u) => u.id == message.author.id);
    if (user != null && user.name.trim().isNotEmpty) return user.name.trim();
    if (message.author.id == '0') return 'الدعم الفني';
    return message.author.firstName ?? '';
  }

  void _scrollToMessage(String messageId) {
    if (messageId.isEmpty) return;
    final exists = _messagesCubit.state.result.any((m) => m.id == messageId);
    if (!exists) {
      NoteMessage.showErrorSnackBar(
        context: context,
        message: 'الرسالة الأصلية غير محملة حالياً',
      );
      return;
    }
    _chatKey.currentState?.scrollToMessage(
      messageId,
      withHighlight: true,
      highlightDuration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void initState() {
    final otherFcm = isGroup ? '' : ((widget.room.otherUser.metadata ?? {})['fcm']?.toString() ?? '');
    final otherFcmWeb = isGroup ? '' : ((widget.room.otherUser.metadata ?? {})['fcmWeb']?.toString() ?? '');

    myRoomObject = MyRoomObject(
      roomId: widget.room.id,
      fcmToken: otherFcm,
      fcmTokenWeb: otherFcmWeb,
    );

    _messagesCubit = context.read<MessagesCubit>();
    _messagesSessionId = _messagesCubit.getChatRoomMessage(widget.room);
    if (isGroup) {
      context.read<GroupSessionRoomsCubit>().markGroupRoomAsRead(widget.room);
    } else if (!widget.room.isSupport) {
      context.read<RoomsCubit>().markMonitoredRoomAsRead(widget.room);
    }
    FirebaseChatCore.instance.isRoomMuted(widget.room.id).then((val) {
      if (mounted) setState(() => _isMuted = val);
    });
    super.initState();
  }

  @override
  void dispose() {
    _messagesCubit.cancelStream(sessionId: _messagesSessionId);
    super.dispose();
  }

  bool _isAttachmentUploading = false;

  void _handleFileSelection() async {
    final result = await fp.FilePicker.pickFile(type: fp.FileType.any);

    if (result != null) {
      _setAttachmentUploading(true);
      final name = result.name;
      final fileSize = (await result.length()) ?? 0;

      try {
        final mimeType = lookupMimeType(name);
        String uri = '';
        if (kIsWeb) {
          final bytes = await result.readAsBytes();
          uri = await CloudinaryUploader.uploadBytes(
            bytes,
            fileName: name,
            mimeType: mimeType,
          );
        } else if (result.path != null) {
          uri = await FirebaseChatCore.instance.uploadFile(
            result.path!,
            mimeType: mimeType,
            customArgs: {'compress': false},
          );
        }

        if (uri.isNotEmpty) {
          final message = types.PartialFile(
            mimeType: mimeType,
            name: name,
            size: fileSize,
            uri: uri,
          );

          FirebaseChatCore.instance.sendMessage(message, widget.room.id);
        }
      } finally {
        _setAttachmentUploading(false);
      }
    }
  }

  Future<void> _handleVideoSelection() async {
    final result = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (result == null || !mounted) return;

    final file = File(result.path);
    final fileSize = await file.length();
    if (!mounted) return;

    final previewResult = await ChatMediaPreviewDialog.show(
      context,
      file: file,
      isVideo: true,
      fileSizeBytes: fileSize,
    );
    if (previewResult == null || !mounted) return;

    _setAttachmentUploading(true);
    try {
      final uploadFile = previewResult.file;
      final uploadedSize = await uploadFile.length();
      final mimeType = lookupMimeType(uploadFile.path) ?? 'video/mp4';
      final uri = await FirebaseChatCore.instance.uploadFile(
        uploadFile.path,
        mimeType: mimeType,
        customArgs: {'compress': previewResult.compressed},
      );

      final message = types.PartialVideo(
        name: uploadFile.path.split(Platform.pathSeparator).last,
        size: uploadedSize,
        uri: uri,
      );

      await FirebaseChatCore.instance.sendMessage(message, widget.room.id);
    } finally {
      _setAttachmentUploading(false);
    }
  }

  void _handleImageSelection({ImageSource source = ImageSource.gallery}) async {
    final result = await ImagePicker().pickImage(
      imageQuality: 75,
      maxWidth: 1440,
      source: source,
    );

    if (result != null && mounted) {
      final file = File(result.path);
      final bytes = await result.readAsBytes();
      final size = bytes.length;
      if (!mounted) return;

      final previewResult = await ChatMediaPreviewDialog.show(
        context,
        file: file,
        isVideo: false,
        fileSizeBytes: size,
      );
      if (previewResult == null || !mounted) return;

      _setAttachmentUploading(true);
      final image = await decodeImageFromList(bytes);
      final name = result.name;

      try {
        final uri = await FirebaseChatCore.instance.uploadFile(
          previewResult.file.path,
          mimeType: 'image/jpeg',
          customArgs: {'compress': true, 'compressionQuality': 75},
        );

        final message = types.PartialImage(
          height: image.height.toDouble(),
          name: name,
          size: size,
          uri: uri,
          width: image.width.toDouble(),
        );

        FirebaseChatCore.instance.sendMessage(message, widget.room.id);
      } finally {
        _setAttachmentUploading(false);
      }
    }
  }

  void _handleMessageTap(BuildContext _, types.Message message) async {
    if (message is types.TextMessage) {
      final url = message.text;
      if (url.startsWith('http')) {
        LauncherHelper.openPage(url);
      }
    }

    if (message is types.ImageMessage) {
      ChatImageViewerPage.open(context, message.uri);
      return;
    }
    if (message is types.VideoMessage) {
      ChatVideoPlayerPage.open(
        context,
        videoUrl: message.uri,
        title: message.name,
      );
      return;
    }

    if (message is types.FileMessage) {
      if (kIsWeb || message.uri.startsWith('http')) {
        LauncherHelper.openPage(message.uri);
        return;
      }

      var localPath = message.uri;
      await OpenFilex.open(localPath);
    }
  }

  void _handleSendPressed(types.PartialText message) {
    final replyTarget = _replyingTo;
    final metadata = <String, dynamic>{
      ...?message.metadata,
      if (replyTarget != null)
        'replyTo': buildReplyMetadata(
          replyTarget,
          fallbackAuthorName: _resolveAuthorName(replyTarget),
        ),
    };
    final finalMessage = replyTarget != null
        ? types.PartialText(
            text: message.text,
            metadata: metadata,
            previewData: message.previewData,
            repliedMessage: message.repliedMessage,
          )
        : message;

    if (replyTarget != null) {
      setState(() => _replyingTo = null);
    }

    if (myRoomObject.needToSendNotification && myRoomObject.fcmToken.isNotEmpty) {
      sendNotificationMessage(
        myRoomObject,
        ChatNotification(body: finalMessage.text, title: 'رسالة جديدة'),
      ).then((value) {
        if (value) {
          myRoomObject.needToSendNotification = false;
        }
      });
    }

    FirebaseChatCore.instance.sendMessage(finalMessage, widget.room.id);
  }

  void _setAttachmentUploading(bool uploading) {
    setState(() {
      _isAttachmentUploading = uploading;
    });
  }

  void _handleAtachmentPressed() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF4F5F9),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 20.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42.w,
                    height: 4.h,
                    margin: EdgeInsets.only(bottom: 16.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 38.r,
                        height: 38.r,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        alignment: Alignment.center,
                        child: ImageMultiType(
                          url: Icons.attach_file_rounded,
                          width: 21.r,
                          height: 21.r,
                          color: AppColorManager.mainColor,
                        ),
                      ),
                      10.horizontalSpace,
                      DrawableText(
                        text: 'اختر نوع المرفق للإرسال',
                        size: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1E1B4B),
                      ),
                    ],
                  ),
                  14.verticalSpace,
                  _buildAttachmentOptionCard(
                    icon: Icons.image_rounded,
                    title: 'اختر صورة',
                    subtitle: 'إرسال صورة من المعرض',
                    color: const Color(0xFF6340D6),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _handleImageSelection();
                    },
                  ),
                  10.verticalSpace,
                  _buildAttachmentOptionCard(
                    icon: Icons.insert_drive_file_rounded,
                    title: 'اختر ملف',
                    subtitle: 'PDF أو مستند أو أي ملف',
                    color: const Color(0xFF2563EB),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _handleFileSelection();
                    },
                  ),
                  10.verticalSpace,
                  _buildAttachmentOptionCard(
                    icon: Icons.mic_rounded,
                    title: 'رسالة صوتية',
                    subtitle: 'تسجيل وإرسال مقطع صوتي',
                    color: const Color(0xFF059669),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      NoteMessage.showMyDialog(
                        context,
                        child: Container(
                          padding: EdgeInsets.all(20.0).r,
                          child: AudioRecorderWidget(
                            onSendAudio: (p0) {
                              if (p0 == null) return;
                              _handleSendAudioMessage(p0, Duration.zero);
                              Navigator.pop(context);
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
    );
  }

  Widget _buildAttachmentOptionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14.r),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              Container(
                width: 40.r,
                height: 40.r,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                alignment: Alignment.center,
                child: ImageMultiType(
                  url: icon,
                  width: 21.r,
                  height: 21.r,
                  color: color,
                ),
              ),
              12.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DrawableText(
                      text: title,
                      size: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E293B),
                    ),
                    DrawableText(
                      text: subtitle,
                      size: 11.5.sp,
                      color: const Color(0xFF64748B),
                    ),
                  ],
                ),
              ),
              ImageMultiType(
                url: Icons.chevron_right_rounded,
                width: 20.r,
                height: 20.r,
                color: const Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleSendAudioMessage(File audio, Duration duration) async {
    _setAttachmentUploading(true);
    try {
      final name = '${DateTime.now().millisecondsSinceEpoch}.aac';
      final uri = await FirebaseChatCore.instance.uploadFile(
        audio.path,
        mimeType: 'audio/aac',
      );

      final message = types.PartialAudio(
        size: audio.lengthSync(),
        uri: uri,
        duration: duration,
        name: name,
      );

      await FirebaseChatCore.instance.sendMessage(message, widget.room.id);
      try {
        audio.delete();
      } catch (e) {
        loggerObject.e('delete audio file $e');
      }
    } finally {
      _setAttachmentUploading(false);
    }
  }

  void _showMessageMenuAt(BuildContext context, types.Message message, Offset anchor) {
    final isReadOnly = isGroup || !widget.room.isSupport;
    final me = isReadOnly
        ? message.author.id == widget.room.users.firstOrNull?.id
        : message.author.id == '0';

    final items = <MessageActionItem>[
      if (!isReadOnly)
        MessageActionItem(
          label: 'رد على الرسالة',
          icon: Icons.reply_rounded,
          onTap: () => setState(() => _replyingTo = message),
        ),
      if (message is types.TextMessage)
        MessageActionItem(
          label: 'نسخ النص',
          icon: Icons.copy_rounded,
          onTap: () {
            Clipboard.setData(ClipboardData(text: message.text));
            NoteMessage.showSuccessSnackBar(
              context: context,
              message: 'تم نسخ النص',
            );
          },
        ),
      MessageActionItem(
        label: 'حذف الرسالة',
        icon: Icons.delete_rounded,
        isDestructive: true,
        onTap: () => context.read<MessagesCubit>().deleteMessage(message.id),
      ),
    ];

    showMessageActionsPopup(
      context: context,
      anchorPosition: anchor,
      items: items,
      alignEnd: me,
    );
  }

  @override
  Widget build(BuildContext context) {
    final titleText = isGroup
        ? (widget.room.name?.isNotEmpty == true ? widget.room.name! : 'مجموعة المدرب #${widget.room.id}')
        : widget.room.otherUser.name;

    final imageUrl = isGroup ? widget.room.imageUrl : widget.room.otherUser.imageUrl;

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final incomingBubbleColor = theme.cardColor;
    final incomingTextColor = colors.onSurface;
    final inputBgColor = theme.cardColor;
    final inputFillColor = colors.surfaceContainerHighest;
    final isReadOnly = !isGroup && !widget.room.isSupport;
    final isSpectator = !isGroup && !widget.room.isSupport;

    return Scaffold(
      appBar: AppBarWidget(
        actions: [
          SizedBox(
            width: isReadOnly ? .85.sw : .72.sw,
            child: ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 6.w),
              onTap: () => RoomInfoSheet.show(
                context,
                room: widget.room,
                initialMuted: _isMuted,
                onMuteChanged: (muted) {
                  if (mounted) setState(() => _isMuted = muted);
                },
                onLeaveGroup: () {
                  if (mounted) Navigator.of(context).pop();
                },
              ),
              leading: AppAvatar(
                name: titleText,
                imageUrl: imageUrl,
                size: 40.0.r,
                radius: 12,
              ),
              title: DrawableText(
                text: titleText,
                color: Colors.white,
                fontWeight: FontWeight.bold,
                maxLines: 1,
                drawablePadding: 4.w,
                drawableEnd: _isMuted
                    ? ImageMultiType(
                        url: Icons.notifications_off_outlined,
                        color: Colors.white70,
                        width: 15.r,
                        height: 15.r,
                      )
                    : null,
              ),
              subtitle: DrawableText(
                text: isGroup
                    ? '${widget.room.users.length} أعضاء • اضغط للتفاصيل وتغيير الصورة'
                    : 'اضغط لعرض معلومات المستخدم',
                color: Colors.white70,
                size: 10.5.sp,
                maxLines: 1,
              ),
            ),
          ),
          if (!isReadOnly)
            Padding(
              padding: EdgeInsetsDirectional.only(end: 10.w),
              child: Center(
                child: Material(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'الردود الجاهزة',
                    onPressed: () {
                      QuickRepliesSheet.show(
                        context,
                        onSelect: (text) => _handleSendPressed(types.PartialText(text: text)),
                      );
                    },
                    icon: ImageMultiType(
                      url: Icons.bolt_rounded,
                      width: 22.r,
                      height: 22.r,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (isReadOnly)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
              color: AppColorManager.ampere.withValues(alpha: 0.18),
              child: DrawableText(
                text: isGroup
                    ? 'وضع المراقبة — لا يمكنك إرسال رسائل في المجموعات'
                    : 'وضع المراقبة — هذه المحادثة للقراءة فقط ولا يمكنك الإرسال فيها',
                size: 12.sp,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF7A5200),
                textAlign: TextAlign.center,
                drawablePadding: 6.w,
                drawableStart: ImageMultiType(
                  url: Icons.visibility_outlined,
                  width: 16.r,
                  height: 16.r,
                  color: const Color(0xFF7A5200),
                ),
              ),
            ),
          Expanded(
            child: BlocBuilder<MessagesCubit, MessagesInitial>(
        builder: (context, state) {
          if (state.loading) {
            return MyStyle.loadingWidget();
          }
          return ChatPatternBackground(
            child: Stack(
              children: [
                Chat(
                  key: _chatKey,
                  isAttachmentUploading: _isAttachmentUploading,
            messages: state.result,
            showUserAvatars: true,
            showUserNames: true,
            avatarBuilder: (user) {
              return Padding(
                padding: EdgeInsetsDirectional.only(end: 8.w),
                child: AppAvatar(
                  name: user.name,
                  imageUrl: user.imageUrl,
                  size: 28.0.r,
                  radius: 9,
                ),
              );
            },
            imageMessageBuilder: (imageMessage, {required messageWidth}) {
              final me = isSpectator
                  ? imageMessage.author.id == widget.room.users.firstOrNull?.id
                  : imageMessage.author.id == '0';
              final timeText = DateTime.fromMillisecondsSinceEpoch(imageMessage.createdAt ?? 0).fixTimeZone.formatTime;
              final radius = BorderRadius.only(
                topLeft: Radius.circular(16.0.r),
                topRight: Radius.circular(16.0.r),
                bottomLeft: Radius.circular(me ? 16.0.r : 4.0.r),
                bottomRight: Radius.circular(me ? 4.0.r : 16.0.r),
              );

              return Container(
                constraints: BoxConstraints(
                  maxWidth: 260.w,
                  maxHeight: 320.h,
                ),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      ImageMultiType(
                        url: imageMessage.uri,
                        fit: BoxFit.cover,
                        width: 260.w,
                        height: 280.h,
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.65),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                                child: DrawableText(
                                  size: 9.5.sp,
                                  text: timeText,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            bubbleBuilder: (child, {required message, required nextMessageInGroup}) {
              final isImage = message.type == types.MessageType.image;
              if (isImage) {
                return SwipeToReplyWidget(
                  enabled: !isReadOnly,
                  onReply: () => setState(() => _replyingTo = message),
                  onLongPressStart: (details) =>
                      _showMessageMenuAt(context, message, details.globalPosition),
                  child: child,
                );
              }

              final me = isSpectator
                  ? message.author.id == widget.room.users.firstOrNull?.id
                  : message.author.id == '0';

              final radius = BorderRadius.only(
                topLeft: Radius.circular(16.0.r),
                topRight: Radius.circular(16.0.r),
                bottomLeft: Radius.circular(me ? 16.0.r : 4.0.r),
                bottomRight: Radius.circular(me ? 4.0.r : 16.0.r),
              );
              final timeText = DateTime.fromMillisecondsSinceEpoch(message.createdAt ?? 0).fixTimeZone.formatTime;

              final replyRaw = message.metadata?['replyTo'];
              final replyData = replyRaw is Map
                  ? Map<String, dynamic>.from(replyRaw)
                  : null;

              return SwipeToReplyWidget(
                enabled: !isReadOnly,
                onReply: () => setState(() => _replyingTo = message),
                onLongPressStart: (details) =>
                    _showMessageMenuAt(context, message, details.globalPosition),
                  child: Container(
                    decoration: BoxDecoration(
                      color: me ? AppColorManager.mainColor : incomingBubbleColor,
                      borderRadius: radius,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (replyData != null)
                          ReplyQuoteBubble(
                            replyData: replyData,
                            isMe: me,
                            onTap: () => _scrollToMessage(replyData['id']?.toString() ?? ''),
                          ),
                        child,
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: 12.w,
                            end: 12.w,
                            bottom: 6.h,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (message.metadata?['isEdited'] == true) ...[
                                DrawableText(
                                  size: 8.5.sp,
                                  text: '(معدلة) ',
                                  color: me ? Colors.white.withValues(alpha: 0.7) : const Color(0xFF94A3B8),
                                ),
                              ],
                              DrawableText(
                                size: 9.5.sp,
                                text: timeText,
                                color: me ? Colors.white.withValues(alpha: 0.72) : const Color(0xFF94A3B8),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              );
            },
            customDateHeaderText: (p0) {
              return p0.year == DateTime.now().year
                  ? p0.fixTimeZone.formatDateMonthName
                  : '(${p0.year}) ${p0.fixTimeZone.formatDateMonthName}';
            },
            onAttachmentPressed: _handleAtachmentPressed,
            onMessageTap: _handleMessageTap,
            customMessageBuilder: (p0, {required messageWidth}) {
              final text = p0.metadata?['text']?.toString() ?? '';
              final start = DateTime.tryParse(p0.metadata?['start']?.toString() ?? '');
              final end = DateTime.tryParse(p0.metadata?['end']?.toString() ?? '');

              return ListTile(
                horizontalTitleGap: 10.0.w,
                title: DrawableText(
                  matchParent: true,
                  text: text,
                  color: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 10.0).r,
                  fontWeight: FontWeight.bold,
                ),
                leading: ImageMultiType(
                  url: Icons.notifications,
                  width: 25.0.r,
                  color: AppColorManager.whit,
                ),
                subtitle: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: AppColorManager.whit.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12.0.r),
                      ),
                      padding: const EdgeInsets.all(7.0).r,
                      child: DrawableText(
                        text: 'من: ${start?.fixTimeZone.formatDateTime}',
                        fontWeight: FontWeight.bold,
                        textAlign: TextAlign.center,
                        size: 14.0.sp,
                        color: AppColorManager.whit,
                      ),
                    ),
                    10.0.verticalSpace,
                    Container(
                      decoration: BoxDecoration(
                        color: AppColorManager.whit.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12.0.r),
                      ),
                      padding: const EdgeInsets.all(7.0).r,
                      child: DrawableText(
                        text: 'إلى: ${end?.fixTimeZone.formatDateTime}',
                        fontWeight: FontWeight.bold,
                        textAlign: TextAlign.center,
                        size: 14.0.sp,
                        color: AppColorManager.whit,
                      ),
                    ),
                  ],
                ),
              );
            },
            onSendPressed: _handleSendPressed,
            theme: DefaultChatTheme(
              backgroundColor: Colors.transparent,
              primaryColor: AppColorManager.mainColor,
              secondaryColor: incomingBubbleColor,
              messageBorderRadius: 16,
              messageInsetsHorizontal: 14,
              messageInsetsVertical: 8,
              messageMaxWidth: 300,
              userAvatarImageBackgroundColor: const Color(0xFFECEFF1),
              userNameTextStyle: TextStyle(
                fontSize: 12.0.sp,
                fontWeight: FontWeight.w700,
                color: colors.primary,
                height: 1.3,
              ),
              dateDividerMargin: const EdgeInsets.symmetric(vertical: 14),
              dateDividerTextStyle: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 11.0.sp,
                fontWeight: FontWeight.w600,
              ),
              sentMessageBodyTextStyle: TextStyle(
                color: Colors.white,
                fontSize: 14.0.sp,
                fontWeight: FontWeight.w500,
                height: 1.45,
              ),
              receivedMessageBodyTextStyle: TextStyle(
                color: incomingTextColor,
                fontSize: 14.0.sp,
                fontWeight: FontWeight.w500,
                height: 1.45,
              ),
              inputBackgroundColor: inputBgColor,
              inputBorderRadius: BorderRadius.zero,
              inputMargin: EdgeInsets.zero,
              inputPadding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
              inputTextCursorColor: AppColorManager.mainColor,
              inputTextColor: incomingTextColor,
              inputTextStyle: TextStyle(
                color: incomingTextColor,
                fontSize: 14.0.sp,
                height: 1.4,
              ),
              inputTextDecoration: InputDecoration(
                hintText: 'اكتب رسالتك...',
                hintStyle: TextStyle(
                  color: const Color(0xFF94A3B8),
                  fontSize: 13.5.sp,
                ),
                fillColor: inputFillColor,
                filled: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24.0.r),
                  borderSide: BorderSide.none,
                ),
              ),
              attachmentButtonIcon: Container(
                width: 38.r,
                height: 38.r,
                decoration: const BoxDecoration(
                  color: Color(0xFFF1F5F9),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: ImageMultiType(
                  url: Icons.add_rounded,
                  color: AppColorManager.mainColor,
                  width: 22.r,
                  height: 22.r,
                ),
              ),
              sendButtonIcon: Container(
                width: 40.r,
                height: 40.r,
                decoration: BoxDecoration(
                  color: AppColorManager.mainColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColorManager.mainColor.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: ImageMultiType(
                  url: Icons.send_rounded,
                  color: Colors.white,
                  width: 19.r,
                  height: 19.r,
                ),
              ),
            ),
            audioMessageBuilder: (p0, {required messageWidth}) {
              final currentUserId = isSpectator
                  ? (widget.room.users.firstOrNull?.id ?? '0')
                  : '0';
              return WhatsappVoiceMessageWidget(
                audioUrl: p0.uri,
                userAvatar: p0.author.imageUrl,
                isSender: p0.author.id == currentUserId,
                initialDuration: p0.duration,
              );
            },
            emptyState: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 64.0.r,
                    color: Colors.grey[350],
                  ),
                  16.0.verticalSpace,
                  DrawableText(
                    text: 'لا توجد رسائل في هذه الغرفة حالياً',
                    color: Colors.grey,
                    size: 15.0.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ],
              ),
            ),
            customBottomWidget: isReadOnly
                ? const SizedBox()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_replyingTo != null)
                        ReplyPreviewBar(
                          message: _replyingTo!,
                          fallbackAuthorName: _resolveAuthorName(_replyingTo!),
                          onCancel: () => setState(() => _replyingTo = null),
                        ),
                      ChatInputBar(
                        onSendPressed: _handleSendPressed,
                        onSendAudio: _handleSendAudioMessage,
                        onAttachmentPressed: () => showModalBottomSheet<void>(
                          context: context,
                          backgroundColor: Colors.transparent,
                          builder: (_) => ChatAttachmentSheet(
                            onCameraTap: () {
                              Navigator.pop(context);
                              _handleImageSelection(source: ImageSource.camera);
                            },
                            onGalleryTap: () {
                              Navigator.pop(context);
                              _handleImageSelection(source: ImageSource.gallery);
                            },
                            onVideoTap: () {
                              Navigator.pop(context);
                              _handleVideoSelection();
                            },
                            onDocumentTap: () {
                              Navigator.pop(context);
                              _handleFileSelection();
                            },
                          ),
                        ),
                        isAttachmentUploading: _isAttachmentUploading,
                        canSendMedia: true,
                      ),
                    ],
                  ),
            user: isSpectator
                ? (widget.room.users.firstOrNull ?? const types.User(id: '0'))
                : const types.User(id: '0'),
              ),
            ],
          ),
          );
        },
            ),
          ),
        ],
      ),
    );
  }
}
