import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../shared/widgets/feature_tour_overlay.dart';

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  // UPDATE (Usability Testing Sesi 15):
  //  - Rename "Squad" → "Komunitas" (P3 & P4 tidak familiar dengan istilah "Squad")
  //  - Reposisi SkripsiBot ke bottom nav sebagai tab utama (P3 gagal menemukan
  //    fitur SkripsiBot yang sebelumnya hanya bisa diakses via Quick Actions)
  static const _tabs = [
    _Tab(label: 'Beranda', icon: Icons.home_rounded, path: '/home'),
    _Tab(label: 'Timeline', icon: Icons.timeline_rounded, path: '/timeline'),
    _Tab(label: 'Bimbingan', icon: Icons.school_rounded, path: '/bimbingan'),
    _Tab(
        label: 'Referensi', icon: Icons.menu_book_rounded, path: '/references'),
    _Tab(label: 'Komunitas', icon: Icons.groups_rounded, path: '/squad'),
    _Tab(label: 'AI Bot', icon: Icons.smart_toy_rounded, path: '/skripsibot'),
  ];

  static List<Color> get _tabColors => [
        AppColors.primary,
        AppColors.success,
        AppColors.info,
        AppColors.warning,
        AppColors.accent,
        const Color(0xFF8B5CF6),
      ];

  int _calculateIndex(String location) {
    for (var i = 0; i < _tabs.length; i++) {
      if (location.startsWith(_tabs[i].path)) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    final currentIndex = _calculateIndex(location);

    return Scaffold(
      body: child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withValues(alpha: AppColors.isDark ? 0.3 : 0.05),
              blurRadius: 12,
              offset: const Offset(0, -2),
            ),
          ],
          border: Border(top: BorderSide(color: AppColors.divider, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(_tabs.length, (i) {
                final tab = _tabs[i];
                final active = i == currentIndex;
                // Rekomendasi UT #11: tiap tab punya aksen warna sendiri.
                final color = _tabColors[i];
                return Expanded(
                  child: InkWell(
                    key: TourTargets.tabs[i],
                    onTap: () => context.go(tab.path),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: EdgeInsets.symmetric(
                                horizontal: active ? 14 : 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: active
                                  ? color.withValues(alpha: 0.16)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              tab.icon,
                              color: active
                                  ? color
                                  : color.withValues(alpha: 0.55),
                              size: 23,
                            ),
                          ),
                          const SizedBox(height: 3),
                          // Rekomendasi UT #10: label dari 9 pt menjadi 11 pt.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tab.label,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight:
                                    active ? FontWeight.w800 : FontWeight.w600,
                                color: active
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab {
  final String label;
  final IconData icon;
  final String path;
  const _Tab({required this.label, required this.icon, required this.path});
}
