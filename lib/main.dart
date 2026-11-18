import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:fitness_admin_chat/core/api_manager/api_service.dart';
import 'package:fitness_admin_chat/services/chat_service/chat_service_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logger/logger.dart';
import 'package:m_cubit/caching_service/caching_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app/app_widget.dart';
import 'core/error/error_manager.dart';
import 'core/injection/injection_container.dart' as di;
import 'core/injection/injection_container.dart';
import 'core/util/shared_preferences.dart';
import 'features/chat/group_session_bloc/group_session_rooms_cubit.dart';
import 'features/chat/messages_bloc/messages_cubit.dart';
import 'features/chat/open_room_cubit/open_room_cubit.dart';
import 'features/chat/rooms_bloc/rooms_cubit.dart';
import 'features/chat/userss_bloc/users_bloc.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart';
import 'package:intl/date_symbol_data_local.dart';

//adb shell setprop debug.firebase.analytics.app com.slf.sadaf
FlutterLocalNotificationsPlugin? flutterLocalNotificationsPlugin;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  if (!kIsWeb) {
    await Note.initialize();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }
  await initializeDateFormatting('en', null);
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    ignoreUndefinedProperties: true,
  );

  await SharedPreferences.getInstance().then((value) {
    AppSharedPreference.init(value);
  });

  await requestPermission();
  await di.init();

  await CachingService.initial(
    onError: (state) => showErrorFromApi(state),
    version: 1,
    timeInterval: 120,
  );

  await ChatServiceCore.initFirebaseChat();

  if (!kIsWeb) {
    HttpOverrides.global = MyHttpOverrides();
  }
  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<UsersCubit>()),
        BlocProvider(create: (_) => sl<OpenRoomCubit>()),
        BlocProvider(create: (_) => sl<RoomsCubit>()),
        BlocProvider(create: (_) => sl<GroupSessionRoomsCubit>()),
        BlocProvider(create: (_) => sl<MessagesCubit>()),
      ],
      child: const MyApp(),
    ),
  );
}

Future<String> getFireToken() async {
  var cashedToken = AppSharedPreference.getFireToken();

  if (cashedToken.isNotEmpty) {
    return cashedToken;
  }

  String? token = await FirebaseMessaging.instance.getToken();

  if (token != null) AppSharedPreference.cashFireToken(token);

  Logger().d(token);

  return token ?? '';
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  final notification = message.notification;

  if (flutterLocalNotificationsPlugin == null) {
    Note.initialize();
  }
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  String title = '';
  String body = '';

  if (notification != null) {
    title = notification.title ?? '';
    body = notification.body ?? '';
  } else {
    title = message.data['title'] ?? '';
    body = message.data['body'] ?? '';
  }
  if (AppSharedPreference.getActiveNotification()) {
    Note.showBigTextNotification(title: title, body: body);
  }

  AppSharedPreference.addNotificationCount();
}

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) {
        return true;
      };
  }
}

class Note {
  static Future initialize() async {
    flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
    const androidInitialize = AndroidInitializationSettings('mipmap/ic_launcher');
    const iOSInitialize = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initializationsSettings = InitializationSettings(
      android: androidInitialize,
      iOS: iOSInitialize,
    );
    await flutterLocalNotificationsPlugin!.initialize(settings: initializationsSettings);
  }

  static Future showBigTextNotification({
    var id = 0,
    required String title,
    required String body,
    var payload,
  }) async {
    const androidPlatformChannelSpecifics = AndroidNotificationDetails(
      'Fitness',
      'Fitness Storm',
      playSound: true,
      styleInformation: BigTextStyleInformation(''),
      importance: Importance.max,
      priority: Priority.high,
    );

    const iOSDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const not = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSDetails,
    );

    await flutterLocalNotificationsPlugin?.show(
      id: (DateTime.now().millisecondsSinceEpoch ~/ 1000),
      title: title,
      body: body,
      notificationDetails: not,
    );
  }
}

Future<void> requestPermission() async {
  FirebaseMessaging messaging = FirebaseMessaging.instance;
  try {
    await messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
  } catch (e) {
    loggerObject.e('requestPermission: $e');
  }
}
