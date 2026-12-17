// VIEWMODEL: ReminderViewModel (PB-09)
// Menjaga jadwal pengingat H-1 tetap sesuai data: setiap kali milestone atau
// jadwal bimbingan berubah (termasuk dari perangkat lain lewat Firestore),
// daftar pengingat dihitung ulang dan dijadwalkan ulang di perangkat.
// Pengaturan aktif/nonaktif dan status izin disimpan di SharedPreferences.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/reminder_service.dart';
import 'consultation_viewmodel.dart';
import 'timeline_viewmodel.dart';

class ReminderViewModel extends ChangeNotifier {
  static const _enabledKey = 'reminders_enabled';
  static const _askedKey = 'reminders_permission_asked';

  final ReminderScheduler _scheduler;
  final TimelineViewModel _milestones;
  final ConsultationViewModel _consultations;
  final DateTime Function() _clock;

  bool _enabled = true;
  bool _asked = false;
  bool? _granted;
  bool _pending = false;
  bool _disposed = false;

  ReminderViewModel(this._scheduler, this._milestones, this._consultations,
      {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now {
    _milestones.addListener(_reschedule);
    _consultations.addListener(_reschedule);
    unawaited(_load());
  }

  bool get enabled => _enabled;

  /// null = belum pernah ditanyakan di sesi ini.
  bool? get permissionGranted => _granted;

  /// Pengingat yang akan muncul, untuk ditampilkan di pengaturan.
  List<Reminder> get upcoming => _enabled
      ? buildReminders(
          milestones: _milestones.allMilestones,
          consultations: _consultations.allConsultations,
          now: _clock(),
        )
      : const [];

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_enabledKey) ?? true;
      _asked = prefs.getBool(_askedKey) ?? false;
    } catch (e) {
      debugPrint('Gagal membaca pengaturan pengingat: $e');
    }
    await _scheduler.init();
    _reschedule();
  }

  /// Dipanggil setelah pengguna menambah milestone atau menjadwalkan
  /// bimbingan: izin notifikasi diminta sekali, pada saat yang relevan.
  Future<void> askPermissionOnce() async {
    if (_asked || !_enabled) return;
    _asked = true;
    await _savePref(_askedKey, true);
    _granted = await _scheduler.requestPermission();
    notifyListeners();
    _reschedule();
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    await _savePref(_enabledKey, value);
    if (value) {
      _asked = true;
      await _savePref(_askedKey, true);
      _granted = await _scheduler.requestPermission();
    }
    notifyListeners();
    _reschedule();
  }

  /// Pengingat contoh beberapa detik lagi, supaya mahasiswa bisa melihat
  /// bentuknya dan memastikan izin notifikasi sudah aktif.
  Future<bool> sendSample({Duration delay = const Duration(seconds: 5)}) async {
    if (_granted != true) {
      _asked = true;
      await _savePref(_askedKey, true);
      _granted = await _scheduler.requestPermission();
      notifyListeners();
    }
    if (_granted != true) return false;
    final next = upcoming.isEmpty ? null : upcoming.first;
    await _scheduler.scheduleSample(Reminder(
      id: sampleReminderId,
      title: next?.title ?? 'Contoh pengingat SkripsiKita 🔔',
      body: next?.body ??
          'Pengingat H-1 akan muncul seperti ini sebelum tenggat dan jadwal bimbingan.',
      at: _clock().add(delay),
    ));
    return true;
  }

  Future<void> _savePref(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (e) {
      debugPrint('Gagal menyimpan pengaturan pengingat: $e');
    }
  }

  /// Perubahan beruntun (mis. snapshot Firestore) digabung jadi satu
  /// penjadwalan ulang.
  void _reschedule() {
    if (_pending || _disposed) return;
    _pending = true;
    scheduleMicrotask(() {
      _pending = false;
      if (_disposed) return;
      unawaited(_scheduler.replaceAll(upcoming));
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _milestones.removeListener(_reschedule);
    _consultations.removeListener(_reschedule);
    super.dispose();
  }
}
