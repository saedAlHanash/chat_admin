import 'dart:async';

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

    // Apply local filter (All vs Unread) for Support rooms only
    if (state.filterType == RoomFilterType.unread) {
      myRooms = myRooms.where((e) => e.isNotRead).toList();
    }

    emit(
      state.copyWith(
        result: filtered,
        myRooms: myRooms,
        othersRooms: othersRooms,
        statuses: CubitStatuses.done,
      ),
    );
  }

  void setFilter(RoomFilterType filterType) {
    if (state.filterType == filterType) return;
    emit(state.copyWith(filterType: filterType));
    processAndEmitRooms();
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
