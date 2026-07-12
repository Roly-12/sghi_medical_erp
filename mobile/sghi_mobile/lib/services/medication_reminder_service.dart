import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Rappels médicamenteux locaux (complète FCM / `/mobile/push/pending`).
/// Non supporté sur Web — no-op sous Chrome.
class MedicationReminderService {
  MedicationReminderService._();
  static final instance = MedicationReminderService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get _supported => !kIsWeb;

  Future<void> init() async {
    if (!_supported || _ready) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
    );
    _ready = true;
  }

  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    if (!_supported) return;
    await init();
    final when = '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    await _plugin.show(
      id: id,
      title: title,
      body: '$body — rappel $when',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'sghi_medicaments',
          'Rappels médicaments',
          channelDescription: 'Rappels de prise médicamenteuse SGHI',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> cancel(int id) async {
    if (!_supported) return;
    await _plugin.cancel(id: id);
  }

  Future<void> cancelAll() async {
    if (!_supported) return;
    await _plugin.cancelAll();
  }
}
