// Pemilih tanggal Target Sidang yang dipakai ulang di Edit Profil dan
// tab Timeline, agar mahasiswa bisa mengubah target setelah registrasi.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';

/// Membuka date picker target sidang. Mengembalikan null jika dibatalkan.
Future<DateTime?> pickTargetDefenseDate(
    BuildContext context, DateTime current) {
  final today = DateUtils.dateOnly(DateTime.now());
  final first = today.add(const Duration(days: 1));
  final last = today.add(const Duration(days: 730));
  // initialDate harus berada di dalam rentang first..last.
  var initial = current;
  if (initial.isBefore(first)) initial = first;
  if (initial.isAfter(last)) initial = last;
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first,
    lastDate: last,
    helpText: 'Pilih target tanggal sidang',
    cancelText: 'Batal',
    confirmText: 'Pilih',
  );
}

/// Kotak yang bisa diketuk untuk memilih tanggal target sidang.
class TargetDefenseDateTile extends StatelessWidget {
  final DateTime date;
  final VoidCallback onTap;
  final bool showDaysLeft;

  const TargetDefenseDateTile({
    super.key,
    required this.date,
    required this.onTap,
    this.showDaysLeft = false,
  });

  @override
  Widget build(BuildContext context) {
    // Sama dengan perhitungan di Beranda (AuthViewModel.daysUntilDefense).
    final daysLeft = date.difference(DateTime.now()).inDays;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.05),
          border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.35), width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child:
                  Icon(Icons.flag_rounded, size: 20, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    showDaysLeft
                        ? 'Target Sidang • $daysLeft hari lagi'
                        : 'Ketuk untuk ubah tanggal',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(date),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ],
              ),
            ),
            Icon(Icons.edit_calendar_rounded,
                color: AppColors.primary, size: 22),
          ],
        ),
      ),
    );
  }
}
