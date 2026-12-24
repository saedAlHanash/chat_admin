class MyRoomObject {
  String roomId;
  bool isMemberInRoom;
  bool needToSendNotification;
  String fcmToken;
  String fcmTokenWeb;

  MyRoomObject({
    this.roomId = '',
    this.fcmToken = '',
    this.fcmTokenWeb = '',
    this.isMemberInRoom = false,
    this.needToSendNotification = true,
  });
}

class ChatNotification {
  String title;
  String body;
  String fcm;
  String fcmWeb;

  ChatNotification({
    required this.title,
    required this.body,
    this.fcm = '',
    this.fcmWeb = '',
  });

  Map<String, dynamic> toJson() {
    return {
      'body': body,
      'title': title,
      if (fcm.isNotEmpty) 'fcm_token[0]': fcm,
      if (fcmWeb.isNotEmpty) "fcm_token[${fcm.isEmpty ? '0' : '1'}]": fcmWeb,
    };
  }
}
