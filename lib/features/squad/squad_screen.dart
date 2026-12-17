// VIEW: SquadScreen (tab "Komunitas")
// Rekomendasi UT #7 (R3, R4): fungsi dan cakupan anggota Komunitas belum jelas.
//  - Kartu "Tentang Squad": anggota = mahasiswa satu dosen pembimbing,
//    apa yang dibagikan, dan bahwa mood tidak terlihat oleh squad.
//  - Undang anggota lewat kode squad atau email kampus.
//  - Aktivitas langsung muncul saat ada yang berbagi rencana / mengundang,
//    dengan waktu relatif yang diperbarui otomatis.
// Sprint 2 (PB-10): di mode cloud squad dibuat atau diikuti lewat kode
// undangan, dan rencana harian anggota lain tampil langsung dari Firestore.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../models/models.dart';
import '../../shared/widgets/gradient_card.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/squad_viewmodel.dart';
import '../../viewmodels/timeline_viewmodel.dart';

/// Data "saya" untuk squad: nama singkat, prodi, dan BAB yang sedang
/// dikerjakan (dari milestone terdekat).
SquadMember squadMemberFromProfile(BuildContext context) {
  final user = context.read<AuthViewModel>().user;
  final full = (user?.name ?? '').trim();
  final parts = full.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final name = parts.isEmpty
      ? 'Mahasiswa'
      : parts.length == 1
          ? parts.first
          : '${parts.first} ${parts[1][0].toUpperCase()}.';
  final upcoming = context.read<TimelineViewModel>().upcomingMilestones;
  return SquadMember(
    name: name,
    prodi: user?.prodi ?? '',
    avatar: name[0].toUpperCase(),
    currentChapter: upcoming.isEmpty ? null : upcoming.first.chapter,
    colorValue: SquadViewModel.colorFor(full.isEmpty ? name : full),
  );
}

class SquadScreen extends StatefulWidget {
  const SquadScreen({super.key});

  @override
  State<SquadScreen> createState() => _SquadScreenState();
}

class _SquadScreenState extends State<SquadScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Perbarui label "x menit lalu" tanpa perlu menarik layar.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SquadViewModel>();
    final squad = vm.squad;
    if (squad == null) return const _NoSquadView();
    final active = squad.activeMembers.length;
    final invited = squad.members.length - active;

    return Scaffold(
      appBar: AppBar(
        // UPDATE Sesi 15: "Squad" → "Komunitas" (label lebih familiar)
        title: const Text('Komunitas Saya'),
        actions: [
          IconButton(
            tooltip: 'Undang teman',
            icon: const Icon(Icons.person_add_alt_rounded),
            onPressed: () => _showInviteSheet(context),
          ),
          PopupMenuButton<String>(
            tooltip: 'Lainnya',
            onSelected: (v) {
              if (v == 'leave') _confirmLeave(context, squad);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'leave', child: Text('Keluar dari squad')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          GradientCard(
            gradient: AppColors.accentGradient,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.groups_rounded,
                          color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(squad.name,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                            '$active anggota${invited > 0 ? ' · $invited diundang' : ''} • Pembimbing ${squad.supervisor.split(',').first}',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(squad.description,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontSize: 13,
                        height: 1.5)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.local_fire_department_rounded,
                          color: Colors.white),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            '${vm.checkedInCount}/$active anggota sudah berbagi rencana hari ini',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _AboutSquadCard(squad: squad),
          const SizedBox(height: 20),
          // Temuan UT #1: istilah dibedakan dari check-in mood di Beranda.
          const SectionHeader(title: 'Rencana Squad Hari Ini'),
          const SizedBox(height: 12),
          const _DailyPlanCard(),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Anggota Squad',
            action: 'Undang',
            onAction: () => _showInviteSheet(context),
          ),
          const SizedBox(height: 12),
          ...squad.members.map((m) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _MemberTile(member: m, isMe: vm.isMe(m)),
              )),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: SectionHeader(title: 'Aktivitas Squad')),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                          color: AppColors.success, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    const Text('Langsung',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.success)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            alignment: Alignment.topCenter,
            child: Column(
              children: vm.activities
                  .map((a) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ActivityTile(activity: a),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _confirmLeave(BuildContext context, Squad squad) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Keluar dari ${squad.name}?'),
        content: const Text(
            'Rencana harianmu tidak lagi terlihat oleh anggota squad. Kamu bisa bergabung lagi dengan kode squad.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Keluar')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<SquadViewModel>().leaveSquad();
    }
  }

  void _showInviteSheet(BuildContext context) {
    final vm = context.read<SquadViewModel>();
    final squad = vm.squad!;
    final emailInvite = vm.supportsEmailInvite;
    final emailController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Undang Teman Satu Pembimbing',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              emailInvite
                  ? '${squad.name} khusus mahasiswa bimbingan ${squad.supervisor.split(',').first}. Bagikan kode squad, atau undang lewat email kampus.'
                  : '${squad.name} khusus mahasiswa bimbingan ${squad.supervisor.split(',').first}. Bagikan kode ini. Temanmu memasukkannya lewat "Gabung dengan Kode" di tab Komunitas.',
              style: TextStyle(
                  fontSize: 13, height: 1.45, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('KODE SQUAD',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: AppColors.textSecondary)),
                      const SizedBox(height: 2),
                      Text(squad.inviteCode,
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2)),
                    ],
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: squad.inviteCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Kode squad disalin 📋')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Salin'),
                  ),
                ],
              ),
            ),
            if (emailInvite) ...[
              const SizedBox(height: 16),
              const Text('Atau undang lewat email kampus',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'nama@student.kampus.ac.id',
                  prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  final email = emailController.text.trim();
                  if (!email.contains('@') || !email.contains('.')) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Masukkan email kampus yang valid')),
                    );
                    return;
                  }
                  vm.inviteMember(email);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Undangan terkirim ke $email'),
                        backgroundColor: AppColors.success),
                  );
                },
                icon: const Icon(Icons.send_rounded,
                    color: Colors.white, size: 18),
                label: const Text('Kirim Undangan'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AboutSquadCard extends StatelessWidget {
  final Squad squad;
  const _AboutSquadCard({required this.squad});

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 16, color: AppColors.info),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(text,
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppColors.textPrimary))),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: AppColors.isDark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('TENTANG SQUAD',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppColors.info)),
          line(Icons.school_outlined,
              'Anggota: mahasiswa bimbingan ${squad.supervisor.split(',').first}, maksimal 6 orang.'),
          line(Icons.campaign_outlined,
              'Yang dibagikan: rencana harian dan progres BAB, bukan isi skripsi.'),
          line(Icons.lock_outline_rounded,
              'Mood dicatat terpisah di Beranda dan tidak terlihat oleh squad.'),
        ],
      ),
    );
  }
}

class _DailyPlanCard extends StatefulWidget {
  const _DailyPlanCard();

  @override
  State<_DailyPlanCard> createState() => _DailyPlanCardState();
}

class _DailyPlanCardState extends State<_DailyPlanCard> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SquadViewModel>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: vm.hasCheckedInToday
              ? Column(
                  key: const ValueKey('done'),
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.check_rounded,
                          color: AppColors.success, size: 30),
                    ),
                    const SizedBox(height: 10),
                    const Text('Rencanamu sudah dibagikan! 🔥',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text('"${vm.todayCheckIn}"',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontStyle: FontStyle.italic)),
                  ],
                )
              : Column(
                  key: const ValueKey('input'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Apa yang akan kamu kerjakan hari ini?',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _controller,
                      maxLines: 2,
                      maxLength: 200,
                      decoration: const InputDecoration(
                          hintText: 'mis. Tulis sub-bab 2.1 sampai jam 5 sore'),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final text = _controller.text.trim();
                          if (text.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('Tulis rencana hari ini dulu, yuk')),
                            );
                            return;
                          }
                          FocusScope.of(context).unfocus();
                          context.read<SquadViewModel>().submitCheckIn(text,
                              chapter: squadMemberFromProfile(context)
                                  .currentChapter);
                        },
                        icon: const Icon(Icons.check_rounded,
                            color: Colors.white, size: 18),
                        label: const Text('Bagikan Rencana'),
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44)),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  final SquadMember member;
  final bool isMe;
  const _MemberTile({required this.member, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final (label, color) = member.invited
        ? ('Diundang', AppColors.warning)
        : member.checkedInToday
            ? ('Berbagi ✓', AppColors.success)
            : ('Belum', AppColors.textHint);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Stack(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: member.invited ? null : AppColors.primaryGradient,
                    color: member.invited ? AppColors.divider : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(member.avatar,
                        style: TextStyle(
                            color: member.invited
                                ? AppColors.textSecondary
                                : Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 18)),
                  ),
                ),
                if (member.checkedInToday)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.surface, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isMe ? '${member.name} (kamu)' : member.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(
                    member.invited
                        ? 'Menunggu bergabung · ${member.prodi}'
                        : '${member.prodi} · sedang ${member.currentChapter ?? '-'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                  if (member.todayPlan != null) ...[
                    const SizedBox(height: 4),
                    Text('"${member.todayPlan}"',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            fontStyle: FontStyle.italic,
                            color: AppColors.textPrimary)),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: label == 'Belum'
                    ? AppColors.divider
                    : color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w700, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  final SquadActivity activity;
  const _ActivityTile({required this.activity});

  static String _timeAgo(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'baru saja';
    if (d.inMinutes < 60) return '${d.inMinutes} menit yang lalu';
    if (d.inHours < 24) return '${d.inHours} jam yang lalu';
    if (d.inDays == 1) return 'kemarin';
    return '${d.inDays} hari yang lalu';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: Color(activity.colorValue),
              child: Text(activity.avatar,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style:
                          TextStyle(color: AppColors.textPrimary, fontSize: 13),
                      children: [
                        TextSpan(
                            text: activity.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        TextSpan(text: ' ${activity.action}'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(_timeAgo(activity.at),
                      style:
                          TextStyle(fontSize: 11, color: AppColors.textHint)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tampilan saat belum punya squad (akun cloud baru): buat squad baru atau
/// gabung dengan kode undangan dari teman satu pembimbing.
class _NoSquadView extends StatelessWidget {
  const _NoSquadView();

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<SquadViewModel>().busy;
    final supervisor =
        context.read<AuthViewModel>().user?.supervisorLabel ?? 'pembimbingmu';
    return Scaffold(
      appBar: AppBar(title: const Text('Komunitas Saya')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          GradientCard(
            gradient: AppColors.accentGradient,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.groups_rounded, color: Colors.white, size: 34),
                const SizedBox(height: 12),
                const Text('Kamu belum punya squad',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  'Squad berisi teman satu pembimbing ($supervisor). Kalian saling berbagi rencana harian supaya tetap konsisten sampai sidang.',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.95),
                      fontSize: 13,
                      height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: busy ? null : () => _showCreateSheet(context),
            icon: const Icon(Icons.add_rounded, color: Colors.white),
            label: const Text('Buat Squad Baru'),
            style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: busy ? null : () => _showJoinSheet(context),
            icon: const Icon(Icons.vpn_key_outlined),
            label: const Text('Gabung dengan Kode'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48)),
          ),
          if (busy) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],
          const SizedBox(height: 24),
          Text(
            'Yang dibagikan ke squad hanya rencana harian dan BAB yang sedang dikerjakan. Mood tetap pribadi.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12, height: 1.45, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreateSheet(BuildContext context) async {
    final user = context.read<AuthViewModel>().user;
    final supervisor = user?.supervisor.trim() ?? '';
    final firstName = supervisor.isEmpty
        ? ''
        : supervisor
            .replaceAll(RegExp(r'^(Dr\.|Prof\.|Ir\.)\s*'), '')
            .split(RegExp(r'[\s,]'))
            .first;
    final nameCtrl = TextEditingController(
        text: firstName.isEmpty ? '' : 'Squad Bimbingan $firstName');
    final descCtrl = TextEditingController(
        text:
            'Teman satu pembimbing. Saling berbagi rencana harian sampai sidang.');
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Buat Squad Baru',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(
              controller: nameCtrl,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama squad'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descCtrl,
              maxLines: 2,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Deskripsi singkat'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                final n = nameCtrl.text.trim();
                if (n.length < 3) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Nama squad minimal 3 huruf')));
                  return;
                }
                Navigator.pop(ctx, n);
              },
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46)),
              child: const Text('Buat Squad'),
            ),
          ],
        ),
      ),
    );
    if (name == null || !context.mounted) return;
    final vm = context.read<SquadViewModel>();
    final error = await vm.createSquad(
      name: name,
      description: descCtrl.text,
      supervisor: user?.supervisorLabel ?? '',
      me: squadMemberFromProfile(context),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error ??
          'Squad dibuat! Bagikan kode undangannya lewat tombol Undang di kanan atas.'),
      backgroundColor: error == null ? AppColors.success : null,
    ));
  }

  Future<void> _showJoinSheet(BuildContext context) async {
    final vm = context.read<SquadViewModel>();
    final me = squadMemberFromProfile(context);
    final joined = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => JoinSquadSheet(onJoin: (code) => vm.joinSquad(code, me)),
    );
    if (joined != true || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Berhasil bergabung ke ${vm.squad?.name ?? 'squad'}!'),
      backgroundColor: AppColors.success,
    ));
  }
}

/// Lembar isian kode undangan. Tetap terbuka bila kode salah supaya
/// pengguna bisa langsung memperbaikinya.
class JoinSquadSheet extends StatefulWidget {
  /// Mengembalikan pesan galat, atau null bila berhasil bergabung.
  final Future<String?> Function(String code) onJoin;

  const JoinSquadSheet({super.key, required this.onJoin});

  @override
  State<JoinSquadSheet> createState() => _JoinSquadSheetState();
}

class _JoinSquadSheetState extends State<JoinSquadSheet> {
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Kode terdiri dari 6 huruf/angka.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onJoin(code);
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Gabung dengan Kode',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Minta kode squad (6 huruf/angka) dari teman satu pembimbing.',
              style: TextStyle(
                  fontSize: 13, height: 1.45, color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            autofocus: true,
            enabled: !_busy,
            maxLength: 6,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 4),
            decoration: InputDecoration(
              hintText: 'KODE',
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _busy ? null : _submit,
            style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(46)),
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Gabung'),
          ),
        ],
      ),
    );
  }
}
