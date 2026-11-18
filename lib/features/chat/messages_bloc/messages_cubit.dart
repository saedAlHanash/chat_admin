import 'dart:async';

import 'package:chat_lib/chat_lib.dart';
import 'package:chat_lib/chat_lib.dart' as types;
import 'package:m_cubit/m_cubit.dart';

part 'messages_state.dart';

class MessagesCubit extends MCubit<MessagesInitial> {
  MessagesCubit() : super(MessagesInitial.initial());

  StreamSubscription<List<types.Message>>? _messagesSubscription;
  String? _activeRoomId;
  int _sessionCounter = 0;
  int? _activeSessionId;

  @override
  String get nameCache => (state.request as types.Room?)?.id ?? '';

  @override
  String get filter => (state.request as types.Room?)?.id ?? '';

  @override
  bool get withSupperFilet => false;

  /// Starts streaming messages for [room] and returns a unique monotonic
  /// session token to pass to [cancelStream] when the owning page disposes.
  int getChatRoomMessage(types.Room room) {
    final sessionId = ++_sessionCounter;
    _activeSessionId = sessionId;
    _activeRoomId = room.id;
    emit(state.copyWith(request: room, statuses: CubitStatuses.loading, result: const []));
    unawaited(messages(room, sessionId: sessionId));
    return sessionId;
  }

  /// Returns a stream of messages from Firebase for a given room.
  Future<void> messages(types.Room room, {int? sessionId}) async {
    final effectiveSessionId = sessionId ?? (++_sessionCounter);
    if (sessionId == null) {
      _activeSessionId = effectiveSessionId;
      _activeRoomId = room.id;
    }

    final previousSub = _messagesSubscription ?? state.stream;
    _messagesSubscription = null;
    await previousSub?.cancel();

    if (_activeSessionId != effectiveSessionId || isClosed) return;

    final stream = FirebaseChatCore.instance.getMessagesStream(roomId: room.id).listen((messages) {
      if (_activeSessionId != effectiveSessionId || isClosed) return;
      emit(state.copyWith(result: messages, statuses: CubitStatuses.done));
    });

    _messagesSubscription = stream;
    emit(state.copyWith(stream: stream));
  }

  /// Cancels the active messages listener and resets state safely.
  /// When [sessionId] is passed (e.g. from ChatPage.dispose), only cancels if
  /// that session is still active so a disposing route cannot cancel a newer
  /// chat session (even when re-opening the same room).
  Future<void> cancelStream({int? sessionId}) async {
    if (sessionId != null && _activeSessionId != sessionId) return;

    _activeSessionId = null;
    _activeRoomId = null;
    final sub = _messagesSubscription ?? state.stream;
    _messagesSubscription = null;
    await sub?.cancel();

    if (!isClosed) {
      emit(MessagesInitial.initial());
    }
  }

  Future<void> deleteMessage(String messageId) async {
    final roomId = _activeRoomId ?? (state.request as types.Room?)?.id;
    if (roomId == null || roomId.isEmpty) return;
    await FirebaseChatCore.instance.deleteMessage(messageId, roomId);
  }

  @override
  Future<void> close() async {
    _activeSessionId = null;
    _activeRoomId = null;
    final sub = _messagesSubscription ?? state.stream;
    _messagesSubscription = null;
    await sub?.cancel();
    return super.close();
  }
}
