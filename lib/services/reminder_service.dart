// SERVICE: Pengingat H-1 (PB-09)
// Pengingat dijadwalkan langsung di perangkat (notifikasi lokal), sehingga
// tetap muncul walau aplikasi ditutup atau ponsel sedang offline, dan tidak
// butuh server pengirim push. Daftar pengingat dihitung ulang setiap kali
// milestone atau jadwal bimbingan berubah.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/consultation.dart';
import '../models/milestone.dart';

class Reminder {
  final int id;
  final String title;
  final String body;
  final DateTime at;

  const Reminder(
      {required this.id,
      required this.title,
      required this.body,
      required this.at});
}

/// Jam pengingat tenggat milestone pada H-1.
const reminderHour = 9;

/// iOS hanya menyimpan 64 notifikasi terjadwal; sisakan ruang.
const maxScheduledReminders = 60;

/// ID notifikasi yang tetap untuk kunci yang sama (FNV-1a, 31 bit), agar
/// pengingat yang sama tidak terjadwal dua kali.
int stableReminderId(String key) {
  var h = 0x811c9dc5;
  for (final c in key.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h & 0x7FFFFFFF;
}

String _firstAgendaItem(String agenda) {
  for (final raw in agenda.split('\n')) {
    final line = raw.replaceFirst(RegExp(r'^\s*(\d+[.)]|[-•])\s*'), '').trim();
    if (line.isNotEmpty) return line;
  }
  return '';
}

/// Pengingat H-1 untuk milestone yang belum selesai (pukul 09.00 sehari
/// sebelum tenggat) dan bimbingan yang belum selesai (24 jam sebelum sesi).
/// Yang waktunya sudah lewat tidak dijadwalkan.
List<Reminder> buildReminders({
  required List<Milestone> milestones,
  required List<Consultation> consultations,
  required DateTime now,
  int limit = maxScheduledReminders,
}) {
  final out = <Reminder>[];
  for (final m in milestones) {
    if (m.status == MilestoneStatus.done) continue;
    final d = m.dueDate;
    final at = DateTime(d.year, d.month, d.day - 1, reminderHour);
    if (!at.isAfter(now)) continue;
    out.add(Reminder(
      id: stableReminderId('m:${m.id}'),
      title: 'Besok tenggat ${m.chapter} ⏰',
      body: '${m.title}. Cicil sedikit hari ini supaya tidak menumpuk.',
      at: at,
    ));
  }
  for (final c in consultations) {
    if (c.completed) continue;
    final at = c.scheduledAt.subtract(const Duration(days: 1));
    if (!at.isAfter(now)) continue;
    final time = DateFormat('HH:mm').format(c.scheduledAt);
    final item = _firstAgendaItem(c.agenda);
    out.add(Reminder(
      id: stableReminderId('c:${c.id}'),
      title: 'Besok bimbingan pukul $time 📅',
      body: item.isEmpty
          ? 'Siapkan agenda dan draf untuk ${c.supervisorName}.'
          : 'Agenda pertama: $item',
      at: at,
    ));
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(limit).toList();
}

/// Penjadwal notifikasi. Dibuat sebagai antarmuka agar test tidak butuh
/// plugin native.
abstract class ReminderScheduler {
  Future<void> init();
  Future<bool> requestPermission();
  Future<void> replaceAll(List<Reminder> reminders);

  /// Satu pengingat contoh, tidak ikut terhapus oleh [replaceAll].
  Future<void> scheduleSample(Reminder reminder);
}

/// Id tetap untuk pengingat contoh dari Pengaturan Notifikasi.
const sampleReminderId = 1;

/// Untuk test dan mode tanpa notifikasi: hanya mencatat jadwal terakhir.
class MemoryReminderScheduler implements ReminderScheduler {
  List<Reminder> scheduled = const [];
  final samples = <Reminder>[];
  bool granted;
  int permissionRequests = 0;

  MemoryReminderScheduler({this.granted = true});

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return granted;
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders) async =>
      scheduled = List.unmodifiable(reminders);

  @override
  Future<void> scheduleSample(Reminder reminder) async => samples.add(reminder);
}

/// Notifikasi lokal lewat flutter_local_notifications (Android & iOS).
class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'pengingat_h1',
      'Pengingat H-1',
      channelDescription:
          'Pengingat sehari sebelum tenggat milestone dan jadwal bimbingan',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Izin diminta saat pengguna pertama kali menjadwalkan sesuatu,
          // bukan saat aplikasi baru dibuka.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notifikasi lokal tidak tersedia: $e');
    }
  }

  @override
  Future<bool> requestPermission() async {
    await init();
    if (!_ready) return false;
    try {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(
                alert: true, badge: true, sound: true) ??
            false;
      }
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (e) {
      debugPrint('Gagal meminta izin notifikasi: $e');
      return false;
    }
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    await init();
    if (!_ready) return;
    try {
      // Pengingat contoh dibiarkan supaya tidak hilang saat data berubah.
      for (final p in await _plugin.pendingNotificationRequests()) {
        if (p.id != sampleReminderId) await _plugin.cancel(id: p.id);
      }
      for (final r in reminders) {
        await _schedule(r);
      }
    } catch (e) {
      debugPrint('Gagal menjadwalkan pengingat: $e');
    }
  }

  @override
  Future<void> scheduleSample(Reminder reminder) async {
    await init();
    if (!_ready) return;
    try {
      await _schedule(reminder);
    } catch (e) {
      debugPrint('Gagal menjadwalkan pengingat contoh: $e');
    }
  }

  Future<void> _schedule(Reminder r) => _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        // Waktu absolut (UTC) agar tidak bergantung pada zona perangkat.
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
}
