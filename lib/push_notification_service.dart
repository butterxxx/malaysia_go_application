import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'database/database_link.dart';

// ============================================================
// BACKGROUND FCM HANDLER
//
// Must stay at top level.
// Android may call this while the app is in the background.
// ============================================================
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
    RemoteMessage message,
    ) async {
  await Firebase.initializeApp();
}

class PushNotificationService {
  PushNotificationService._();

  static final FirebaseMessaging _messaging =
      FirebaseMessaging.instance;

  static final FlutterLocalNotificationsPlugin
  _localNotifications =
  FlutterLocalNotificationsPlugin();

  static StreamSubscription<String>?
  _tokenRefreshSubscription;

  static StreamSubscription<RemoteMessage>?
  _foregroundMessageSubscription;

  static StreamSubscription<RemoteMessage>?
  _messageOpenedSubscription;

  static GlobalKey<NavigatorState>?
  _navigatorKey;

  static bool _initialized = false;

  static String? _currentToken;
  static String? _registeredUserId;

  // ============================================================
  // MINI CHALLENGE NOTIFICATION TAP EVENT
  //
  // The reward popup must appear ONLY after the user taps the
  // approval notification. The event is kept in memory as a
  // pending value too, so a tap that launches a terminated app
  // is not lost before UserNotificationListener is mounted.
  // ============================================================

  static final StreamController<Map<String, dynamic>>
      _miniChallengeTapController =
      StreamController<Map<String, dynamic>>.broadcast();

  static Map<String, dynamic>? _pendingMiniChallengeTap;

  static Stream<Map<String, dynamic>>
      get miniChallengeTapStream =>
          _miniChallengeTapController.stream;

  static Map<String, dynamic>?
      consumePendingMiniChallengeTap() {
    final Map<String, dynamic>? pending =
        _pendingMiniChallengeTap;

    _pendingMiniChallengeTap = null;

    return pending;
  }

  // ============================================================
  // ANDROID NOTIFICATION CHANNEL
  // ============================================================

  static const AndroidNotificationChannel
  _approvalChannel =
  AndroidNotificationChannel(
    'mini_challenge_approval',
    'Mini Challenge Approval',
    description:
    'Notifications for approved Mini Challenge submissions.',
    importance: Importance.high,
  );

  // ============================================================
  // INITIALIZE
  // ============================================================

  static Future<void> initialize({
    required GlobalKey<NavigatorState>
    navigatorKey,
  }) async {
    if (_initialized) {
      _navigatorKey = navigatorKey;
      return;
    }

    _navigatorKey = navigatorKey;

    // --------------------------------------------------------
    // FIREBASE
    // --------------------------------------------------------
    await Firebase.initializeApp();

    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );

    // --------------------------------------------------------
    // LOCAL NOTIFICATION INITIALIZATION
    //
    // FCM automatically shows notification messages while the
    // app is backgrounded/terminated.
    //
    // flutter_local_notifications is used here so foreground
    // FCM messages can also appear as a normal phone notification.
    // --------------------------------------------------------
    const AndroidInitializationSettings
    androidSettings =
    AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const DarwinInitializationSettings
    iosSettings =
    DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings settings =
    InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse:
      _handleLocalNotificationTap,
    );

    final AndroidFlutterLocalNotificationsPlugin?
    android =
    _localNotifications
        .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await android?.createNotificationChannel(
      _approvalChannel,
    );

    // --------------------------------------------------------
    // PERMISSION
    // --------------------------------------------------------
    await _requestPermission();

    // --------------------------------------------------------
    // TOKEN
    // --------------------------------------------------------
    try {
      _currentToken =
      await _messaging.getToken();
    } catch (e) {
      debugPrint(
        'FCM GET TOKEN ERROR: $e',
      );
    }

    // Token can change after reinstall / refresh.
    _tokenRefreshSubscription =
        _messaging.onTokenRefresh.listen(
              (String token) {
            _currentToken = token;

            syncCurrentUserToken();
          },
          onError: (
              Object error,
              StackTrace stackTrace,
              ) {
            debugPrint(
              'FCM TOKEN REFRESH ERROR: $error',
            );
          },
        );

    // --------------------------------------------------------
    // FOREGROUND MESSAGE
    // --------------------------------------------------------
    _foregroundMessageSubscription =
        FirebaseMessaging.onMessage.listen(
              (RemoteMessage message) {
            _showForegroundNotification(
              message,
            );
          },
        );

    // --------------------------------------------------------
    // USER TAPS SYSTEM PUSH WHILE APP IS BACKGROUNDED
    // --------------------------------------------------------
    _messageOpenedSubscription =
        FirebaseMessaging
            .onMessageOpenedApp
            .listen(
          _handleRemoteMessageTap,
        );

    // --------------------------------------------------------
    // APP WAS TERMINATED AND USER OPENED IT BY TAPPING PUSH
    // --------------------------------------------------------
    final RemoteMessage? initialMessage =
    await _messaging.getInitialMessage();

    if (initialMessage != null) {
      WidgetsBinding.instance
          .addPostFrameCallback(
            (_) {
          _handleRemoteMessageTap(
            initialMessage,
          );
        },
      );
    }

    _initialized = true;

    // If an account is already logged in, register this device.
    await syncCurrentUserToken();
  }

  // ============================================================
  // PERMISSION
  // ============================================================

  static Future<void>
  _requestPermission() async {
    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      final AndroidFlutterLocalNotificationsPlugin?
      android =
      _localNotifications
          .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      await android
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint(
        'NOTIFICATION PERMISSION ERROR: $e',
      );
    }
  }

  // ============================================================
  // SAVE CURRENT USER TOKEN INTO SUPABASE
  // ============================================================

  static Future<void>
  syncCurrentUserToken() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    if (user == null) {
      return;
    }

    try {
      String? token =
          _currentToken;

      token ??=
      await _messaging.getToken();

      if (token == null ||
          token.trim().isEmpty) {
        debugPrint(
          'FCM TOKEN IS EMPTY.',
        );
        return;
      }

      _currentToken = token;

      final String platform =
      Platform.isAndroid
          ? 'android'
          : Platform.isIOS
          ? 'ios'
          : 'other';

      // SECURITY DEFINER RPC:
      // Supabase decides the user_id from auth.uid().
      // The client never sends a different user id.
      await DatabaseLink.client.rpc(
        'register_user_push_token',
        params: {
          'p_token':
          token,
          'p_platform':
          platform,
        },
      );

      _registeredUserId =
          user.id;

      debugPrint(
        'FCM TOKEN REGISTERED FOR USER: ${user.id}',
      );
    } catch (e) {
      debugPrint(
        'SYNC FCM TOKEN ERROR: $e',
      );
    }
  }

  // ============================================================
  // SIGN OUT
  // ============================================================
  //
  // IMPORTANT:
  // If you have a normal Logout button, call
  // unregisterCurrentDeviceBeforeSignOut() BEFORE auth.signOut().
  //
  // main.dart may still call handleSignedOut() after Supabase emits
  // signedOut; at that point there is no authenticated JWT anymore,
  // so this method only clears the local account link safely.
  // ============================================================

  static Future<void>
  unregisterCurrentDeviceBeforeSignOut() async {
    final user =
        DatabaseLink.client.auth.currentUser;

    final String? token =
        _currentToken;

    if (user == null ||
        token == null ||
        token.trim().isEmpty) {
      return;
    }

    try {
      await DatabaseLink.client.rpc(
        'remove_current_user_push_token',
        params: {
          'p_token': token,
        },
      );
    } catch (e) {
      debugPrint(
        'REMOVE CURRENT FCM TOKEN ERROR: $e',
      );
    } finally {
      _registeredUserId = null;
    }
  }

  static Future<void>
  handleSignedOut() async {
    _registeredUserId = null;
  }

  // ============================================================
  // FOREGROUND SYSTEM NOTIFICATION
  // ============================================================

  static Future<void>
  _showForegroundNotification(
      RemoteMessage message,
      ) async {
    final RemoteNotification?
    notification =
        message.notification;

    final String title =
        notification?.title ??
            message.data['title']
                ?.toString() ??
            'Malaysia GO';

    final String body =
        notification?.body ??
            message.data['body']
                ?.toString() ??
            '';

    if (body.trim().isEmpty) {
      return;
    }

    const AndroidNotificationDetails
    androidDetails =
    AndroidNotificationDetails(
      'mini_challenge_approval',
      'Mini Challenge Approval',
      channelDescription:
      'Notifications for approved Mini Challenge submissions.',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const DarwinNotificationDetails
    iosDetails =
    DarwinNotificationDetails();

    const NotificationDetails details =
    NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final Map<String, dynamic> tapData =
        <String, dynamic>{
      ...message.data,
      'type':
          message.data['type']
              ?.toString() ??
          '',
      'title': title,
      'body': body,
    };

    final String payload =
        jsonEncode(tapData);

    await _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
  }

  // ============================================================
  // NOTIFICATION TAP
  //
  // Correct Mini Challenge flow:
  // Admin approves -> phone notification -> user taps notification
  // -> UserNotificationListener shows badge + points popup.
  // ============================================================

  static void _handleRemoteMessageTap(
    RemoteMessage message,
  ) {
    _bringAppToRoot();

    _dispatchMiniChallengeTap(
      Map<String, dynamic>.from(
        message.data,
      ),
    );
  }

  static void _handleLocalNotificationTap(
    NotificationResponse response,
  ) {
    _bringAppToRoot();

    final String raw =
        response.payload?.trim() ?? '';

    if (raw.isEmpty) {
      return;
    }

    try {
      final dynamic decoded =
          jsonDecode(raw);

      if (decoded is Map) {
        _dispatchMiniChallengeTap(
          Map<String, dynamic>.from(
            decoded,
          ),
        );
        return;
      }
    } catch (_) {
      // Backward compatibility with an older payload that stored
      // only the notification type string.
    }

    _dispatchMiniChallengeTap(
      <String, dynamic>{
        'type': raw,
      },
    );
  }

  static void _dispatchMiniChallengeTap(
    Map<String, dynamic> data,
  ) {
    final String type =
        data['type']
            ?.toString()
            .trim()
            .toLowerCase() ??
        '';

    if (type !=
        'mini_challenge_approved') {
      return;
    }

    final Map<String, dynamic> event =
        Map<String, dynamic>.from(
      data,
    );

    _pendingMiniChallengeTap =
        event;

    _miniChallengeTapController.add(
      event,
    );
  }

  static void _bringAppToRoot() {
    final NavigatorState? navigator =
        _navigatorKey?.currentState;

    if (navigator == null) {
      return;
    }

    navigator.popUntil(
      (Route<dynamic> route) =>
          route.isFirst,
    );
  }

  // ============================================================
  // OPTIONAL CLEANUP
  // ============================================================

  static Future<void> dispose() async {
    await _tokenRefreshSubscription
        ?.cancel();

    await _foregroundMessageSubscription
        ?.cancel();

    await _messageOpenedSubscription
        ?.cancel();

    _tokenRefreshSubscription = null;
    _foregroundMessageSubscription = null;
    _messageOpenedSubscription = null;

    _initialized = false;
  }
}
