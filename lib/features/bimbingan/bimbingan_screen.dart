import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../models/models.dart';
import '../../shared/widgets/gradient_card.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/consultation_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';
import 'consultation_detail_sheet.dart';

class BimbinganScreen extends StatefulWidget {
  const BimbinganScreen({super.key});

  @override
  State<BimbinganScreen> createState() => _BimbinganScreenState();
}

class _BimbinganScreenState extends State<BimbinganScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final consultationVm = context.watch<ConsultationViewModel>();
    final upcoming = consultationVm.upcoming;
    final needsNotes = consultationVm.needsNotes;
    final scheduled = consultationVm.scheduled;
    final past = consultationVm.past;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bimbingan Hub'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textHint,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          tabs: const [
            Tab(text: 'Akan Datang'),
            Tab(text: 'Riwayat'),
          ],
        ),
      ),
      body: Column(
        children: [
          _buildSupervisorCard(context),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                upcoming.isEmpty
                    ? _buildList(upcoming, isUpcoming: true)
                    : _buildUpcoming(needsNotes, scheduled),
                _buildList(past, isUpcoming: false),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/schedule-consultation'),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.event_available_rounded, color: Colors.white),
        label: const Text('Jadwal Baru',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _buildSupervisorCard(BuildContext context) {
    final user = context.watch<AuthViewModel>().user!;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: GradientCard(
        gradient: AppColors.infoGradient,
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.person_rounded,
                  color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dosen Pembimbing',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.supervisorLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content:
                          Text('Chat dosen akan tersedia di rilis berikutnya')),
                );
              },
              icon: const Icon(Icons.chat_bubble_outline_rounded,
                  color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  // Rekomendasi UT #3: sesi yang sudah lewat tetapi belum dicatat
  // ditampilkan paling atas dengan tombol "Catat hasil bimbingan".
  Widget _buildUpcoming(
      List<Consultation> needsNotes, List<Consultation> scheduled) {
    Widget label(String t, Color c) => Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 4),
          child: Text(t,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: c)),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      children: [
        if (needsNotes.isNotEmpty) ...[
          label('PERLU DICATAT', AppColors.warning),
          ...needsNotes.map((c) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ConsultationCard(consultation: c),
              )),
          const SizedBox(height: 4),
        ],
        if (scheduled.isNotEmpty) ...[
          label('JADWAL MENDATANG', AppColors.textSecondary),
          ...scheduled.map((c) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ConsultationCard(consultation: c),
              )),
        ],
      ],
    );
  }

  Widget _buildList(List<Consultation> items, {required bool isUpcoming}) {
    if (items.isEmpty) {
      return EmptyState(
        icon: isUpcoming ? Icons.event_outlined : Icons.history_rounded,
        title: isUpcoming ? 'Belum ada jadwal' : 'Belum ada riwayat',
        subtitle: isUpcoming
            ? 'Jadwalkan sesi bimbingan dengan dosenmu.'
            : 'Sesi bimbingan yang sudah selesai akan tampil di sini.',
        actionLabel: isUpcoming ? 'Jadwalkan Sekarang' : null,
        onAction:
            isUpcoming ? () => context.push('/schedule-consultation') : null,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _ConsultationCard(consultation: items[i]),
    );
  }
}

class _ConsultationCard extends StatelessWidget {
  final Consultation consultation;
  const _ConsultationCard({required this.consultation});

  @override
  Widget build(BuildContext context) {
    final daysLeft = consultation.scheduledAt.difference(DateTime.now()).inDays;
    final needsNotes = consultation.needsNotes;
    final isToday = daysLeft == 0 && !consultation.completed && !needsNotes;
    final milestone = consultation.milestoneId == null
        ? null
        : context
            .watch<TimelineViewModel>()
            .allMilestones
            .where((m) => m.id == consultation.milestoneId)
            .firstOrNull;
    final timeFormat = DateFormat('HH:mm');
    final dayFormat = DateFormat('EEE, d MMM yyyy', 'id_ID');

    return Card(
      child: InkWell(
        onTap: () => showConsultationDetail(context, consultation),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: consultation.completed
                      ? const LinearGradient(
                          colors: [Color(0xFF10B981), Color(0xFF34D399)])
                      : needsNotes
                          ? AppColors.warningGradient
                          : isToday
                              ? const LinearGradient(colors: [
                                  Color(0xFFFB7185),
                                  Color(0xFFF472B6)
                                ])
                              : AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat('d', 'id_ID').format(consultation.scheduledAt),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    Text(
                      DateFormat('MMM', 'id_ID')
                          .format(consultation.scheduledAt)
                          .toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.access_time_rounded,
                            size: 12, color: AppColors.textHint),
                        const SizedBox(width: 4),
                        Text(
                          '${timeFormat.format(consultation.scheduledAt)} • ${consultation.durationMinutes} menit',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      consultation.agenda.split('\n').first,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dayFormat.format(consultation.scheduledAt),
                      style: TextStyle(fontSize: 11, color: AppColors.textHint),
                    ),
                    if (milestone != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.link_rounded,
                              size: 13, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${milestone.chapter} · ${milestone.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (needsNotes) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 34,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              showConsultationDetail(context, consultation),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.warning,
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            textStyle: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          icon: const Icon(Icons.edit_note_rounded,
                              color: Colors.white, size: 18),
                          label: const Text('Catat hasil bimbingan'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isToday)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'HARI INI',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: AppColors.accent,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              if (consultation.completed)
                const Icon(Icons.check_circle_rounded,
                    color: AppColors.success, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
