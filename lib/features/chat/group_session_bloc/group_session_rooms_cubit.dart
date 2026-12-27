import 'dart:async';
import 'dart:math' as math;

import 'package:chat_lib/chat_lib.dart';
import 'package:chat_lib/chat_lib.dart' as types;
import 'package:collection/collection.dart';
import 'package:fitness_admin_chat/core/api_manager/api_service.dart';
import 'package:fitness_admin_chat/core/error/error_manager.dart';
import 'package:fitness_admin_chat/features/chat/rooms_bloc/rooms_cubit.dart';
import 'package:fitness_admin_chat/services/files_service/upload_imagekit.dart';
import 'package:m_cubit/m_cubit.dart';

part 'group_session_rooms_state.dart';

class GroupSessionRoomsCubit extends MCubit<GroupSessionRoomsInitial> {
  GroupSessionRoomsCubit() : super(GroupSessionRoomsInitial.initial());

  @override
  String get nameCache => 'all_group_rooms_admin';

  List<types.Room> _rawRooms = [];

  Future<void> getGroupRooms() async {
    emit(state.copyWith(statuses: CubitStatuses.loading));

    try {
      await listenGroupRooms();
    } catch (e) {
      emit(state.copyWith(error: e.toString(), statuses: CubitStatuses.error));
      showErrorFromApi(state);
    }
  }

  Future<void> listenGroupRooms() async {
    await state.stream?.cancel();

    final groupStream = FirebaseChatCore.instance.getAllGroupSessionRoomsStream();

    final stream = groupStream.listen(
      (rooms) async {
        _rawRooms = List<types.Room>.from(rooms);
        await processAndEmitRooms();
      },
      onError: (err) {
        emit(state.copyWith(statuses: CubitStatuses.done, error: err.toString()));
      },
    );

    emit(state.copyWith(stream: stream, statuses: state.result.isNotEmpty ? CubitStatuses.done : null));
  }

  Future<void> processAndEmitRooms() async {
    var filtered = List<types.Room>.from(_rawRooms);
    filtered.removeWhere((e) => e.isDeleted);

    if (state.search.isNotEmpty) {
      final q = state.search.trim().toLowerCase();
      filtered.removeWhere((room) {
        final matchName = room.name?.toLowerCase().contains(q) ?? false;
        final matchId = room.id.toLowerCase().contains(q);
        final matchUsers = room.usersName.toLowerCase().contains(q) ||
            room.users.any(
              (u) =>
                  u.email.toLowerCase().contains(q) ||
                  u.id.toLowerCase().contains(q),
            );
        final lastMsg = room.lastMessages?.firstOrNull;
        final matchLastMessage = lastMsg is types.TextMessage &&
            lastMsg.text.toLowerCase().contains(q);
        return !(matchName || matchId || matchUsers || matchLastMessage);
      });
    }

    final unreadCount = filtered.where((e) => e.isAdminUnread).length;

    switch (state.filterType) {
      case RoomFilterType.all:
      case RoomFilterType.groups:
      case RoomFilterType.direct:
        break;
      case RoomFilterType.unread:
        filtered = filtered.where((e) => e.isAdminUnread).toList();
        break;
      case RoomFilterType.read:
        filtered = filtered.where((e) => e.isAdminRead).toList();
        break;
    }

    filtered.sort((a, b) => (b.updatedAt ?? 0).compareTo(a.updatedAt ?? 0));

    emit(
      state.copyWith(
        result: filtered,
        unreadCount: unreadCount,
        statuses: CubitStatuses.done,
      ),
    );
  }

  void setFilter(RoomFilterType filterType) {
    if (state.filterType == filterType) return;
    emit(state.copyWith(filterType: filterType));
    processAndEmitRooms();
  }

  /// Marks a single group room as read by the admin using a single
  /// Firestore write (`metadata.adminLastReadAt`).
  Future<void> markGroupRoomAsRead(types.Room room) async {
    if (!room.isAdminUnread) return;
    final readAt = math.max(DateTime.now().millisecondsSinceEpoch, room.lastActivityAt);
    final updatedMetadata = Map<String, dynamic>.from(room.metadata ?? {});
    updatedMetadata['adminLastReadAt'] = readAt;
    final updatedRoom = room.copyWith(metadata: updatedMetadata);

    updateRoom(updatedRoom);
    await ChatCacheManager.instance.saveGroupRoom(
      updatedRoom,
      userId: ChatCacheBoxes.allGroupRoomsKey,
    );

    final collection = FirebaseChatCore.instance.config.groupSessionRoomsCollection;
    try {
      await FirebaseFirestore.instance
          .collection(collection)
          .doc(room.id)
          .update({'metadata.adminLastReadAt': readAt});
    } catch (e) {
      loggerObject.e('markGroupRoomAsRead error: ${room.id} - $e');
    }
  }

  /// Marks all unread group rooms as read by the admin using batched writes.
  Future<int> markAllGroupRoomsAsRead() async {
    final unreadRooms = _rawRooms.where((r) => !r.isDeleted && r.isAdminUnread).toList();
    if (unreadRooms.isEmpty) return 0;

    final now = DateTime.now().millisecondsSinceEpoch;
    final updatedRooms = <types.Room>[];

    for (final room in unreadRooms) {
      final readAt = math.max(now, room.lastActivityAt);
      final updatedMetadata = Map<String, dynamic>.from(room.metadata ?? {});
      updatedMetadata['adminLastReadAt'] = readAt;
      final updatedRoom = room.copyWith(metadata: updatedMetadata);

      final index = _rawRooms.indexWhere((e) => e.id == room.id);
      if (index != -1) {
        _rawRooms[index] = updatedRoom;
      }
      updatedRooms.add(updatedRoom);
    }

    await processAndEmitRooms();

    for (final updatedRoom in updatedRooms) {
      await ChatCacheManager.instance.saveGroupRoom(
        updatedRoom,
        userId: ChatCacheBoxes.allGroupRoomsKey,
      );
    }

    final collection = FirebaseChatCore.instance.config.groupSessionRoomsCollection;
    const chunkSize = 400;
    try {
      for (var i = 0; i < updatedRooms.length; i += chunkSize) {
        final batch = FirebaseFirestore.instance.batch();
        final end = math.min(i + chunkSize, updatedRooms.length);
        for (var j = i; j < end; j++) {
          final room = updatedRooms[j];
          batch.update(
            FirebaseFirestore.instance.collection(collection).doc(room.id),
            {'metadata.adminLastReadAt': room.adminLastReadAt},
          );
        }
        await batch.commit();
      }
    } catch (e) {
      loggerObject.e('markAllGroupRoomsAsRead error: $e');
    }

    return updatedRooms.length;
  }

  types.Room? findRoomById(String roomId) {
    return _rawRooms.firstWhereOrNull((e) => e.id == roomId);
  }

  void updateRoom(types.Room room) {
    final index = _rawRooms.indexWhere((e) => e.id == room.id);
    if (index == -1) return;
    _rawRooms[index] = room;
    processAndEmitRooms();
  }

  void search({required String q}) {
    emit(state.copyWith(search: q));
    processAndEmitRooms();
  }

  /// Admin Action: Mute or Unmute a member in group session
  Future<void> muteMember(String roomId, String userId, bool isMuted) async {
    try {
      await FirebaseChatCore.instance.muteMemberInGroupSession(roomId, userId, isMuted);
    } catch (e) {
      loggerObject.e('muteMember error: $roomId, $userId - $e');
    }
  }

  /// Admin Action: Kick / Remove a member from group session
  Future<void> removeMember(String roomId, String userId) async {
    try {
      await FirebaseChatCore.instance.removeMemberFromGroupSession(roomId, userId);
    } catch (e) {
      loggerObject.e('removeMember error: $roomId, $userId - $e');
    }
  }

  /// Admin Action: Upload a new group avatar to ImageKit and update Firestore
  Future<String?> updateGroupImage(types.Room room, String filePath) async {
    try {
      final url = await ImageKitUploader().uploadFile(
        filePath,
        mimeType: 'image/jpeg',
        customArgs: {
          'folder': '/fitness/groups/',
          'tags': 'group_avatar',
        },
      );
      if (url.isEmpty) return null;

      final collection = FirebaseChatCore.instance.config.groupSessionRoomsCollection;
      await FirebaseFirestore.instance.collection(collection).doc(room.id).update({
        'imageUrl': url,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      updateRoom(room.copyWith(imageUrl: url));
      return url;
    } catch (e) {
      loggerObject.e('updateGroupImage error: ${room.id} - $e');
      return null;
    }
  }

  @override
  Future<void> close() async {
    await state.stream?.cancel();
    return super.close();
  }
}
