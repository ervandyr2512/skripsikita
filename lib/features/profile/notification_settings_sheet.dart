// VIEW: Pengaturan Notifikasi (PB-09)
// Menyalakan/mematikan pengingat H-1 dan menampilkan pengingat terdekat.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../viewmodels/reminder_viewmodel.dart';

void showNotificationSettingsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _NotificationSettingsSheet(),
  );
}

class _NotificationSettingsSheet extends StatelessWidget {
  const _NotificationSettingsSheet();

  Future<void> _sendSample(BuildContext context, ReminderViewModel vm) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await vm.sendSample();
    if (!ok || !context.mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(const SnackBar(
        content: Text(
            'Pengingat contoh muncul 5 detik lagi. Coba kembali ke layar utama ponsel.')));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ReminderViewModel>();
    final next = vm.upcoming.take(3).toList();
    final fmt = DateFormat('EEE, d MMM · HH:mm', 'id_ID');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Pengaturan Notifikasi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: vm.enabled,
            onChanged: (v) => vm.setEnabled(v),
            title: const Text('Pengingat H-1',
                style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text(
                'Sehari sebelum tenggat milestone (pukul 09.00) dan 24 jam sebelum jadwal bimbingan.'),
          ),
          if (vm.permissionGranted == false)
            Container(
              margin: const EdgeInsets.only(top: 4, bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                  'Izin notifikasi belum diberikan. Aktifkan notifikasi SkripsiKita lewat Pengaturan ponsel agar pengingat muncul.',
                  style: TextStyle(fontSize: 12, height: 1.4)),
            ),
          const SizedBox(height: 8),
          Text('PENGINGAT BERIKUTNYA',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          if (next.isEmpty)
            Text(
                vm.enabled
                    ? 'Belum ada. Pengingat dibuat otomatis dari milestone dan jadwal bimbingan.'
                    : 'Pengingat sedang dimatikan.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary))
          else
            ...next.map((r) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.notifications_active_outlined,
                          size: 18, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 13)),
                            Text(fmt.format(r.at),
                                style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                )),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: vm.enabled ? () => _sendSample(context, vm) : null,
              icon: const Icon(Icons.notifications_none_rounded),
              label: const Text('Coba pengingat'),
            ),
          ),
        ],
      ),
    );
  }
}
