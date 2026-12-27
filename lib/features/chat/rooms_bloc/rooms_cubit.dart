import 'dart:async';
import 'dart:math' as math;

import 'package:chat_lib/chat_lib.dart';
import 'package:chat_lib/chat_lib.dart' as types;
import 'package:collection/collection.dart';
import 'package:fitness_admin_chat/core/api_manager/api_service.dart';
import 'package:fitness_admin_chat/core/error/error_manager.dart';
import 'package:m_cubit/m_cubit.dart';

part 'rooms_state.dart';

class RoomsCubit extends MCubit<RoomsInitial> {
  RoomsCubit() : super(RoomsInitial.initial());

  @override
  String get nameCache => 'all_rooms_admin';

  List<types.Room> _rawRooms = [];
  bool _hasLoadedRooms = false;

  bool get hasLoadedRooms => _hasLoadedRooms;

  Future<void> getChatRooms() async {
    emit(state.copyWith(statuses: CubitStatuses.loading));

    try {
      await rooms();
    } catch (e) {
      emit(state.copyWith(error: e.toString(), statuses: CubitStatuses.error));
      showErrorFromApi(state);
    }
  }

  /// Streams all direct and support rooms for admin observation.
  Future<void> rooms() async {
    await state.stream?.cancel();

    final roomsStream =  FirebaseChatCore.instance.getAllRoomsStream();

    final stream = roomsStream.listen(
      (listRooms) async {
        _hasLoadedRooms = true;
        _rawRooms = List<types.Room>.from(listRooms);
        await processAndEmitRooms();
      },
      onError: (e) {
        emit(state.copyWith(error: e.toString(), statuses: CubitStatuses.done));
      },
    );

    emit(state.copyWith(stream: stream, statuses: .done));
  }

  Future<void> processAndEmitRooms() async {
    var filtered = List<types.Room>.from(_rawRooms);

    // Remove invalid, empty, and soft-deleted rooms
    filtered.removeWhere((e) => e.isDeleted || e.users.isEmpty || e.users.any((ee) => ee.id == '-1'));

    if (state.search.isNotEmpty) {
      final q = state.search.trim().toLowerCase();
      filtered.removeWhere((room) {
        final matchNames = room.usersName.toLowerCase().contains(q);
        final matchUsers = room.users.any(
          (u) =>
              u.name.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q) ||
              u.id.toLowerCase().contains(q),
        );
        final lastMsg = room.lastMessages?.firstOrNull;
        final matchLastMessage = lastMsg is types.TextMessage &&
            lastMsg.text.toLowerCase().contains(q);
        return !(matchNames || matchUsers || matchLastMessage);
      });
    }

    // Sort by updatedAt descending
    filtered.sort((a, b) => (b.updatedAt ?? 0).compareTo(a.updatedAt ?? 0));

    // Support rooms (myRooms): rooms containing support user '0'
    var myRooms = filtered.where((e) => e.users.any((u) => u.id == '0')).toList();

    // Others' rooms (othersRooms): conversations between trainers & users
    var othersRooms = filtered.where((e) => !e.users.any((u) => u.id == '0')).toList();

    final totalOthersUnreadCount = othersRooms.where((e) => e.isAdminUnread).length;

    // Apply local filter for both Support and Monitored rooms
    switch (state.filterType) {
      case RoomFilterType.all:
        break;
      case RoomFilterType.unread:
        myRooms = myRooms.where((e) => e.isNotRead).toList();
        othersRooms = othersRooms.where((e) => e.isAdminUnread).toList();
        break;
      case RoomFilterType.read:
        myRooms = myRooms.where((e) => !e.isNotRead).toList();
        othersRooms = othersRooms.where((e) => e.isAdminRead).toList();
        break;
      case RoomFilterType.groups:
        myRooms = myRooms.where((e) => e.isGroup).toList();
        othersRooms = othersRooms.where((e) => e.isGroup).toList();
        break;
      case RoomFilterType.direct:
        myRooms = myRooms.where((e) => e.isDirect).toList();
        othersRooms = othersRooms.where((e) => e.isDirect).toList();
        break;
    }

    emit(
      state.copyWith(
        result: filtered,
        myRooms: myRooms,
        othersRooms: othersRooms,
        totalOthersUnreadCount: totalOthersUnreadCount,
        statuses: CubitStatuses.done,
      ),
    );
  }

  void setFilter(RoomFilterType filterType) {
    if (state.filterType == filterType) return;
    emit(state.copyWith(filterType: filterType));
    processAndEmitRooms();
  }

  /// Marks a monitored/spectator room as read by the admin using a single
  /// Firestore write (`metadata.adminLastReadAt`). Skips the write entirely
  /// if the room is already read by the admin.
  Future<void> markMonitoredRoomAsRead(types.Room room) async {
    if (room.isSupport || !room.isAdminUnread) return;
    final readAt = math.max(DateTime.now().millisecondsSinceEpoch, room.lastActivityAt);
    final updatedMetadata = Map<String, dynamic>.from(room.metadata ?? {});
    updatedMetadata['adminLastReadAt'] = readAt;
    final updatedRoom = room.copyWith(metadata: updatedMetadata);

    updateRoom(updatedRoom);
    if (updatedRoom.isGroup) {
      await ChatCacheManager.instance.saveGroupRoom(
        updatedRoom,
        userId: ChatCacheBoxes.allGroupRoomsKey,
      );
    } else {
      await ChatCacheManager.instance.saveDirectRoom(
        updatedRoom,
        userId: ChatCacheBoxes.allRoomsKey,
      );
    }

    final config = FirebaseChatCore.instance.config;
    final collection = updatedRoom.isGroup
        ? config.groupSessionRoomsCollection
        : config.roomsCollection;

    try {
      await FirebaseFirestore.instance
          .collection(collection)
          .doc(room.id)
          .update({'metadata.adminLastReadAt': readAt});
    } catch (e) {
      loggerObject.e('markMonitoredRoomAsRead error: ${room.id} - $e');
    }
  }

  /// Marks all unread monitored/spectator rooms as read by the admin using
  /// batched Firestore writes (`metadata.adminLastReadAt`).
  Future<int> markAllMonitoredRoomsAsRead() async {
    final unreadRooms = _rawRooms
        .where(
          (r) =>
              !r.isDeleted &&
              r.users.isNotEmpty &&
              !r.users.any((u) => u.id == '-1') &&
              !r.isSupport &&
              r.isAdminUnread,
        )
        .toList();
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
      if (updatedRoom.isGroup) {
        await ChatCacheManager.instance.saveGroupRoom(
          updatedRoom,
          userId: ChatCacheBoxes.allGroupRoomsKey,
        );
      } else {
        await ChatCacheManager.instance.saveDirectRoom(
          updatedRoom,
          userId: ChatCacheBoxes.allRoomsKey,
        );
      }
    }

    final config = FirebaseChatCore.instance.config;
    const chunkSize = 400;
    try {
      for (var i = 0; i < updatedRooms.length; i += chunkSize) {
        final batch = FirebaseFirestore.instance.batch();
        final end = math.min(i + chunkSize, updatedRooms.length);
        for (var j = i; j < end; j++) {
          final room = updatedRooms[j];
          final collection = room.isGroup
              ? config.groupSessionRoomsCollection
              : config.roomsCollection;
          batch.update(
            FirebaseFirestore.instance.collection(collection).doc(room.id),
            {'metadata.adminLastReadAt': room.adminLastReadAt},
          );
        }
        await batch.commit();
      }
    } catch (e) {
      loggerObject.e('markAllMonitoredRoomsAsRead error: $e');
    }

    return updatedRooms.length;
  }

  types.Room? findRoomById(String roomId) {
    return _rawRooms.firstWhereOrNull((e) => e.id == roomId);
  }

  types.Room? findDirectRoomWithUser(String otherUserId, {String? currentUserId}) {
    final myId = currentUserId ?? FirebaseChatCore.instance.currentUserId;
    return _rawRooms.firstWhereOrNull(
      (room) =>
          room.isDirect &&
          !room.isDeleted &&
          room.users.any((u) => u.id == myId) &&
          room.users.any((u) => u.id == otherUserId),
    );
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

  Future<void> deleteRoom(String id) async {
    try {
      await FirebaseChatCore.instance.deleteRoom(id);
    } catch (e) {
      loggerObject.e('deleteRoom error: $id - $e');
    }
  }

  @override
  Future<void> close() async {
    await state.stream?.cancel();
    return super.close();
  }
}
