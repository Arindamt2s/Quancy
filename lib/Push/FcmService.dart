import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'package:quincy/Push/FirebaseOptions.dart';

/// Must be a top-level function (not inside a class) so it can run
/// when the app is in the background or terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('📩 Background message: ${message.messageId}');
}

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// Latest known FCM token (null until fetched).
  String? token;

  /// Fires whenever a push arrives while the app is running, or when the
  /// user opens the app from a notification. Screens listen to this
  /// (e.g. DashboardScreen re-syncs its APIs).
  final StreamController<RemoteMessage> _pushController =
      StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get onPushReceived => _pushController.stream;

  /// Notification that launched the app from a terminated state (if any).
  RemoteMessage? initialMessage;

  /// Call once from main() after Firebase.initializeApp().
  Future<String?> init() async {
    // Background / terminated message handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Ask for notification permission (iOS + Android 13+)
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint('🔔 Notification permission: ${settings.authorizationStatus}');

    // iOS: show notifications while the app is in the foreground
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    token = await getToken();

    // Token can change (reinstall, data cleared, token expiry)
    _messaging.onTokenRefresh.listen((newToken) {
      token = newToken;
      debugPrint('🔄 FCM token refreshed: $newToken');
      // TODO: send newToken to your backend / save in DBManager
    });

    // Message received while app is open
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('📨 Foreground message: ${message.notification?.title}');
      _pushController.add(message);
    });

    // User tapped a notification while app was in background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('👆 Notification tapped: ${message.data}');
      _pushController.add(message);
    });

    // App was closed and launched by tapping a notification.
    // (DashboardScreen already syncs on startup, so this is just stored.)
    initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('🚀 Opened from notification: ${initialMessage!.data}');
    }

    return token;
  }

  /// Returns the FCM token, or null if it couldn't be fetched.
  Future<String?> getToken() async {
    try {
      // iOS: Step 1 — wait for the APNs token from Apple
      // (AppDelegate passes it to Firebase), then Step 2 — get the FCM token.
      if (!kIsWeb && Platform.isIOS) {
        String? apns = await _messaging.getAPNSToken();
        for (var i = 0; apns == null && i < 15; i++) {
          debugPrint('⏳ Waiting for APNs token... (${i + 1})');
          await Future.delayed(const Duration(seconds: 1));
          apns = await _messaging.getAPNSToken();
        }
        if (apns == null) {
          debugPrint('⚠️ APNs token not available — check Xcode console for '
              '"APNs registration failed" message');
          return null;
        }
        debugPrint('🍏 APNs token (Dart): $apns');
      }

      final t = await _messaging.getToken().timeout(const Duration(seconds: 10));
      debugPrint('🔥 FCM token: $t');
      return t;
    } catch (e) {
      debugPrint('❌ Failed to get FCM token: $e');
      return null;
    }
  }
}