// UPDATE Usability Testing Sesi 15:
// In-app feature tour yang muncul setelah login pertama.
// Menjawab pain point: partisipan P1 & P2 skip onboarding lalu bingung
// dengan fitur di dalam aplikasi. Feature tour ini muncul HANYA sekali
// (flag has_seen_feature_tour di SharedPreferences via AuthRepository)
// dan me-highlight 5 fitur utama secara ringkas.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../viewmodels/auth_viewmodel.dart';

class FeatureTourOverlay extends StatefulWidget {
  const FeatureTourOverlay({super.key});

  @override
  State<FeatureTourOverlay> createState() => _FeatureTourOverlayState();

  /// Tampilkan feature tour sekali (dilewati jika sudah pernah dilihat).
  static Future<void> maybeShow(BuildContext context) async {
    final authVm = context.read<AuthViewModel>();
    if (!authVm.shouldShowFeatureTour) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (_) => const FeatureTourOverlay(),
    );

    if (context.mounted) {
      await context.read<AuthViewModel>().markFeatureTourSeen();
    }
  }
}

class _FeatureTourOverlayState extends State<FeatureTourOverlay> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  final _steps = const [
    _TourStep(
      icon: Icons.timeline_rounded,
      color: AppColors.primary,
      title: 'Timeline Skripsi',
      description:
          'Pecah target skripsimu menjadi milestone kecil. Lacak progres per BAB dari BAB 1 sampai sidang.',
      hint: '📍 Ada di tab "Timeline" bawah',
    ),
    _TourStep(
      icon: Icons.school_rounded,
      color: AppColors.success,
      title: 'Bimbingan Hub',
      description:
          'Jadwalkan sesi bimbingan dengan dosen, tulis agenda, catat hasil bimbingan — semua di satu tempat.',
      hint: '📍 Ada di tab "Bimbingan"',
    ),
    _TourStep(
      icon: Icons.menu_book_rounded,
      color: AppColors.warning,
      title: 'Reference Vault',
      description:
          'Simpan jurnal PDF, beri tag, dan generate sitasi APA otomatis dalam hitungan detik.',
      hint: '📍 Ada di tab "Referensi"',
    ),
    _TourStep(
      icon: Icons.groups_rounded,
      color: AppColors.accent,
      title: 'Komunitas',
      description:
          'Bergabung dengan mahasiswa lain yang berjuang bersama. Check-in harian & saling support.',
      hint: '📍 Ada di tab "Komunitas"',
    ),
    _TourStep(
      icon: Icons.smart_toy_rounded,
      color: AppColors.info,
      title: 'SkripsiBot AI',
      description:
          'Tanya AI tentang struktur BAB, cara cari gap penelitian, atau tips metodologi. Kapan saja.',
      hint: '📍 Ada di tab "AI Bot"',
    ),
  ];

  void _next() {
    if (_currentPage < _steps.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == _steps.length - 1;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'PANDUAN CEPAT',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Lewati'),
                  ),
                ],
              ),
            ),
            // Content
            SizedBox(
              height: 320,
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemCount: _steps.length,
                itemBuilder: (context, index) {
                  final step = _steps[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: step.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Icon(step.icon, size: 44, color: step.color),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          step.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          step.description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: step.color.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            step.hint,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: step.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            // Indicator dots
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_steps.length, (i) {
                  final active = i == _currentPage;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 22 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: active ? AppColors.primary : AppColors.divider,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  );
                }),
              ),
            ),
            // Action button
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _next,
                  child: Text(isLastPage ? 'Mulai Sekarang' : 'Lanjut'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class _TourStep {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final String hint;

  const _TourStep({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.hint,
  });
}
