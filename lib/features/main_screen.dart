import 'dart:async';

import 'package:chat_lib/chat_lib.dart';
import 'package:drawable_text/drawable_text.dart';
import 'package:fitness_admin_chat/core/app/app_widget.dart';
import 'package:fitness_admin_chat/core/extensions/extensions.dart';
import 'package:fitness_admin_chat/core/util/my_style.dart';
import 'package:fitness_admin_chat/core/widgets/app_avatar.dart';
import 'package:fitness_admin_chat/features/chat/group_session_bloc/group_session_rooms_cubit.dart';
import 'package:fitness_admin_chat/features/chat/messages_bloc/messages_cubit.dart';
import 'package:fitness_admin_chat/features/chat/open_room_cubit/open_room_cubit.dart';
import 'package:fitness_admin_chat/features/chat/rooms_bloc/rooms_cubit.dart';
import 'package:fitness_admin_chat/features/chat/ui/widgets/admin_floating_navbar.dart';
import 'package:fitness_admin_chat/features/chat/ui/widgets/chat_timestamp_widget.dart';
import 'package:fitness_admin_chat/features/chat/userss_bloc/users_bloc.dart';
import 'package:fitness_admin_chat/router/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_multi_type/image_multi_type_pakage.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  Timer? _debounce;
  int _currentIndex = 0; // 0: الدعم, 1: المراقبة, 2: المجموعات, 3: المستخدمين
  bool _isSearchOpen = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<UsersCubit>().getChatUsers();
      context.read<RoomsCubit>().getChatRooms();
      context.read<GroupSessionRoomsCubit>().getGroupRooms();
    });
  }

  void _searchFun(String val) {
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<UsersCubit>().search(q: val);
      context.read<RoomsCubit>().search(q: val);
      context.read<GroupSessionRoomsCubit>().search(q: val);
    });
  }

  void _toggleSearch() {
    setState(() {
      _isSearchOpen = !_isSearchOpen;
      if (_isSearchOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocus.requestFocus());
      } else {
        _searchController.clear();
        _searchFun('');
        _searchFocus.unfocus();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  (String title, String subtitle) _headerMeta(
    int unreadCount,
    int monitorCount,
    int groupCount,
    int userCount,
  ) {
    switch (_currentIndex) {
      case 0:
        return (
          'رسائل الدعم',
          unreadCount > 0 ? '$unreadCount محادثة بانتظار الرد' : 'لا توجد رسائل غير مقروءة',
        );
      case 1:
        return ('محادثات المراقبة', '$monitorCount محادثة • قراءة فقط');
      case 2:
        return ('المجموعات الجماعية', '$groupCount مجموعة نشطة');
      default:
        return ('المستخدمين', '$userCount مستخدم مسجّل');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = theme.scaffoldBackgroundColor;
    final cardColor = theme.cardColor;
    final textPrimary = colors.onSurface;
    final textSub = colors.onSurfaceVariant;
    final borderColor = colors.outlineVariant;
    final accent = colors.primary;

    return BlocListener<OpenRoomCubit, OpenRoomInitial>(
      listenWhen: (p, c) => c.done,
      listener: (context, state) async {
        final openedRoom = state.result;
        if (openedRoom == null) return;

        await context.read<MessagesCubit>().cancelStream();
        if (!context.mounted) return;

        Navigator.pushNamed(context, RouteName.chat, arguments: openedRoom).then((value) async {
          final latestRoom = openedRoom.isGroup
              ? (context.mounted
                  ? context.read<GroupSessionRoomsCubit>().findRoomById(openedRoom.id) ?? openedRoom
                  : openedRoom)
              : (context.mounted
                  ? context.read<RoomsCubit>().findRoomById(openedRoom.id) ?? openedRoom
                  : openedRoom);

          final currentUserId = FirebaseChatCore.instance.currentUserId;
          final isMember = latestRoom.users.any((u) => u.id == currentUserId);
          if (!isMember) return;

          final messagesState = context.mounted ? context.read<MessagesCubit>().state : null;
          final newestMessage = (messagesState?.request is Room &&
                  (messagesState!.request as Room).id == latestRoom.id)
              ? messagesState.result.firstOrNull
              : null;
          final hasNewerIncomingMessage = newestMessage != null &&
              newestMessage.author.id != currentUserId &&
              (newestMessage.createdAt ?? 0) > latestRoom.latestSeen;

          if (!latestRoom.isNotRead && !hasNewerIncomingMessage) return;

          final updatedRoom = await FirebaseChatCore.instance.latestSeenRoom(latestRoom);
          if (context.mounted) {
            if (updatedRoom.isGroup) {
              context.read<GroupSessionRoomsCubit>().updateRoom(updatedRoom);
            } else {
              context.read<RoomsCubit>().updateRoom(updatedRoom);
            }
          }
        });
      },
      child: Scaffold(
        backgroundColor: bgColor,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: BlocBuilder<RoomsCubit, RoomsInitial>(
            builder: (context, roomsState) {
              return BlocBuilder<GroupSessionRoomsCubit, GroupSessionRoomsInitial>(
                builder: (context, groupsState) {
                  return BlocBuilder<UsersCubit, UsersInitial>(
                    builder: (context, usersState) {
                      final (title, subtitle) = _headerMeta(
                        roomsState.unreadCount,
                        roomsState.othersRooms.length,
                        groupsState.result.length,
                        usersState.result.where((u) => u.id != '0').length,
                      );

                      return Column(
                        children: [
                          // ===== Clean Modern Header =====
                          Padding(
                            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 8.h),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          DrawableText(
                                            text: title,
                                            size: 21.sp,
                                            fontWeight: FontWeight.bold,
                                            color: textPrimary,
                                          ),
                                          2.verticalSpace,
                                          DrawableText(
                                            text: subtitle,
                                            size: 12.sp,
                                            color: textSub,
                                          ),
                                        ],
                                      ),
                                    ),
                                    _HeaderIconBtn(
                                      icon: _isSearchOpen
                                          ? Icons.close_rounded
                                          : Icons.search_rounded,
                                      cardColor: cardColor,
                                      borderColor: borderColor,
                                      iconColor: _isSearchOpen ? accent : textPrimary,
                                      onTap: _toggleSearch,
                                    ),
                                    8.horizontalSpace,
                                    _HeaderIconBtn(
                                      icon: isDark
                                          ? Icons.light_mode_rounded
                                          : Icons.dark_mode_rounded,
                                      cardColor: cardColor,
                                      borderColor: borderColor,
                                      iconColor: isDark ? const Color(0xFFFBBF24) : accent,
                                      onTap: () => MyApp.toggleTheme(context),
                                    ),
                                  ],
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  child: _isSearchOpen
                                      ? Container(
                                          margin: EdgeInsets.only(top: 10.h),
                                          padding: EdgeInsets.symmetric(horizontal: 12.w),
                                          height: 44.h,
                                          decoration: BoxDecoration(
                                            color: cardColor,
                                            borderRadius: BorderRadius.circular(14.r),
                                            border: Border.all(color: borderColor),
                                          ),
                                          child: Row(
                                            children: [
                                              ImageMultiType(
                                                url: Icons.search_rounded,
                                                width: 19.r,
                                                height: 19.r,
                                                color: textSub,
                                              ),
                                              8.horizontalSpace,
                                              Expanded(
                                                child: TextField(
                                                  controller: _searchController,
                                                  focusNode: _searchFocus,
                                                  onChanged: _searchFun,
                                                  style: TextStyle(
                                                    fontSize: 13.sp,
                                                    color: textPrimary,
                                                  ),
                                                  decoration: InputDecoration(
                                                    hintText: 'ابحث بالاسم، الإيميل، ID أو آخر رسالة...',
                                                    hintStyle: TextStyle(
                                                      fontSize: 12.5.sp,
                                                      color: textSub,
                                                    ),
                                                    border: InputBorder.none,
                                                    isDense: true,
                                                  ),
                                                ),
                                              ),
                                              if (_searchController.text.isNotEmpty)
                                                GestureDetector(
                                                  onTap: () {
                                                    _searchController.clear();
                                                    _searchFun('');
                                                    setState(() {});
                                                  },
                                                  child: ImageMultiType(
                                                    url: Icons.cancel_rounded,
                                                    width: 18.r,
                                                    height: 18.r,
                                                    color: textSub,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),

                          // ===== Active View =====
                          Expanded(
                            child: IndexedStack(
                              index: _currentIndex,
                              children: [
                                _buildSupportTab(
                                  context,
                                  roomsState,
                                  groupsState.result.length,
                                  isDark,
                                  cardColor,
                                  borderColor,
                                  textPrimary,
                                  textSub,
                                  accent,
                                ),
                                _buildMonitorTab(
                                  context,
                                  roomsState,
                                  cardColor,
                                  borderColor,
                                  textPrimary,
                                  accent,
                                ),
                                _buildGroupsTab(
                                  context,
                                  groupsState,
                                  cardColor,
                                  borderColor,
                                  textPrimary,
                                  accent,
                                ),
                                _buildUsersTab(
                                  context,
                                  usersState,
                                  cardColor,
                                  borderColor,
                                  textPrimary,
                                  textSub,
                                  accent,
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
        bottomNavigationBar: BlocBuilder<RoomsCubit, RoomsInitial>(
          builder: (context, state) {
            return AdminFloatingNavbar(
              currentIndex: _currentIndex,
              unreadSupportCount: state.unreadCount,
              onTap: (index) => setState(() => _currentIndex = index),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSupportTab(
    BuildContext context,
    RoomsInitial state,
    int groupCount,
    bool isDark,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
    Color textSub,
    Color accent,
  ) {
    if (state.loading) return MyStyle.loadingWidget();

    return Column(
      children: [
        // Compact KPI Strip (0 Firestore cost — computed from live Cubits)
        Padding(
          padding: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 8.h),
          child: Row(
            children: [
              Expanded(
                child: _KpiMiniCard(
                  label: 'غير مقروءة',
                  value: '${state.unreadCount}',
                  valueColor: state.unreadCount > 0 ? const Color(0xFFEF4444) : textPrimary,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  subColor: textSub,
                ),
              ),
              8.horizontalSpace,
              Expanded(
                child: _KpiMiniCard(
                  label: 'الدعم الكلي',
                  value: '${state.myRooms.length}',
                  valueColor: accent,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  subColor: textSub,
                ),
              ),
              8.horizontalSpace,
              Expanded(
                child: _KpiMiniCard(
                  label: 'مجموعات',
                  value: '$groupCount',
                  valueColor: textPrimary,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  subColor: textSub,
                ),
              ),
            ],
          ),
        ),
        _RoomsFilterChipsWidget(
          isDark: isDark,
          cardColor: cardColor,
          textSub: textSub,
          accent: accent,
          currentFilter: state.filterType,
          unreadCount: state.unreadCount,
          onFilterSelected: (filter) => context.read<RoomsCubit>().setFilter(filter),
        ),
        if (state.myRooms.isEmpty)
          Expanded(
            child: Center(
              child: DrawableText(
                text: state.filterType == RoomFilterType.unread
                    ? 'لا توجد محادثات دعم غير مقروءة'
                    : 'لا توجد محادثات دعم',
                color: textSub,
                size: 15.sp,
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 108.h),
              itemCount: state.myRooms.length,
              separatorBuilder: (_, _) => 8.verticalSpace,
              itemBuilder: (_, i) {
                final room = state.myRooms[i];
                final isUnread = room.isNotRead;

                return Material(
                  color: isUnread
                      ? accent.withValues(alpha: isDark ? 0.16 : 0.1)
                      : cardColor,
                  borderRadius: BorderRadius.circular(16.r),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.read<OpenRoomCubit>().openRoomByRoom(room),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: isUnread ? accent.withValues(alpha: 0.25) : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          AppAvatar(
                            name: room.otherUser.name,
                            imageUrl: room.otherUser.imageUrl,
                            size: 46.r,
                          ),
                          11.horizontalSpace,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DrawableText(
                                  text: room.otherUser.name.isEmpty
                                      ? 'مستخدم'
                                      : room.otherUser.name,
                                  size: 13.5.sp,
                                  fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                                  color: textPrimary,
                                  maxLines: 1,
                                ),
                                2.verticalSpace,
                                if (room.lastMessages?.firstOrNull != null)
                                  room.lastMessages!.first.latestMessage(room)
                                else if (room.otherUser.email.isNotEmpty)
                                  DrawableText(
                                    text: room.otherUser.email,
                                    size: 11.5.sp,
                                    color: textSub,
                                    maxLines: 1,
                                    matchParent: true,
                                  ),
                              ],
                            ),
                          ),
                          8.horizontalSpace,
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              ChatTimestampWidget(timestamp: room.updatedAt),
                              if (isUnread) ...[
                                5.verticalSpace,
                                Container(
                                  width: 9.r,
                                  height: 9.r,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFEF4444),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildMonitorTab(
    BuildContext context,
    RoomsInitial state,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
    Color accent,
  ) {
    if (state.loading) return MyStyle.loadingWidget();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emptyText = switch (state.filterType) {
      RoomFilterType.unread => 'لا توجد محادثات مراقبة غير مقروءة',
      RoomFilterType.read => 'لا توجد محادثات مراقبة مقروءة',
      _ => 'لا توجد محادثات',
    };

    return Column(
      children: [
        _RoomsFilterChipsWidget(
          isDark: isDark,
          cardColor: cardColor,
          borderColor: borderColor,
          textSub: textPrimary.withValues(alpha: 0.7),
          accent: accent,
          currentFilter: state.filterType,
          unreadCount: state.othersUnreadCount,
          onFilterSelected: (filter) => context.read<RoomsCubit>().setFilter(filter),
          onMarkAllRead: () async {
            final count = await context.read<RoomsCubit>().markAllMonitoredRoomsAsRead();
            if (!context.mounted || count == 0) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: DrawableText(
                  text: 'تم تحديد $count محادثة كمقروءة',
                  color: Colors.white,
                  size: 13.sp,
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
        ),
        if (state.othersRooms.isEmpty)
          Expanded(
            child: Center(
              child: DrawableText(
                text: emptyText,
                color: Colors.grey,
                size: 15.sp,
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(14.w, 6.h, 14.w, 108.h),
              itemCount: state.othersRooms.length,
              separatorBuilder: (_, _) => 8.verticalSpace,
              itemBuilder: (context, index) {
                final room = state.othersRooms[index];
                final first = room.users.firstOrNull;
                final last = room.users.lastOrNull;

                return Material(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16.r),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.read<OpenRoomCubit>().openRoomByRoom(room),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48.r,
                            height: 48.r,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: AppAvatar(
                                    name: first?.name ?? '',
                                    imageUrl: first?.imageUrl,
                                    size: 46.r,
                                    radius: 12,
                                  ),
                                ),
                                Positioned(
                                  bottom: -2,
                                  left: -2,
                                  child: AppAvatar(
                                    name: last?.name ?? '',
                                    imageUrl: last?.imageUrl,
                                    size: 20.r,
                                    radius: 6,
                                    borderColor: cardColor,
                                    borderWidth: 2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          12.horizontalSpace,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: DrawableText(
                                              text: first?.name ?? '',
                                              size: 13.sp,
                                              fontWeight: FontWeight.w700,
                                              color: textPrimary,
                                              maxLines: 1,
                                            ),
                                          ),
                                          Padding(
                                            padding: EdgeInsets.symmetric(horizontal: 5.w),
                                            child: ImageMultiType(
                                              url: Icons.swap_horiz_rounded,
                                              width: 14.r,
                                              height: 14.r,
                                              color: accent.withValues(alpha: 0.75),
                                            ),
                                          ),
                                          Flexible(
                                            child: DrawableText(
                                              text: last?.name ?? '',
                                              size: 13.sp,
                                              fontWeight: FontWeight.w600,
                                              color: textPrimary.withValues(alpha: 0.85),
                                              maxLines: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (room.updatedAt != null) ...[
                                      6.horizontalSpace,
                                      ChatTimestampWidget(timestamp: room.updatedAt),
                                    ],
                                  ],
                                ),
                                3.verticalSpace,
                                if (room.lastMessages?.firstOrNull != null)
                                  room.lastMessages!.first.latestMessage(
                                    room,
                                    isRead: room.isAdminRead,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildGroupsTab(
    BuildContext context,
    GroupSessionRoomsInitial state,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
    Color accent,
  ) {
    if (state.loading) return MyStyle.loadingWidget();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emptyText = switch (state.filterType) {
      RoomFilterType.unread => 'لا توجد مجموعات غير مقروءة',
      RoomFilterType.read => 'لا توجد مجموعات مقروءة',
      _ => 'لا توجد مجموعات جماعية',
    };

    return Column(
      children: [
        _RoomsFilterChipsWidget(
          isDark: isDark,
          cardColor: cardColor,
          borderColor: borderColor,
          textSub: textPrimary.withValues(alpha: 0.7),
          accent: accent,
          currentFilter: state.filterType,
          unreadCount: state.unreadCount,
          onFilterSelected: (filter) =>
              context.read<GroupSessionRoomsCubit>().setFilter(filter),
          onMarkAllRead: () async {
            final count =
                await context.read<GroupSessionRoomsCubit>().markAllGroupRoomsAsRead();
            if (!context.mounted || count == 0) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: DrawableText(
                  text: 'تم تحديد $count مجموعة كمقروءة',
                  color: Colors.white,
                  size: 13.sp,
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
        ),
        if (state.result.isEmpty)
          Expanded(
            child: Center(
              child: DrawableText(
                text: emptyText,
                color: Colors.grey,
                size: 15.sp,
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(14.w, 6.h, 14.w, 108.h),
              itemCount: state.result.length,
              separatorBuilder: (_, _) => 8.verticalSpace,
              itemBuilder: (context, index) {
                final room = state.result[index];
                final title = room.name?.isNotEmpty == true ? room.name! : 'مجموعة #${room.id}';

                return Material(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16.r),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.read<OpenRoomCubit>().openRoomByRoom(room),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          AppAvatar(
                            name: title,
                            imageUrl: room.imageUrl,
                            size: 46.r,
                          ),
                          11.horizontalSpace,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DrawableText(
                                  text: title,
                                  size: 13.5.sp,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimary,
                                  maxLines: 1,
                                ),
                                3.verticalSpace,
                                if (room.lastMessages?.firstOrNull != null)
                                  room.lastMessages!.first.latestMessage(
                                    room,
                                    isRead: room.isAdminRead,
                                  ),
                              ],
                            ),
                          ),
                          8.horizontalSpace,
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: DrawableText(
                                  text: '${room.users.length} عضو',
                                  size: 10.sp,
                                  fontWeight: FontWeight.bold,
                                  color: accent,
                                ),
                              ),
                              if (room.updatedAt != null) ...[
                                4.verticalSpace,
                                ChatTimestampWidget(timestamp: room.updatedAt),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildUsersTab(
    BuildContext context,
    UsersInitial state,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
    Color textSub,
    Color accent,
  ) {
    if (state.loading) return MyStyle.loadingWidget();
    final users = state.result.where((u) => u.id != '0').toList();
    if (users.isEmpty) {
      return Center(
        child: DrawableText(
          text: 'لا يوجد مستخدمين',
          color: textSub,
          size: 15.sp,
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(14.w, 6.h, 14.w, 108.h),
      itemCount: users.length,
      separatorBuilder: (_, _) => 8.verticalSpace,
      itemBuilder: (_, i) {
        final user = users[i];
        return Material(
          color: cardColor,
          borderRadius: BorderRadius.circular(16.r),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.read<OpenRoomCubit>().openRoomByUserId(user.id),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  AppAvatar(
                    name: user.name,
                    imageUrl: user.imageUrl,
                    size: 44.r,
                  ),
                  11.horizontalSpace,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DrawableText(
                          text: user.name.isEmpty ? 'بدون اسم' : user.name,
                          size: 13.5.sp,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                          maxLines: 1,
                        ),
                        if (user.email.isNotEmpty) ...[
                          2.verticalSpace,
                          DrawableText(
                            text: user.email,
                            size: 11.5.sp,
                            color: textSub,
                            maxLines: 1,
                            matchParent: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                  8.horizontalSpace,
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      DrawableText(
                        text: DateTime.fromMillisecondsSinceEpoch(user.createdAt ?? 0).formatDate,
                        size: 10.sp,
                        color: textSub,
                      ),
                      4.verticalSpace,
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 1.5.h),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: DrawableText(
                          text: '#${user.id}',
                          size: 10.sp,
                          fontWeight: FontWeight.bold,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
          ),
        ),
      ],
    );
  }
}

class _HeaderIconBtn extends StatelessWidget {
  const _HeaderIconBtn({
    required this.icon,
    required this.cardColor,
    required this.borderColor,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final Color cardColor;
  final Color borderColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(12.r),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 40.r,
          height: 40.r,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: borderColor),
          ),
          alignment: Alignment.center,
          child: ImageMultiType(
            url: icon,
            width: 20.r,
            height: 20.r,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}

class _KpiMiniCard extends StatelessWidget {
  const _KpiMiniCard({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.cardColor,
    required this.borderColor,
    required this.subColor,
  });

  final String label;
  final String value;
  final Color valueColor;
  final Color cardColor;
  final Color borderColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DrawableText(
            text: value,
            size: 16.sp,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
          DrawableText(
            text: label,
            size: 10.5.sp,
            color: subColor,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}

class _RoomsFilterChipsWidget extends StatelessWidget {
  const _RoomsFilterChipsWidget({
    required this.isDark,
    required this.cardColor,
    required this.textSub,
    required this.accent,
    required this.currentFilter,
    required this.unreadCount,
    required this.onFilterSelected,
    this.borderColor,
    this.onMarkAllRead,
  });

  final bool isDark;
  final Color cardColor;
  final Color textSub;
  final Color accent;
  final RoomFilterType currentFilter;
  final int unreadCount;
  final ValueChanged<RoomFilterType> onFilterSelected;
  final Color? borderColor;
  final VoidCallback? onMarkAllRead;

  @override
  Widget build(BuildContext context) {
    final unreadLabel = unreadCount > 0 ? 'غير المقروءة ($unreadCount)' : 'غير المقروءة';
    final effectiveBorder = borderColor ?? textSub.withValues(alpha: 0.18);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildChip(
                    label: 'الكل',
                    isSelected: currentFilter == RoomFilterType.all,
                    onTap: () => onFilterSelected(RoomFilterType.all),
                  ),
                  8.horizontalSpace,
                  _buildChip(
                    label: unreadLabel,
                    isSelected: currentFilter == RoomFilterType.unread,
                    onTap: () => onFilterSelected(RoomFilterType.unread),
                  ),
                  8.horizontalSpace,
                  _buildChip(
                    label: 'المقروءة',
                    isSelected: currentFilter == RoomFilterType.read,
                    onTap: () => onFilterSelected(RoomFilterType.read),
                  ),
                ],
              ),
            ),
          ),
          if (onMarkAllRead != null) ...[
            8.horizontalSpace,
            PopupMenuButton<String>(
              tooltip: 'خيارات إضافية',
              padding: EdgeInsets.zero,
              color: cardColor,
              elevation: 4,
              position: PopupMenuPosition.under,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
                side: BorderSide(color: effectiveBorder),
              ),
              onSelected: (value) {
                if (value == 'mark_all_read') {
                  onMarkAllRead?.call();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<String>(
                  value: 'mark_all_read',
                  enabled: unreadCount > 0,
                  height: 44.h,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ImageMultiType(
                        url: Icons.done_all_rounded,
                        width: 18.r,
                        height: 18.r,
                        color: unreadCount > 0 ? accent : textSub.withValues(alpha: 0.45),
                      ),
                      8.horizontalSpace,
                      DrawableText(
                        text: 'قراءة الكل',
                        size: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: unreadCount > 0
                            ? Theme.of(context).colorScheme.onSurface
                            : textSub.withValues(alpha: 0.5),
                      ),
                      if (unreadCount > 0) ...[
                        8.horizontalSpace,
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 1.5.h),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: DrawableText(
                            text: '$unreadCount',
                            size: 10.5.sp,
                            fontWeight: FontWeight.bold,
                            color: accent,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              child: Container(
                width: 34.r,
                height: 34.r,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: effectiveBorder),
                ),
                alignment: Alignment.center,
                child: ImageMultiType(
                  url: Icons.more_vert_rounded,
                  width: 19.r,
                  height: 19.r,
                  color: unreadCount > 0 ? accent : textSub,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20.r),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: isDark ? 0.24 : 0.14)
              : cardColor,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: isSelected ? accent : Colors.transparent,
            width: 1,
          ),
        ),
        child: DrawableText(
          text: label,
          size: 12.sp,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? accent : textSub,
        ),
      ),
    );
  }
}
