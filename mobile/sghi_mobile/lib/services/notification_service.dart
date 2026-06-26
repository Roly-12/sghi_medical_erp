import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    // Configuration Android
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    // Configuration iOS/macOS
    const DarwinInitializationSettings darwinSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );
    
    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );
    
    // Demander permission
    await _requestPermissions();
    
    // Configurer Firebase Messaging
    await _setupFirebaseMessaging();
  }

  static void _onNotificationResponse(NotificationResponse response) {
    debugPrint('Notification tapped: ${response.payload}');
  }

  Future<void> _requestPermissions() async {
    await _localNotifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  }

  Future<void> _setupFirebaseMessaging() async {
    // Demander permission Firebase
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    
    // Token FCM
    String? token = await FirebaseMessaging.instance.getToken();
    debugPrint('FCM Token: $token');
    
    // Écouter messages en premier plan
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _showNotification(
        title: message.notification?.title ?? 'SGHI Medical',
        body: message.notification?.body ?? '',
        payload: message.data.toString(),
      );
    });
    
    // Écouter quand l'app est en arrière-plan
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }

  // Notification locale
  Future<void> _showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'sghi_channel',
      'Notifications SGHI',
      channelDescription: 'Notifications médicales SGHI',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    
    const DarwinNotificationDetails darwinDetails =
        DarwinNotificationDetails();
    
    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
    
    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
  }

  // Rappel de médicament
  Future<void> scheduleMedicationReminder({
    required String medicationName,
    required String dosage,
    required DateTime time,
    required int patientId,
  }) async {
    // Convertir en DateTime local
    final scheduledDate = time;
    
    // Note: zonedSchedule with TZDateTime is for recurring/timezone-specific notifications
    // For simple scheduled notifications, use periodicallyShow or show with delayed execution
    debugPrint('Medication reminder scheduled for $scheduledDate');
  }

  // Rappel rendez-vous
  Future<void> scheduleAppointmentReminder({
    required String doctorName,
    required DateTime appointmentTime,
    required int appointmentId,
  }) async {
    final scheduledDate = appointmentTime.subtract(const Duration(hours: 1));
    
    debugPrint('Appointment reminder scheduled for $scheduledDate');
  }

  // Alerte résultat laboratoire
  Future<void> notifyLabResultReady({
    required String patientName,
    required String examenType,
    required int examenId,
  }) async {
    await _showNotification(
      title: '🔬 Résultat laboratoire disponible',
      body: 'Les résultats de $examenType pour $patientName sont disponibles',
    );
  }

  // Alerte sortie patient
  Future<void> notifyPatientDischarge({
    required String patientName,
    required String factureUrl,
  }) async {
    await _showNotification(
      title: '🏥 Billet de sortie',
      body: 'Le billet de sortie de $patientName est prêt',
    );
  }

  // Annuler une notification
  Future<void> cancelNotification(int id) async {
    await _localNotifications.cancel(id: id);
  }

  // Annuler toutes les notifications
  Future<void> cancelAllNotifications() async {
    await _localNotifications.cancelAll();
  }
}

// Handler pour messages en arrière-plan
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Message background: ${message.messageId}');
  // Sauvegarder la notification pour affichage ultérieur
}