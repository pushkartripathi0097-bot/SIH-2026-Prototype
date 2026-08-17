import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _tokenSubscription;
  var _initialized = false;

  static const _channel = AndroidNotificationChannel(
    'scholarship_alerts',
    'Scholarship alerts',
    description: 'Deadlines, new scholarships and application updates.',
    importance: Importance.high,
  );

  Future<void> initializeForUser(String userId) async {
    if (!_initialized) {
      await _initializeLocalNotifications();
      FirebaseMessaging.onMessage.listen(_showForegroundMessage);
      _initialized = true;
    }

    await FirebaseMessaging.instance
        .requestPermission(alert: true, badge: true, sound: true);
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) await _saveToken(userId, token);
    await _tokenSubscription?.cancel();
    _tokenSubscription = FirebaseMessaging.instance.onTokenRefresh.listen(
      (token) => _saveToken(userId, token),
    );
  }

  Future<void> _initializeLocalNotifications() async {
    if (kIsWeb) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _local.initialize(settings: settings);
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  Future<void> _showForegroundMessage(RemoteMessage message) async {
    if (kIsWeb) return;
    final notification = message.notification;
    if (notification == null) return;
    await _local.show(
      id: notification.hashCode,
      title: notification.title ?? 'ScholarSetu',
      body: notification.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'scholarship_alerts',
          'Scholarship alerts',
          channelDescription:
              'Deadlines, new scholarships and application updates.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  Future<void> _saveToken(String userId, String token) {
    return FirebaseFirestore.instance.collection('students').doc(userId).set({
      'fcmTokens': FieldValue.arrayUnion([token]),
      'notificationsEnabled': true,
      'notificationTokenUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
