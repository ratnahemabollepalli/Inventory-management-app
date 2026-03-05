import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  // Initialize notification plugin
  Future<void> initialize() async {
    // Request permissions
    await _requestPermissions();

    // Initialize timezone
    tz_data.initializeTimeZones();

    // Android settings
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS settings
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    // Initialize both platforms
    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notificationsPlugin.initialize(initSettings);
  }

  // Request permissions for notifications
  Future<void> _requestPermissions() async {
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
  }

  // Show immediate notification
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'expiry_channel',
      'Expiry Notifications',
      channelDescription: 'Notifications for item expiry dates',
      importance: Importance.high,
      priority: Priority.high,
      ticker: 'ticker',
    );

    const DarwinNotificationDetails iosDetails =
        DarwinNotificationDetails();

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notificationsPlugin.show(
      id,
      title,
      body,
      platformDetails,
      payload: payload,
    );
  }

  // Schedule notification for expiry date
  Future<void> scheduleExpiryNotification({
    required int id,
    required String itemName,
    required DateTime expiryDate,
    required int daysBeforeReminder,
  }) async {
    // Calculate notification time (e.g., 7 days before expiry at 9 AM)
    final notificationDate = expiryDate.subtract(Duration(days: daysBeforeReminder));

    // Set to 9 AM on that day
    final scheduledDate = DateTime(
      notificationDate.year,
      notificationDate.month,
      notificationDate.day,
      9, 0, 0, // 9:00 AM
    );

    // Don't schedule if date is in the past
    if (scheduledDate.isBefore(DateTime.now())) {
      return;
    }

    // Convert to timezone
    final tzScheduledDate = tz.TZDateTime.from(scheduledDate, tz.local);

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'expiry_channel',
      'Expiry Notifications',
      channelDescription: 'Notifications for item expiry dates',
      importance: Importance.high,
      priority: Priority.high,
    );

    const DarwinNotificationDetails iosDetails =
        DarwinNotificationDetails();

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notificationsPlugin.zonedSchedule(
      id,
      '⚠️ Item Expiring Soon: $itemName',
      'Expires on ${DateFormat('MMM dd, yyyy').format(expiryDate)}',
      tzScheduledDate,
      platformDetails,
      androidAllowWhileIdle: true,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dateAndTime,
    );
  }

  // Schedule multiple reminder intervals
  Future<void> scheduleMultipleReminders({
    required int baseId,
    required String itemName,
    required DateTime expiryDate,
  }) async {
    // Schedule notifications at different intervals
    final reminders = [
      {'days': 30, 'message': '1 month remaining'},
      {'days': 14, 'message': '2 weeks remaining'},
      {'days': 7, 'message': '1 week remaining'},
      {'days': 3, 'message': '3 days remaining'},
      {'days': 1, 'message': 'Tomorrow is the last day!'},
    ];

    for (var reminder in reminders) {
      int daysBefore = reminder['days'] as int;

      if (daysBefore < 0) continue;

      await scheduleExpiryNotification(
        id: baseId * 100 + daysBefore,
        itemName: itemName,
        expiryDate: expiryDate,
        daysBeforeReminder: daysBefore,
      );
    }
  }

  // Cancel specific notification
  Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id);
  }

  // Cancel all notifications
  Future<void> cancelAll() async {
    await _notificationsPlugin.cancelAll();
  }

  // Check if notification permission is granted
  Future<bool> checkPermissions() async {
    return await _notificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.areNotificationsEnabled() ??
        false;
  }
}