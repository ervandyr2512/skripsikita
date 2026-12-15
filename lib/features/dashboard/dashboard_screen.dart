// VIEW: DashboardScreen
// Menggunakan Consumer multi-VM untuk membaca state dari berbagai ViewModel.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../models/milestone.dart';
import '../../models/mood_log.dart';
import '../../models/user_profile.dart';
import '../../shared/widgets/feature_tour_overlay.dart';
import '../../shared/widgets/gradient_card.dart';
import '../../shared/widgets/mascot.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/consultation_viewmodel.dart';
import '../bimbingan/consultation_detail_sheet.dart';
import '../../viewmodels/reference_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';
import '../../viewmodels/wellness_viewmodel.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // 0 = pesan sesuai kondisi; >0 = tips bergiliran saat maskot diketuk.
  int _tipIndex = 0;
  bool _editingMood = false;

  static const _tips = [
    'Pecah tugas besar jadi milestone 1–7 hari supaya terasa ringan.',
    'Siapkan agenda sebelum bimbingan agar sesinya singkat dan jelas.',
    'Tempel link artikel di Referensi, judul sampai DOI terisi otomatis.',
    'Kartu Milestone, Referensi, dan Mood bisa diketuk untuk langsung ke halamannya.',
  ];

  @override
  void initState() {
    super.initState();
    // UPDATE Sesi 15: Trigger feature tour setelah first-time login.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (FeatureTourOverlay.consumeReplay()) {
        _replayTour();
      } else {
        FeatureTourOverlay.maybeShow(context);
      }
    });
    FeatureTourOverlay.replayRequests.addListener(_onReplayRequest);
  }

  @override
  void dispose() {
    FeatureTourOverlay.replayRequests.removeListener(_onReplayRequest);
    super.dispose();
  }

  // Rekomendasi UT #5: panduan bisa dibuka ulang dari Profil.
  void _onReplayRequest() {
    if (FeatureTourOverlay.consumeReplay()) _replayTour();
  }

  Future<void> _replayTour() async {
    // Tunggu transisi kembali dari Profil selesai.
    await Future.delayed(const Duration(milliseconds: 450));
    if (mounted) FeatureTourOverlay.show(context);
  }

  @override
  Widget build(BuildContext context) {
    // Membaca AuthViewModel — user profile + target sidang.
    final authVm = context.watch<AuthViewModel>();
    final user = authVm.user!;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async =>
              await Future.delayed(const Duration(milliseconds: 600)),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              _buildHeader(context, user),
              const SizedBox(height: 20),

              // Hero card baca TimelineViewModel via Consumer.
              Consumer<TimelineViewModel>(
                builder: (_, timelineVm, __) => _buildHeroCard(
                  context,
                  user,
                  authVm.daysUntilDefense,
                  timelineVm.overallProgress,
                ),
              ),
              const SizedBox(height: 12),
              KeyedSubtree(
                key: TourTargets.moodCard,
                child: Consumer<WellnessViewModel>(
                  builder: (_, wellnessVm, __) =>
                      _buildMoodCard(context, wellnessVm),
                ),
              ),
              const SizedBox(height: 12),
              const _NextStepCard(),
              const SizedBox(height: 16),
              _buildStatsRow(context),
              const SizedBox(height: 24),
              SectionHeader(
                title: 'Milestone Berikutnya',
                action: 'Lihat semua',
                onAction: () => context.go('/timeline'),
              ),
              const SizedBox(height: 12),
              Consumer<TimelineViewModel>(
                builder: (_, timelineVm, __) {
                  final upcoming =
                      timelineVm.upcomingMilestones.take(3).toList();
                  if (upcoming.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(Icons.celebration_rounded,
                                size: 36, color: AppColors.success),
                            SizedBox(height: 8),
                            Text('Yeay! Tidak ada milestone tertunda 🎉',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: upcoming
                        .map((m) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _MilestonePreview(milestone: m),
                            ))
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 16),
              const SectionHeader(title: 'Akses Cepat'),
              const SizedBox(height: 12),
              _buildQuickActions(context),
              const SizedBox(height: 24),
              const SectionHeader(title: 'Wellness Minggu Ini'),
              const SizedBox(height: 12),
              Consumer<WellnessViewModel>(
                builder: (_, wellnessVm, __) =>
                    _buildWellnessCard(context, wellnessVm.averageScore),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, UserProfile user) {
    final greeting = _greeting();
    final (mood, message) = _mascotState(
      context.watch<WellnessViewModel>(),
      context.watch<TimelineViewModel>(),
    );
    // Ketukan pada Lulu menggilir: pesan kondisi -> tips 1..n -> kembali.
    final turn = _tipIndex % (_tips.length + 1);
    final text = turn == 0 ? message : 'Tips: ${_tips[turn - 1]}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Mascot(
              size: 56,
              mood: mood,
              onTap: () => setState(() => _tipIndex++),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    greeting,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    'Hai, ${user.name.split(' ').first} 👋',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Tidak ada notifikasi baru')),
                );
              },
              icon: Stack(
                children: [
                  const Icon(Icons.notifications_outlined, size: 26),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.bg, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => context.push('/profile'),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    user.avatarSeed,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _MascotBubble(text: text),
      ],
    );
  }

  /// Ekspresi dan pesan Lulu mengikuti kondisi pengguna hari ini.
  (MascotMood, String) _mascotState(
      WellnessViewModel wellness, TimelineViewModel timeline) {
    final today = wellness.todayMood;
    if (today == null) {
      return (
        MascotMood.sleepy,
        'Lulu belum dapat kabarmu hari ini. Isi mood di bawah biar Lulu semangat lagi!',
      );
    }
    if (today.score <= 2) {
      return (
        MascotMood.caring,
        'Makasih sudah jujur. Istirahat sebentar juga bagian dari progres, coba latihan napas di Wellness Corner.',
      );
    }
    final upcoming = timeline.upcomingMilestones;
    if (upcoming.isNotEmpty) {
      final m = upcoming.first;
      final days = m.dueDate.difference(DateTime.now()).inDays;
      if (days >= 0 && days <= 3) {
        return (
          MascotMood.happy,
          '"${m.title}" tinggal ${days == 0 ? 'hari ini' : '$days hari lagi'}. Kita cicil bareng, yuk!',
        );
      }
    }
    return (
      MascotMood.happy,
      'Mantap! Satu langkah kecil hari ini sudah cukup untuk maju.'
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi,';
    if (h < 15) return 'Selamat siang,';
    if (h < 18) return 'Selamat sore,';
    return 'Selamat malam,';
  }

  Widget _buildHeroCard(
      BuildContext context, UserProfile user, int daysLeft, double progress) {
    return GradientCard(
      onTap: () => context.go('/timeline'),
      gradient: AppColors.primaryGradient,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'TARGET SIDANG',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(Icons.flag_rounded, color: Colors.white70, size: 20),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            DateFormat('d MMMM yyyy', 'id_ID').format(user.targetDefenseDate),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '$daysLeft hari lagi',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: Colors.white54,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                user.supervisorLabel.split(',').first,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Progres keseluruhan',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${(progress * 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation(Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoodCard(BuildContext context, WellnessViewModel vm) {
    final today = vm.todayMood;
    if (today != null && !_editingMood) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/wellness'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child:
                        Text(today.emoji, style: const TextStyle(fontSize: 28)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MOOD HARI INI',
                        style: TextStyle(
                          color: AppColors.accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        today.label,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Dicatat pukul ${DateFormat('HH.mm').format(today.loggedAt)}',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _editingMood = true),
                  child: const Text('Ubah'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.favorite_rounded,
                      size: 18, color: AppColors.accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Bagaimana mood-mu hari ini?',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Ketuk satu emoji, langsung tercatat.',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (_editingMood)
                  IconButton(
                    tooltip: 'Batal',
                    onPressed: () => setState(() => _editingMood = false),
                    icon: Icon(Icons.close_rounded, color: AppColors.textHint),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final m in Mood.values)
                  _MoodChoice(
                    log: MoodLog(loggedAt: DateTime.now(), mood: m),
                    selected: today?.mood == m,
                    onTap: () => _saveMood(context, vm, m),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _saveMood(BuildContext context, WellnessViewModel vm, Mood mood) {
    vm.setTodayMood(mood);
    // Lulu langsung menanggapi mood yang baru dicatat.
    setState(() {
      _editingMood = false;
      _tipIndex = 0;
    });
    final log = vm.todayMood!;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 3),
          content: Text('Mood hari ini tercatat: ${log.label} ${log.emoji}'),
          action: SnackBarAction(
            label: 'Riwayat',
            onPressed: () => context.push('/mood-history'),
          ),
        ),
      );
  }

  Widget _buildStatsRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Consumer<TimelineViewModel>(
            builder: (_, vm, __) => _StatCard(
              label: 'Milestone',
              value: '${vm.doneCount}/${vm.totalCount}',
              icon: Icons.check_circle_outline_rounded,
              color: AppColors.success,
              onTap: () => context.go('/timeline'),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Consumer<ReferenceViewModel>(
            builder: (_, vm, __) => _StatCard(
              label: 'Referensi',
              value: '${vm.totalCount}',
              icon: Icons.menu_book_outlined,
              color: AppColors.info,
              onTap: () => context.go('/references'),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Consumer<WellnessViewModel>(
            builder: (_, vm, __) => _StatCard(
              label: 'Mood 7H',
              value:
                  vm.hasRecentMood ? vm.averageScore.toStringAsFixed(1) : '–',
              icon: Icons.favorite_outline_rounded,
              color: AppColors.accent,
              onTap: () => context.push('/wellness'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final items = [
      _QuickAction(
        icon: Icons.add_task_rounded,
        label: 'Tambah\nMilestone',
        color: AppColors.primary,
        onTap: () => context.push('/add-milestone'),
      ),
      _QuickAction(
        icon: Icons.event_available_rounded,
        label: 'Jadwal\nBimbingan',
        color: AppColors.success,
        onTap: () => context.push('/schedule-consultation'),
      ),
      _QuickAction(
        icon: Icons.library_add_rounded,
        label: 'Tambah\nReferensi',
        color: AppColors.warning,
        onTap: () => context.push('/add-reference'),
      ),
      _QuickAction(
        icon: Icons.smart_toy_rounded,
        label: 'SkripsiBot\nAI',
        color: AppColors.accent,
        onTap: () => context.push('/skripsibot'),
      ),
    ];
    return Row(
      children: items
          .map((a) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: a == items.last ? 0 : 10),
                  child: a,
                ),
              ))
          .toList(),
    );
  }

  Widget _buildWellnessCard(BuildContext context, double avg) {
    final emoji = avg >= 4
        ? '😊'
        : avg >= 3
            ? '🙂'
            : avg >= 2
                ? '😟'
                : '😢';
    final tone = avg >= 3.5
        ? 'Kamu lagi baik-baik aja minggu ini. Keep going! 💪'
        : avg >= 2.5
            ? 'Mood-mu netral. Coba istirahat sejenak ya.'
            : 'Mood lagi turun. Yuk cek Wellness Corner.';
    return GradientCard(
      onTap: () => context.push('/wellness'),
      gradient: AppColors.accentGradient,
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
                child: Text(emoji, style: const TextStyle(fontSize: 32))),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Skor Mood: ${avg.toStringAsFixed(1)}/5',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tone,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              Text(
                label,
                style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          // Rekomendasi UT #11: kartu diberi aksen warna, tidak polos putih.
          decoration: BoxDecoration(
            color: color.withValues(alpha: AppColors.isDark ? 0.14 : 0.07),
            border: Border.all(color: color.withValues(alpha: 0.25)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MilestonePreview extends StatelessWidget {
  final Milestone milestone;
  const _MilestonePreview({required this.milestone});

  @override
  Widget build(BuildContext context) {
    final daysLeft = milestone.dueDate.difference(DateTime.now()).inDays;
    final urgent = daysLeft <= 2;
    return Card(
      child: InkWell(
        onTap: () => context.go('/timeline'),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: milestone.statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    milestone.chapter.split(' ').last,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: milestone.statusColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      milestone.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 12,
                          color: urgent ? AppColors.danger : AppColors.textHint,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          daysLeft == 0
                              ? 'Hari ini'
                              : daysLeft > 0
                                  ? '$daysLeft hari lagi'
                                  : 'Lewat ${-daysLeft} hari',
                          style: TextStyle(
                            fontSize: 11,
                            color: urgent
                                ? AppColors.danger
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
            ],
          ),
        ),
      ),
    );
  }
}

class _MascotBubble extends StatelessWidget {
  final String text;
  const _MascotBubble({required this.text});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Container(
        key: ValueKey(text),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(16),
          ),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Lulu: ',
                style: TextStyle(
                    fontWeight: FontWeight.w800, color: AppColors.primary),
              ),
              TextSpan(text: text),
            ],
          ),
          style: TextStyle(
              fontSize: 12.5, height: 1.35, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

class _MoodChoice extends StatelessWidget {
  final MoodLog log;
  final bool selected;
  final VoidCallback onTap;

  const _MoodChoice(
      {required this.log, required this.selected, required this.onTap});

  static const _short = {
    Mood.veryHappy: 'Hebat',
    Mood.happy: 'Senang',
    Mood.neutral: 'Biasa',
    Mood.sad: 'Sedih',
    Mood.verySad: 'Berat',
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Mood ${log.label}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.accent.withValues(alpha: 0.15)
                    : AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? AppColors.accent : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Center(
                  child: Text(log.emoji, style: const TextStyle(fontSize: 28))),
            ),
            const SizedBox(height: 4),
            Text(
              _short[log.mood]!,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rekomendasi UT #6: banyaknya fitur terasa seperti banyak tugas (R5).
/// Beranda hanya menonjolkan SATU langkah berikutnya, dipilih berurutan:
/// catatan bimbingan yang tertunda -> milestone terdekat -> tambah milestone.
class _NextStepCard extends StatelessWidget {
  const _NextStepCard();

  @override
  Widget build(BuildContext context) {
    final pending = context.watch<ConsultationViewModel>().needsNotes;
    final timeline = context.watch<TimelineViewModel>();
    final next = timeline.upcomingMilestones
        .where((m) => m.status != MilestoneStatus.done)
        .firstOrNull;

    late final IconData icon;
    late final Color color;
    late final String title;
    late final String subtitle;
    late final String actionLabel;
    late final VoidCallback action;
    VoidCallback? secondary;

    if (pending.isNotEmpty) {
      final c = pending.first;
      final m = c.milestoneId == null
          ? null
          : timeline.allMilestones
              .where((x) => x.id == c.milestoneId)
              .firstOrNull;
      final isYesterday = DateUtils.dateOnly(DateTime.now())
              .difference(DateUtils.dateOnly(c.scheduledAt))
              .inDays ==
          1;
      icon = Icons.edit_note_rounded;
      color = AppColors.warning;
      title = isYesterday
          ? 'Catat hasil bimbingan kemarin'
          : 'Catat hasil bimbingan ${DateFormat('d MMM', 'id_ID').format(c.scheduledAt)}';
      subtitle = m != null
          ? 'Terkait ${m.chapter} · ${m.title}'
          : c.agenda.split('\n').first;
      actionLabel = 'Catat sekarang';
      action = () => showConsultationDetail(context, c);
    } else if (next != null) {
      final days = next.dueDate.difference(DateTime.now()).inDays;
      icon = Icons.flag_rounded;
      color = days <= 2 ? AppColors.danger : AppColors.primary;
      title = next.title;
      subtitle =
          '${next.chapter} · ${days < 0 ? 'lewat ${-days} hari' : days == 0 ? 'tenggat hari ini' : 'tinggal $days hari'}';
      actionLabel = 'Tandai selesai';
      action = () {
        context
            .read<TimelineViewModel>()
            .updateStatus(next.id, MilestoneStatus.done);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('"${next.title}" selesai! 🎉'),
              backgroundColor: AppColors.success),
        );
      };
      secondary = () => context.go('/timeline');
    } else if (timeline.allMilestones.isEmpty) {
      // Akun baru: belum ada milestone sama sekali.
      icon = Icons.add_task_rounded;
      color = AppColors.primary;
      title = 'Buat milestone pertamamu';
      subtitle = 'Pecah skripsi jadi target kecil per BAB.';
      actionLabel = 'Tambah milestone';
      action = () => context.push('/add-milestone');
    } else {
      icon = Icons.add_task_rounded;
      color = AppColors.success;
      title = 'Semua milestone beres 🎉';
      subtitle = 'Rencanakan langkah berikutnya untuk skripsimu.';
      actionLabel = 'Tambah milestone';
      action = () => context.push('/add-milestone');
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('LANGKAH BERIKUTNYA',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: color)),
                const Spacer(),
                Text('Satu hal dulu, sisanya bisa menunggu',
                    style:
                        TextStyle(fontSize: 10.5, color: AppColors.textHint)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: ElevatedButton(
                      onPressed: action,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        minimumSize: const Size(0, 40),
                        textStyle: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      child: Text(actionLabel),
                    ),
                  ),
                ),
                if (secondary != null) ...[
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 40,
                    child: OutlinedButton(
                      onPressed: secondary,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        textStyle: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      child: const Text('Lihat Timeline'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
