import 'package:chat_lib/chat_lib.dart';
import 'package:chat_lib/chat_lib.dart' as types;
import 'package:collection/collection.dart';
import 'package:fitness_admin_chat/core/injection/injection_container.dart';
import 'package:fitness_admin_chat/features/chat/group_session_bloc/group_session_rooms_cubit.dart';
import 'package:fitness_admin_chat/features/chat/rooms_bloc/rooms_cubit.dart';
import 'package:fitness_admin_chat/services/chat_service/chat_service_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:m_cubit/m_cubit.dart';

part 'open_room_state.dart';

class OpenRoomCubit extends Cubit<OpenRoomInitial> {
  OpenRoomCubit() : super(OpenRoomInitial.initial());

  Future<types.Room?> _findExistingDirectRoom(String otherUserId) async {
    final currentUserId = FirebaseChatCore.instance.currentUserId;
    if (otherUserId.isEmpty || otherUserId == currentUserId) return null;

    final roomsCubit = sl<RoomsCubit>();
    final inMemory = roomsCubit.findDirectRoomWithUser(
      otherUserId,
      currentUserId: currentUserId,
    );
    if (inMemory != null) return inMemory;

    if (!roomsCubit.hasLoadedRooms) {
      final cachedRooms = await ChatCacheManager.instance.getCachedDirectRooms(
        userId: ChatCacheBoxes.allRoomsKey,
      );
      return cachedRooms.firstWhereOrNull(
        (room) =>
            room.isDirect &&
            !room.isDeleted &&
            room.users.any((u) => u.id == currentUserId) &&
            room.users.any((u) => u.id == otherUserId),
      );
    }

    return null;
  }

  Future<void> openRoom(types.User chatUser) async {
    emit(state.copyWith(statuses: CubitStatuses.loading, request: chatUser));

    final existingRoom = await _findExistingDirectRoom(chatUser.id);
    if (existingRoom != null) {
      emit(state.copyWith(statuses: CubitStatuses.done, result: existingRoom));
      return;
    }

    final room = await FirebaseChatCore.instance.createRoom(chatUser.id);
    emit(state.copyWith(statuses: CubitStatuses.done, result: room));
  }

  Future<void> openRoomByRoom(types.Room room) async {
    final myId = FirebaseChatCore.instance.currentUserId;
    final isNumericRoom = RegExp(r'^\d+$').hasMatch(room.id);
    if (isNumericRoom || room.type == RoomType.group) {
      final collectionName = isNumericRoom
          ? FirebaseChatCore.instance.config.groupSessionRoomsCollection
          : FirebaseChatCore.instance.config.roomsCollection;
      try {
        final memberDoc = await FirebaseFirestore.instance
            .collection('$collectionName/${room.id}/members')
            .doc(myId)
            .get();
        final memberData = memberDoc.data();
        final metadata = room.metadata ?? {};
        final userPermissions = metadata['userPermissions'] as Map<String, dynamic>? ?? {};
        final myPerms = userPermissions[myId] as Map<String, dynamic>? ?? {};
        bool isBanned = false;
        if (memberDoc.exists) {
          isBanned = memberData?['isBanned'] == true;
        } else {
          isBanned = myPerms['isBanned'] == true;
        }
        if (isBanned) {
          emit(state.copyWith(
            statuses: CubitStatuses.error,
            error: 'لقد تم حظرك من هذه المجموعة ولا يمكنك الدخول إليها',
          ));
          return;
        }
      } catch (_) {}
    }

    emit(state.copyWith(statuses: CubitStatuses.init));
    Future(() => emit(state.copyWith(statuses: CubitStatuses.done, result: room)));
  }

  Future<void> openRoomByUserId(String userId) async {
    emit(state.copyWith(statuses: CubitStatuses.loading));

    final existingRoom = await _findExistingDirectRoom(userId);
    if (existingRoom != null) {
      emit(state.copyWith(statuses: CubitStatuses.done, result: existingRoom));
      return;
    }

    final chatUser = await ChatServiceCore.getUser(userId);

    if (chatUser == null) {
      emit(state.copyWith(statuses: CubitStatuses.error));
      return;
    }

    final room = await FirebaseChatCore.instance.createRoom(chatUser.id);
    emit(state.copyWith(statuses: CubitStatuses.done, result: room));
  }

  Future<void> openGroupRoom(String roomId) async {
    emit(state.copyWith(statuses: CubitStatuses.loading));

    final existingGroup = sl<GroupSessionRoomsCubit>().findRoomById(roomId);
    if (existingGroup != null) {
      emit(state.copyWith(statuses: CubitStatuses.done, result: existingGroup));
      return;
    }

    final room = await FirebaseChatCore.instance.getRoomByRoomId(roomId);
    if (room != null) {
      emit(state.copyWith(statuses: CubitStatuses.done, result: room));
    } else {
      emit(state.copyWith(statuses: CubitStatuses.error, error: 'Group room not found'));
    }
  }
}
