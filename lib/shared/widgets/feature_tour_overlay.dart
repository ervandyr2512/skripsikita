// Panduan Cepat (coach mark).
// Rekomendasi UT #5: versi sebelumnya berupa kotak di tengah layar yang
// tidak menunjuk ikon terkait dan tidak bisa dibuka ulang (R1, R3).
// Versi ini menyorot langsung kartu mood dan setiap ikon di navigasi bawah,
// lalu bisa diputar ulang dari Profil -> "Lihat Panduan Cepat".

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Target yang disorot panduan. Dipasang oleh MainShell (ikon tab) dan
/// DashboardScreen (kartu mood).
class TourTargets {
  static final List<GlobalKey> tabs =
      List.generate(6, (i) => GlobalKey(debugLabel: 'tab$i'));
  static final GlobalKey moodCard = GlobalKey(debugLabel: 'moodCard');
}

class FeatureTourOverlay {
  /// Permintaan memutar ulang panduan dari Profil.
  static final ValueNotifier<int> replayRequests = ValueNotifier(0);
  static bool _pendingReplay = false;

  static void requestReplay() {
    _pendingReplay = true;
    replayRequests.value++;
  }

  /// Dipanggil Beranda; true jika ada permintaan putar ulang yang belum dijalankan.
  static bool consumeReplay() {
    final p = _pendingReplay;
    _pendingReplay = false;
    return p;
  }

  /// Tampilkan sekali setelah login pertama.
  static Future<void> maybeShow(BuildContext context) async {
    final authVm = context.read<AuthViewModel>();
    if (!authVm.shouldShowFeatureTour) return;
    await show(context);
    if (context.mounted)
      await context.read<AuthViewModel>().markFeatureTourSeen();
  }

  static Future<void> show(BuildContext context) async {
    final moodCtx = TourTargets.moodCard.currentContext;
    if (moodCtx != null) {
      await Scrollable.ensureVisible(moodCtx,
          duration: const Duration(milliseconds: 300), alignment: 0.4);
    }
    if (!context.mounted) return;
    await showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => const _CoachMarkTour(),
      transitionBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    );
  }
}

class _Step {
  final GlobalKey Function() target;
  final IconData icon;
  final Color Function() color;
  final String title;
  final String description;
  const _Step(this.target, this.icon, this.color, this.title, this.description);
}

final _steps = <_Step>[
  _Step(
      () => TourTargets.moodCard,
      Icons.favorite_rounded,
      () => AppColors.accent,
      'Mood hari ini',
      'Catat perasaanmu dengan sekali ketuk di sini. Lulu ikut menyesuaikan pesannya, dan Wellness Corner siap membantu saat mood turun.'),
  _Step(
      () => TourTargets.tabs[1],
      Icons.timeline_rounded,
      () => AppColors.success,
      'Timeline Skripsi',
      'Pecah target skripsi menjadi milestone kecil per BAB. Target sidang bisa diubah kapan saja.'),
  _Step(
      () => TourTargets.tabs[2],
      Icons.school_rounded,
      () => AppColors.info,
      'Bimbingan Hub',
      'Pilih slot dosen, siapkan agenda, lalu catat hasil bimbingan. Catatannya terhubung ke milestone.'),
  _Step(
      () => TourTargets.tabs[3],
      Icons.menu_book_rounded,
      () => AppColors.warning,
      'Reference Vault',
      'Tempel link/DOI artikel, datanya terisi otomatis, tinggal pilih BAB.'),
  _Step(
      () => TourTargets.tabs[4],
      Icons.groups_rounded,
      () => AppColors.accent,
      'Komunitas (Squad)',
      'Squad berisi teman satu dosen pembimbing. Bagikan rencana harian dan lihat progres BAB mereka.'),
  _Step(
      () => TourTargets.tabs[5],
      Icons.smart_toy_rounded,
      () => const Color(0xFF8B5CF6),
      'SkripsiBot AI',
      'Diskusikan struktur BAB, gap penelitian, atau metodologi kapan saja.'),
];

class _CoachMarkTour extends StatefulWidget {
  const _CoachMarkTour();

  @override
  State<_CoachMarkTour> createState() => _CoachMarkTourState();
}

class _CoachMarkTourState extends State<_CoachMarkTour> {
  int _i = 0;

  Rect? _targetRect(int i) {
    final ctx =
        _steps[i].target().currentContext ?? TourTargets.tabs[0].currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _next() {
    if (_i < _steps.length - 1) {
      setState(() => _i++);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final step = _steps[_i];
    final color = step.color();
    final raw = _targetRect(_i) ?? Rect.fromLTWH(16, size.height - 90, 60, 60);
    final hole = raw.inflate(6);
    final isLast = _i == _steps.length - 1;
    final below = hole.center.dy < size.height / 2; // bubble di bawah target?

    final bubble = Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      elevation: 8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('PANDUAN CEPAT · ${_i + 1}/${_steps.length}',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6)),
                ),
                const Spacer(),
                if (!isLast)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(minimumSize: const Size(0, 32)),
                    child: const Text('Lewati'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(step.icon, color: color, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(step.title,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(step.description,
                style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.textSecondary)),
            if (isLast) ...[
              const SizedBox(height: 8),
              Text(
                  'Panduan ini bisa dibuka lagi dari Profil → Lihat Panduan Cepat.',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary)),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                ...List.generate(
                    _steps.length,
                    (k) => Container(
                          margin: const EdgeInsets.only(right: 4),
                          width: k == _i ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color:
                                k == _i ? AppColors.primary : AppColors.divider,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        )),
                const Spacer(),
                if (_i > 0)
                  TextButton(
                    onPressed: () => setState(() => _i--),
                    style: TextButton.styleFrom(minimumSize: const Size(0, 40)),
                    child: const Text('Kembali'),
                  ),
                const SizedBox(width: 4),
                SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    onPressed: _next,
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size(96, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 18)),
                    child: Text(isLast ? 'Mulai' : 'Lanjut'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    const margin = 16.0, arrow = 12.0;
    return Stack(
      children: [
        // Latar gelap dengan "lubang" di sekitar target.
        Positioned.fill(
          child: TweenAnimationBuilder<Rect?>(
            tween: RectTween(end: hole),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            builder: (_, r, __) =>
                CustomPaint(painter: _SpotlightPainter(r ?? hole, color)),
          ),
        ),
        // Ketuk di area sorotan = lanjut (sama seperti tombol Lanjut).
        Positioned.fromRect(rect: hole, child: GestureDetector(onTap: _next)),
        Positioned(
          left: margin,
          right: margin,
          top: below ? hole.bottom + arrow + 2 : null,
          bottom: below ? null : size.height - hole.top + arrow + 2,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: KeyedSubtree(key: ValueKey(_i), child: bubble),
          ),
        ),
        // Panah kecil yang menunjuk target.
        Positioned(
          left: (hole.center.dx - arrow)
              .clamp(margin + 12, size.width - margin - 12 - arrow * 2),
          top: below ? hole.bottom + 3 : null,
          bottom: below ? null : size.height - hole.top + 3,
          child: CustomPaint(
              size: const Size(arrow * 2, arrow),
              painter: _ArrowPainter(AppColors.surface, up: below)),
        ),
      ],
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect hole;
  final Color color;
  _SpotlightPainter(this.hole, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(hole, const Radius.circular(18));
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rr);
    canvas.drawPath(
        path, Paint()..color = Colors.black.withValues(alpha: 0.72));
    canvas.drawRRect(
        rr,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter old) =>
      old.hole != hole || old.color != color;
}

class _ArrowPainter extends CustomPainter {
  final Color color;
  final bool up;
  _ArrowPainter(this.color, {required this.up});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path();
    if (up) {
      p
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height);
    } else {
      p
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0);
    }
    canvas.drawPath(p..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter old) =>
      old.color != color || old.up != up;
}
