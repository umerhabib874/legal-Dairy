import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// 1. Swapped to the modern library to fix the Gradle Namespace error
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:permission_handler/permission_handler.dart';

import 'navigator_services.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings
    );
    await _notificationsPlugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final String? taskId = response.payload;

        // When notification is clicked, navigate to /task and pass the taskId
        if (taskId != null && taskId.isNotEmpty) {
          debugPrint("Notification Clicked! Navigating to Task: $taskId");
          NavigationService.navigatorKey.currentState?.pushNamed(
              '/task',
              arguments: taskId
          );
        }
      },
    );
    // await _notificationsPlugin.initialize(
    //   settings,
    //   onDidReceiveNotificationResponse: (NotificationResponse response) {
    //     print("Notification Clicked: ${response.payload}");
    //   },
    // );

    tz.initializeTimeZones();
    try {
      // 1. Get the result as dynamic to bypass strict type checking
      dynamic zoneResult = await FlutterTimezone.getLocalTimezone();

      // 2. Determine if it's already a String or a TimezoneInfo object
      String zoneName = (zoneResult is String) ? zoneResult : zoneResult.name;

      tz.setLocalLocation(tz.getLocation(zoneName));
      print("DEBUG: Timezone set to $zoneName");
    } catch (e) {
      print("DEBUG: Timezone error: $e");
      tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
    }

    if (Platform.isAndroid) {
      await [
        Permission.notification,
        Permission.scheduleExactAlarm,
      ].request();

      // Recommended: Request to ignore battery optimizations for background reliability
      if (await Permission.ignoreBatteryOptimizations.isDenied) {
        await Permission.ignoreBatteryOptimizations.request();
      }
    }

    print("DEBUG: Service Initialized Successfully");
  }

  static Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    required String taskId,
  }) async {
    final tzScheduled = tz.TZDateTime.from(scheduledTime, tz.local);

    print("------- NOTIFICATION DEBUG -------");
    print("Device Time: ${DateTime.now()}");
    print("Scheduled (TZ Format): $tzScheduled");
    print("----------------------------------");

    if (tzScheduled.isBefore(tz.TZDateTime.now(tz.local))) {
      print("ERROR: Time is in the past. Skipping notification.");
      return;
    }

    final androidDetails = AndroidNotificationDetails(
      'task_channel',
      'Task Reminders',
      channelDescription: 'Notifications for your diary tasks',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(body),
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _notificationsPlugin.zonedSchedule(
      id,
      title,
      body,
      tzScheduled,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: taskId,
    );
  }

  static Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id);
  }
}