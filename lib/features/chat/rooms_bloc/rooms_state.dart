part of 'rooms_cubit.dart';

enum RoomFilterType {
  all,
  unread,
  read,
  groups,
  direct,
}

extension AdminRoomReadExt on types.Room {
  int get adminLastReadAt {
    final value = metadata?['adminLastReadAt'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  int get lastActivityAt {
    final lastMsgAt = lastMessages?.firstOrNull?.createdAt;
    if (lastMsgAt != null && lastMsgAt > 0) return lastMsgAt;
    return updatedAt ?? 0;
  }

  bool get isAdminUnread {
    if (isSupport) return isNotRead;
    final lastAt = lastActivityAt;
    if (lastAt == 0) return false;
    return adminLastReadAt < lastAt;
  }

  bool get isAdminRead => !isAdminUnread;
}

class RoomsInitial extends AbstractState<List<types.Room>> {
  final StreamSubscription? stream;
  final String search;
  final RoomFilterType filterType;
  final List<types.Room> myRooms;
  final List<types.Room> othersRooms;
  final int totalOthersUnreadCount;

  const RoomsInitial({
    required super.result,
    super.statuses,
    super.request,
    super.error,
    this.stream,
    required this.myRooms,
    required this.othersRooms,
    this.search = '',
    this.filterType = RoomFilterType.all,
    this.totalOthersUnreadCount = 0,
  });

  bool? get mRequest => request as bool?;

  @override
  List<Object?> get props => [
        statuses,
        error,
        result,
        search,
        filterType,
        myRooms,
        othersRooms,
        totalOthersUnreadCount,
        if (request != null) request,
        if (stream != null) stream,
      ];

  factory RoomsInitial.initial() {
    return const RoomsInitial(
      result: [],
      myRooms: [],
      othersRooms: [],
      filterType: RoomFilterType.all,
      totalOthersUnreadCount: 0,
      statuses: CubitStatuses.init,
    );
  }

  bool get notRead {
    final room = myRooms.firstWhereOrNull((e) => e.isNotRead);
    return room != null;
  }

  int get unreadCount {
    return myRooms.where((e) => e.isNotRead).length;
  }

  int get othersUnreadCount {
    return totalOthersUnreadCount;
  }

  RoomsInitial copyWith({
    CubitStatuses? statuses,
    List<types.Room>? result,
    List<types.Room>? myRooms,
    List<types.Room>? othersRooms,
    String? error,
    String? search,
    RoomFilterType? filterType,
    int? totalOthersUnreadCount,
    bool? request,
    StreamSubscription? stream,
  }) {
    return RoomsInitial(
      statuses: statuses ?? this.statuses,
      result: result ?? this.result,
      error: error ?? this.error,
      search: search ?? this.search,
      filterType: filterType ?? this.filterType,
      totalOthersUnreadCount: totalOthersUnreadCount ?? this.totalOthersUnreadCount,
      request: request ?? this.request,
      myRooms: myRooms ?? this.myRooms,
      othersRooms: othersRooms ?? this.othersRooms,
      stream: stream ?? this.stream,
    );
  }
}

