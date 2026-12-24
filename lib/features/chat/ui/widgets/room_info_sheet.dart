import 'package:chat_lib/chat_lib.dart';
import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/extensions/extensions.dart';
import 'package:fitness_admin_chat/core/strings/app_color_manager.dart';
import 'package:fitness_admin_chat/core/util/snack_bar_message.dart';
import 'package:fitness_admin_chat/core/widgets/app_avatar.dart';
import 'package:fitness_admin_chat/features/chat/group_session_bloc/group_session_rooms_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';
import 'package:image_picker/image_picker.dart';

class RoomInfoSheet extends StatefulWidget {
  const RoomInfoSheet({
    super.key,
    required this.room,
    this.initialMuted = false,
    this.onMuteChanged,
    this.onLeaveGroup,
  });

  final types.Room room;
  final bool initialMuted;
  final ValueChanged<bool>? onMuteChanged;
  final VoidCallback? onLeaveGroup;

  static Future<void> show(
    BuildContext context, {
    required types.Room room,
    bool initialMuted = false,
    ValueChanged<bool>? onMuteChanged,
    VoidCallback? onLeaveGroup,
  }) {
    final groupCubit = context.read<GroupSessionRoomsCubit>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: groupCubit,
        child: RoomInfoSheet(
          room: room,
          initialMuted: initialMuted,
          onMuteChanged: onMuteChanged,
          onLeaveGroup: onLeaveGroup,
        ),
      ),
    );
  }

  @override
  State<RoomInfoSheet> createState() => _RoomInfoSheetState();
}

class _RoomInfoSheetState extends State<RoomInfoSheet> {
  String? _overrideImageUrl;
  bool _isUploadingImage = false;
  late bool _isMuted;

  types.Room get room => widget.room;

  @override
  void initState() {
    super.initState();
    _isMuted = widget.initialMuted;
    FirebaseChatCore.instance.isRoomMuted(room.id).then((val) {
      if (mounted) setState(() => _isMuted = val);
    });
  }

  Future<void> _toggleRoomMute() async {
    final muted = await FirebaseChatCore.instance.toggleRoomMute(room.id);
    if (!mounted) return;
    setState(() => _isMuted = muted);
    widget.onMuteChanged?.call(muted);
    NoteMessage.showSuccessSnackBar(
      context: context,
      message: muted ? 'تم كتم إشعارات المحادثة' : 'تم إلغاء كتم إشعارات المحادثة',
    );
  }

  Future<void> _confirmLeaveGroup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
        title: DrawableText(
          text: 'مغادرة المجموعة',
          size: 16.sp,
          fontWeight: FontWeight.bold,
        ),
        content: DrawableText(
          text: 'هل أنت متأكد من مغادرة هذه المجموعة؟',
          size: 13.5.sp,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: DrawableText(
              text: 'إلغاء',
              color: Colors.grey[700]!,
              size: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: DrawableText(
              text: 'مغادرة',
              color: AppColorManager.red,
              size: 13.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await FirebaseChatCore.instance.leaveGroup(room.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    NoteMessage.showSuccessSnackBar(
      context: context,
      message: 'تمت مغادرة المجموعة بنجاح',
    );
    widget.onLeaveGroup?.call();
  }

  Future<void> _pickAndUploadGroupImage() async {
    if (_isUploadingImage) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1080,
    );
    if (picked == null || !mounted) return;

    setState(() => _isUploadingImage = true);
    try {
      final url = await context.read<GroupSessionRoomsCubit>().updateGroupImage(
            room,
            picked.path,
          );
      if (!mounted) return;
      if (url != null && url.isNotEmpty) {
        setState(() => _overrideImageUrl = url);
        NoteMessage.showSuccessSnackBar(
          context: context,
          message: 'تم تحديث صورة المجموعة بنجاح',
        );
      } else {
        NoteMessage.showErrorSnackBar(
          context: context,
          message: 'تعذّر رفع صورة المجموعة، حاول مرة أخرى',
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Future<void> _toggleMuteMember(
    BuildContext context, {
    required String userId,
    required String userName,
    required bool currentlyMuted,
  }) async {
    final cubit = context.read<GroupSessionRoomsCubit>();
    await cubit.muteMember(room.id, userId, !currentlyMuted);
    if (!context.mounted) return;
    NoteMessage.showSuccessSnackBar(
      context: context,
      message: currentlyMuted
          ? 'تم إلغاء كتم $userName'
          : 'تم كتم $userName في المجموعة',
    );
  }

  Future<void> _confirmRemoveMember(
    BuildContext context, {
    required String userId,
    required String userName,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
          title: DrawableText(
            text: 'طرد عضو من المجموعة',
            size: 16.sp,
            fontWeight: FontWeight.bold,
          ),
          content: DrawableText(
            text: 'هل أنت متأكد من إزالة "$userName" من هذه المجموعة؟',
            size: 13.5.sp,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: DrawableText(
                text: 'إلغاء',
                color: Colors.grey[700]!,
                size: 13.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: DrawableText(
                text: 'طرد',
                color: AppColorManager.red,
                size: 13.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
    );
    if (confirmed != true || !context.mounted) return;

    await context.read<GroupSessionRoomsCubit>().removeMember(room.id, userId);
    if (!context.mounted) return;
    NoteMessage.showSuccessSnackBar(
      context: context,
      message: 'تمت إزالة $userName من المجموعة',
    );
  }

  void _copyValue(BuildContext context, String value, String label) {
    if (value.isEmpty) return;
    Clipboard.setData(ClipboardData(text: value));
    NoteMessage.showSuccessSnackBar(
      context: context,
      message: 'تم نسخ $label',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGroup = room.isGroup;
    final isSpectator = !isGroup && !room.isSupport;
    final currentUserId = FirebaseChatCore.instance.currentUserId;

    return Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF4F5F9),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 20.h),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: 0.84.sh),
              child: SingleChildScrollView(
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
                    if (isGroup)
                      StreamBuilder<List<Map<String, dynamic>>>(
                        stream: FirebaseChatCore.instance.getGroupMembersStream(room.id),
                        builder: (context, snapshot) {
                          final membersMap = <String, Map<String, dynamic>>{
                            for (final m in snapshot.data ?? const [])
                              if (m['id'] != null) m['id'].toString(): m,
                          };

                          final isChatAdmin = currentUserId == '0';
                          final isGroupAdmin =
                              room.metadata?['adminId']?.toString() == currentUserId ||
                              membersMap[currentUserId]?['role'] == 'admin';
                          final canEditGroupImage = isChatAdmin || isGroupAdmin;

                          final visibleUsers = snapshot.hasData
                              ? room.users.where((u) => membersMap.containsKey(u.id)).toList()
                              : room.users;

                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildHeader(
                                title: room.name?.isNotEmpty == true
                                    ? room.name!
                                    : 'مجموعة #${room.id}',
                                subtitle: '${visibleUsers.length} عضو',
                                imageUrl: _overrideImageUrl ?? room.imageUrl ?? '',
                                canEditImage: canEditGroupImage,
                              ),
                              14.verticalSpace,
                              _buildCopyTile(
                                context,
                                icon: Icons.tag_rounded,
                                label: 'معرّف المجموعة (Room ID)',
                                value: room.id,
                              ),
                              14.verticalSpace,
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: DrawableText(
                                  text: 'الأعضاء (${visibleUsers.length})',
                                  size: 14.sp,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1E1B4B),
                                ),
                              ),
                              10.verticalSpace,
                              _buildUsersGrid(
                                context,
                                visibleUsers,
                                showGroupActions: true,
                                membersMap: membersMap,
                              ),
                            ],
                          );
                        },
                      )
                    else if (isSpectator) ...[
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
                              url: Icons.visibility_outlined,
                              width: 21.r,
                              height: 21.r,
                              color: AppColorManager.mainColor,
                            ),
                          ),
                          10.horizontalSpace,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DrawableText(
                                  text: 'أطراف المحادثة',
                                  size: 16.sp,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1E1B4B),
                                ),
                                DrawableText(
                                  text: 'اضغط على ⋮ لكل عضو لنسخ الإيميل أو المعرّف',
                                  size: 11.sp,
                                  color: const Color(0xFF64748B),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      14.verticalSpace,
                      _buildCopyTile(
                        context,
                        icon: Icons.tag_rounded,
                        label: 'معرّف المحادثة (Room ID)',
                        value: room.id,
                      ),
                      12.verticalSpace,
                      _buildUsersGrid(context, room.users),
                    ] else ...[
                      _buildHeader(
                        title: room.otherUser.name.isEmpty ? 'مستخدم' : room.otherUser.name,
                        subtitle: room.otherUser.email,
                        imageUrl: room.otherUser.imageUrl ?? '',
                        canEditImage: false,
                      ),
                      16.verticalSpace,
                      _buildCopyTile(
                        context,
                        icon: Icons.badge_outlined,
                        label: 'معرّف المستخدم (User ID)',
                        value: room.otherUser.id,
                      ),
                      if (room.otherUser.email.isNotEmpty) ...[
                        10.verticalSpace,
                        _buildCopyTile(
                          context,
                          icon: Icons.email_outlined,
                          label: 'البريد الإلكتروني',
                          value: room.otherUser.email,
                        ),
                      ],
                      if ((room.otherUser.createdAt ?? 0) > 0) ...[
                        10.verticalSpace,
                        _buildInfoTile(
                          icon: Icons.calendar_today_outlined,
                          label: 'تاريخ التسجيل',
                          value: DateTime.fromMillisecondsSinceEpoch(room.otherUser.createdAt!).formatDate,
                        ),
                      ],
                      10.verticalSpace,
                      _buildCopyTile(
                        context,
                        icon: Icons.forum_outlined,
                        label: 'معرّف المحادثة (Room ID)',
                        value: room.id,
                      ),
                    ],
                    14.verticalSpace,
                    _buildRoomActionsSection(isGroup: isGroup),
                  ],
                ),
              ),
            ),
          ),
        ),
    );
  }

  Widget _buildRoomActionsSection({required bool isGroup}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          ListTile(
            onTap: _toggleRoomMute,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
            leading: Container(
              width: 36.r,
              height: 36.r,
              decoration: BoxDecoration(
                color: _isMuted
                    ? AppColorManager.mainColor.withValues(alpha: 0.12)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10.r),
              ),
              alignment: Alignment.center,
              child: ImageMultiType(
                url: _isMuted
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                width: 20.r,
                height: 20.r,
                color: _isMuted ? AppColorManager.mainColor : const Color(0xFF475569),
              ),
            ),
            title: DrawableText(
              text: _isMuted ? 'إلغاء كتم الإشعارات' : 'كتم الإشعارات',
              size: 13.5.sp,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E293B),
            ),
            trailing: ImageMultiType(
              url: Icons.chevron_right_rounded,
              width: 20.r,
              height: 20.r,
              color: const Color(0xFF94A3B8),
            ),
          ),
          if (isGroup) ...[
            const Divider(height: 1, indent: 16, endIndent: 16),
            ListTile(
              onTap: _confirmLeaveGroup,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
              leading: Container(
                width: 36.r,
                height: 36.r,
                decoration: BoxDecoration(
                  color: AppColorManager.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                alignment: Alignment.center,
                child: ImageMultiType(
                  url: Icons.exit_to_app_rounded,
                  width: 20.r,
                  height: 20.r,
                  color: AppColorManager.red,
                ),
              ),
              title: DrawableText(
                text: 'مغادرة المجموعة',
                size: 13.5.sp,
                fontWeight: FontWeight.w600,
                color: AppColorManager.red,
              ),
              trailing: ImageMultiType(
                url: Icons.chevron_right_rounded,
                width: 20.r,
                height: 20.r,
                color: AppColorManager.red.withValues(alpha: 0.6),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader({
    required String title,
    required String subtitle,
    required String imageUrl,
    required bool canEditImage,
  }) {
    return Column(
      children: [
        GestureDetector(
          onTap: canEditImage ? _pickAndUploadGroupImage : null,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AppAvatar(
                name: title,
                imageUrl: imageUrl,
                size: 78.r,
                radius: 20,
              ),
              if (_isUploadingImage)
                Container(
                  width: 78.r,
                  height: 78.r,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: 24.r,
                    height: 24.r,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                ),
              if (canEditImage && !_isUploadingImage)
                Positioned(
                  bottom: 0,
                  left: 0,
                  child: Container(
                    width: 28.r,
                    height: 28.r,
                    decoration: BoxDecoration(
                      color: AppColorManager.mainColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: ImageMultiType(
                      url: Icons.camera_alt_rounded,
                      width: 14.r,
                      height: 14.r,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
        10.verticalSpace,
        DrawableText(
          text: title,
          size: 17.sp,
          fontWeight: FontWeight.bold,
          color: const Color(0xFF1E1B4B),
          textAlign: TextAlign.center,
        ),
        if (subtitle.isNotEmpty) ...[
          4.verticalSpace,
          DrawableText(
            text: canEditImage ? '$subtitle • اضغط على الصورة للتغيير' : subtitle,
            size: 11.5.sp,
            color: const Color(0xFF64748B),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  Widget _buildUsersGrid(
    BuildContext context,
    List<types.User> users, {
    bool showGroupActions = false,
    Map<String, Map<String, dynamic>> membersMap = const {},
  }) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: users.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10.w,
        mainAxisSpacing: 10.h,
        mainAxisExtent: 158.h,
      ),
      itemBuilder: (context, index) {
        final user = users[index];
        return _buildUserGridCard(
          context,
          user,
          showGroupActions: showGroupActions,
          memberData: membersMap[user.id],
        );
      },
    );
  }

  Widget _buildUserGridCard(
    BuildContext context,
    types.User user, {
    bool showGroupActions = false,
    Map<String, dynamic>? memberData,
  }) {
    final isAdmin = memberData?['role'] == 'admin' || user.id == '0';
    final isMuted = memberData?['isBanned'] == true || memberData?['canSendMessages'] == false;
    final displayName = user.name.isEmpty ? 'بدون اسم' : user.name;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: isMuted
              ? AppColorManager.red.withValues(alpha: 0.3)
              : Colors.black.withValues(alpha: 0.05),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 4.h,
            left: 2.w,
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(minWidth: 152.w, maxWidth: 182.w),
              elevation: 6,
              shadowColor: Colors.black.withValues(alpha: 0.16),
              menuPadding: EdgeInsets.symmetric(vertical: 4.h),
              icon: ImageMultiType(
                url: Icons.more_vert_rounded,
                width: 20.r,
                height: 20.r,
                color: const Color(0xFF64748B),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
                side: BorderSide(color: Colors.black.withValues(alpha: 0.05)),
              ),
              color: Colors.white,
              onSelected: (value) {
                if (value == 'copy_id') {
                  _copyValue(context, user.id, 'معرّف المستخدم');
                } else if (value == 'copy_email') {
                  _copyValue(context, user.email, 'البريد الإلكتروني');
                } else if (value == 'mute') {
                  _toggleMuteMember(
                    context,
                    userId: user.id,
                    userName: displayName,
                    currentlyMuted: isMuted,
                  );
                } else if (value == 'remove') {
                  _confirmRemoveMember(
                    context,
                    userId: user.id,
                    userName: displayName,
                  );
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem<String>(
                  value: 'copy_id',
                  height: 36.h,
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  child: DrawableText(
                    text: 'نسخ المعرّف',
                    size: 12.sp,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF1E293B),
                    drawablePadding: 8.w,
                    drawableStart: ImageMultiType(
                      url: Icons.copy_rounded,
                      width: 15.r,
                      height: 15.r,
                      color: AppColorManager.mainColor,
                    ),
                  ),
                ),
                if (user.email.isNotEmpty)
                  PopupMenuItem<String>(
                    value: 'copy_email',
                    height: 36.h,
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: DrawableText(
                      text: 'نسخ الإيميل',
                      size: 12.sp,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF1E293B),
                      drawablePadding: 8.w,
                      drawableStart: ImageMultiType(
                        url: Icons.email_outlined,
                        width: 15.r,
                        height: 15.r,
                        color: AppColorManager.mainColor,
                      ),
                    ),
                  ),
                if (showGroupActions && !isAdmin) ...[
                  PopupMenuDivider(height: 6.h),
                  PopupMenuItem<String>(
                    value: 'mute',
                    height: 36.h,
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: DrawableText(
                      text: isMuted ? 'إلغاء الكتم' : 'كتم العضو',
                      size: 12.sp,
                      fontWeight: FontWeight.w500,
                      color: isMuted ? Colors.green[700]! : Colors.orange[800]!,
                      drawablePadding: 8.w,
                      drawableStart: ImageMultiType(
                        url: isMuted ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                        width: 15.r,
                        height: 15.r,
                        color: isMuted ? Colors.green[700]! : Colors.orange[800]!,
                      ),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'remove',
                    height: 36.h,
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: DrawableText(
                      text: 'طرد من المجموعة',
                      size: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColorManager.red,
                      drawablePadding: 8.w,
                      drawableStart: ImageMultiType(
                        url: Icons.person_remove_rounded,
                        width: 15.r,
                        height: 15.r,
                        color: AppColorManager.red,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Center(
            child: Padding(
              padding: EdgeInsets.fromLTRB(10.w, 16.h, 10.w, 10.h),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      AppAvatar(
                        name: displayName,
                        imageUrl: user.imageUrl,
                        size: 52.r,
                        radius: 12,
                      ),
                      if (showGroupActions && (isAdmin || isMuted))
                        Positioned(
                          bottom: -6.h,
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 1.5.h),
                            decoration: BoxDecoration(
                              color: isMuted ? AppColorManager.red : AppColorManager.mainColor,
                              borderRadius: BorderRadius.circular(8.r),
                              border: Border.all(color: Colors.white, width: 1.5),
                            ),
                            child: DrawableText(
                              text: isMuted ? 'مكتوم' : 'أدمن',
                              size: 9.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  12.verticalSpace,
                  DrawableText(
                    text: displayName,
                    size: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                  ),
                  2.verticalSpace,
                  DrawableText(
                    text: 'ID: ${user.id}',
                    size: 10.5.sp,
                    color: const Color(0xFF94A3B8),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                  ),
                  if (user.email.isNotEmpty) ...[
                    2.verticalSpace,
                    DrawableText(
                      text: user.email,
                      size: 10.sp,
                      color: const Color(0xFF64748B),
                      maxLines: 1,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCopyTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14.r),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _copyValue(context, value, label),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              Container(
                width: 34.r,
                height: 34.r,
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                alignment: Alignment.center,
                child: ImageMultiType(
                  url: icon,
                  width: 18.r,
                  height: 18.r,
                  color: AppColorManager.mainColor,
                ),
              ),
              10.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DrawableText(
                      text: label,
                      size: 11.sp,
                      color: const Color(0xFF64748B),
                    ),
                    2.verticalSpace,
                    DrawableText(
                      text: value,
                      size: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E293B),
                    ),
                  ],
                ),
              ),
              ImageMultiType(
                url: Icons.copy_rounded,
                width: 17.r,
                height: 17.r,
                color: const Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            width: 34.r,
            height: 34.r,
            decoration: BoxDecoration(
              color: const Color(0xFFEDE9FE),
              borderRadius: BorderRadius.circular(10.r),
            ),
            alignment: Alignment.center,
            child: ImageMultiType(
              url: icon,
              width: 18.r,
              height: 18.r,
              color: AppColorManager.mainColor,
            ),
          ),
          10.horizontalSpace,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DrawableText(
                  text: label,
                  size: 11.sp,
                  color: const Color(0xFF64748B),
                ),
                2.verticalSpace,
                DrawableText(
                  text: value,
                  size: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E293B),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
