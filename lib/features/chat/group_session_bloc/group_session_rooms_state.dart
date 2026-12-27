part of 'group_session_rooms_cubit.dart';

class GroupSessionRoomsInitial extends AbstractState<List<types.Room>> {
  final StreamSubscription? stream;
  final String search;
  final RoomFilterType filterType;
  final int unreadCount;

  const GroupSessionRoomsInitial({
    required super.result,
    super.statuses,
    super.request,
    super.error,
    this.stream,
    this.search = '',
    this.filterType = RoomFilterType.all,
    this.unreadCount = 0,
  });

  @override
  List<Object?> get props => [
        statuses,
        error,
        result,
        search,
        filterType,
        unreadCount,
        if (request != null) request,
        if (stream != null) stream,
      ];

  factory GroupSessionRoomsInitial.initial() {
    return const GroupSessionRoomsInitial(
      result: [],
      filterType: RoomFilterType.all,
      unreadCount: 0,
      statuses: CubitStatuses.init,
    );
  }

  GroupSessionRoomsInitial copyWith({
    CubitStatuses? statuses,
    List<types.Room>? result,
    String? error,
    String? search,
    RoomFilterType? filterType,
    int? unreadCount,
    StreamSubscription? stream,
  }) {
    return GroupSessionRoomsInitial(
      statuses: statuses ?? this.statuses,
      result: result ?? this.result,
      error: error ?? this.error,
      search: search ?? this.search,
      filterType: filterType ?? this.filterType,
      unreadCount: unreadCount ?? this.unreadCount,
      stream: stream ?? this.stream,
    );
  }
}
