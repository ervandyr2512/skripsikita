// Lembar detail bimbingan yang dipakai bersama oleh Bimbingan Hub, Beranda
// ("Langkah berikutnya"), dan Timeline (milestone terkait).
// Rekomendasi UT #3: catatan hasil bimbingan terhubung ke milestone.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../models/models.dart';
import '../../viewmodels/consultation_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';

Future<void> showConsultationDetail(BuildContext context, Consultation c) {
  final noteController = TextEditingController(text: c.notes ?? '');
  final timelineVm = context.read<TimelineViewModel>();
  final milestone = c.milestoneId == null
      ? null
      : timelineVm.allMilestones
          .where((m) => m.id == c.milestoneId)
          .firstOrNull;
  var markMilestoneDone = false;

  final title = c.completed
      ? 'Hasil Bimbingan'
      : c.needsNotes
          ? 'Catat Hasil Bimbingan'
          : 'Detail Bimbingan';

  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
                if (c.needsNotes) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.edit_note_rounded,
                            color: AppColors.warning, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Sesi ini sudah lewat. Catat poin revisi selagi masih ingat.',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _row(
                    Icons.calendar_today_rounded,
                    'Tanggal',
                    DateFormat('EEEE, d MMMM yyyy', 'id_ID')
                        .format(c.scheduledAt)),
                const SizedBox(height: 8),
                _row(Icons.access_time_rounded, 'Waktu',
                    '${DateFormat('HH:mm').format(c.scheduledAt)} • ${c.durationMinutes} menit'),
                const SizedBox(height: 8),
                _row(Icons.person_rounded, 'Dosen', c.supervisorName),
                if (milestone != null) ...[
                  const SizedBox(height: 8),
                  _row(Icons.link_rounded, 'Milestone',
                      '${milestone.chapter} · ${milestone.title}'),
                ],
                const SizedBox(height: 16),
                const Text('Agenda',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(c.agenda,
                      style: const TextStyle(fontSize: 13, height: 1.6)),
                ),
                const SizedBox(height: 16),
                const Text('Catatan Bimbingan',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                TextField(
                  controller: noteController,
                  maxLines: 4,
                  readOnly: c.completed,
                  decoration: InputDecoration(
                    hintText: c.completed
                        ? 'Tidak ada catatan'
                        : 'Tulis poin revisi dari dosen...',
                    fillColor: c.completed ? AppColors.bg : AppColors.surface,
                  ),
                ),
                if (!c.completed &&
                    milestone != null &&
                    milestone.status != MilestoneStatus.done)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: markMilestoneDone,
                    onChanged: (v) =>
                        setSheet(() => markMilestoneDone = v ?? false),
                    title: Text('Tandai milestone "${milestone.title}" selesai',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        'Centang jika dosen sudah menyetujui bagian ini.',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textSecondary)),
                  ),
                const SizedBox(height: 16),
                if (!c.completed)
                  ElevatedButton.icon(
                    onPressed: () {
                      final notes = noteController.text.trim();
                      if (c.needsNotes && notes.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Tulis catatan hasil bimbingan dulu, ya')),
                        );
                        return;
                      }
                      context
                          .read<ConsultationViewModel>()
                          .completeConsultation(c.id, notes);
                      if (markMilestoneDone && milestone != null) {
                        timelineVm.updateStatus(
                            milestone.id, MilestoneStatus.done);
                      }
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(milestone == null
                              ? 'Catatan bimbingan tersimpan ✨'
                              : 'Catatan tersimpan di milestone "${milestone.title}" ✨'),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    },
                    icon: const Icon(Icons.check_rounded, color: Colors.white),
                    label: Text(c.needsNotes
                        ? 'Simpan Catatan Bimbingan'
                        : 'Tandai Selesai & Simpan'),
                  )
                else
                  OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Tutup')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _row(IconData icon, String label, String value) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 16, color: AppColors.textSecondary),
      const SizedBox(width: 12),
      SizedBox(
        width: 76,
        child: Text(label,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
      ),
      Expanded(
          child: Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
    ],
  );
}
