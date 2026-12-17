// MAIN ENTRY POINT
// Setup MultiProvider:
//   1. Repositories diinject sebagai Provider biasa; Milestone dan Referensi
//      memakai ChangeNotifierProvider karena repository-nya memberi tahu
//      ViewModel saat data cloud berubah (dibuang otomatis saat app ditutup)
//   2. ViewModels diinject sebagai ChangeNotifierProvider yang
//      mengonsumsi Repository dari atas
// View kemudian membaca ViewModel via Consumer / context.watch.
//
// Sprint 1: jika Firebase sudah dikonfigurasi, Auth, Milestone, dan Referensi
// memakai Firebase. Sprint 2 menambahkan bimbingan, mood, dan squad.
// Jika Firebase belum dikonfigurasi, semua repository memakai data contoh.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core/backend/app_backend.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'repositories/auth_repository.dart';
import 'repositories/chat_repository.dart';
import 'repositories/consultation_repository.dart';
import 'repositories/firebase/firebase_auth_repository.dart';
import 'repositories/firebase/firestore_consultation_repository.dart';
import 'repositories/firebase/firestore_milestone_repository.dart';
import 'repositories/firebase/firestore_reference_repository.dart';
import 'repositories/firebase/firestore_squad_repository.dart';
import 'repositories/firebase/firestore_wellness_repository.dart';
import 'repositories/milestone_repository.dart';
import 'repositories/reference_repository.dart';
import 'repositories/squad_repository.dart';
import 'repositories/wellness_repository.dart';
import 'services/reminder_service.dart';
import 'viewmodels/viewmodels.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi locale Indonesia untuk DateFormat
  await initializeDateFormatting('id_ID', null);

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Mode tampilan dibaca lebih dulu agar tidak berkedip terang -> gelap.
  final themeVm = await ThemeViewModel.load();

  final cloud = await AppBackend.init();

  runApp(SkripsiKitaApp(themeViewModel: themeVm, cloud: cloud));
}

class SkripsiKitaApp extends StatelessWidget {
  final ThemeViewModel themeViewModel;

  /// true jika data disimpan di Firebase; false untuk mode demo lokal.
  final bool cloud;

  /// Penjadwal pengingat H-1; test memakai MemoryReminderScheduler.
  final ReminderScheduler? reminderScheduler;

  const SkripsiKitaApp(
      {super.key,
      required this.themeViewModel,
      this.cloud = false,
      this.reminderScheduler});

  List<SingleChildWidget> _dataRepositories() {
    if (!cloud) {
      return [
        Provider<AuthRepository>(create: (_) => AuthRepository()),
        ChangeNotifierProvider<MilestoneRepository>(
            create: (_) => MilestoneRepository()),
        ChangeNotifierProvider<ReferenceRepository>(
            create: (_) => ReferenceRepository()),
        ChangeNotifierProvider<ConsultationRepository>(
            create: (_) => ConsultationRepository()),
        ChangeNotifierProvider<SquadRepository>(
            create: (_) => SquadRepository()),
        ChangeNotifierProvider<WellnessRepository>(
            create: (_) => WellnessRepository()),
      ];
    }
    // Repository cloud mengikuti akun yang sedang masuk lewat uidChanges.
    Stream<String?> uidChanges(BuildContext ctx) =>
        (ctx.read<AuthRepository>() as FirebaseAuthRepository).uidChanges;
    return [
      Provider<AuthRepository>(create: (_) => FirebaseAuthRepository()),
      ChangeNotifierProvider<MilestoneRepository>(
        create: (ctx) => FirestoreMilestoneRepository(
            FirebaseFirestore.instance, uidChanges(ctx)),
      ),
      ChangeNotifierProvider<ReferenceRepository>(
        // Tanpa paket Blaze, PDF disimpan di perangkat (lihat AppBackend).
        create: (ctx) => FirestoreReferenceRepository(
          FirebaseFirestore.instance,
          uidChanges(ctx),
          storage: AppBackend.cloudStorage ? FirebaseStorage.instance : null,
        ),
      ),
      ChangeNotifierProvider<ConsultationRepository>(
        create: (ctx) => FirestoreConsultationRepository(
            FirebaseFirestore.instance, uidChanges(ctx)),
      ),
      ChangeNotifierProvider<SquadRepository>(
        create: (ctx) => FirestoreSquadRepository(
            FirebaseFirestore.instance, uidChanges(ctx)),
      ),
      ChangeNotifierProvider<WellnessRepository>(
        create: (ctx) => FirestoreWellnessRepository(
            FirebaseFirestore.instance, uidChanges(ctx)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // ===== REPOSITORIES =====
        ..._dataRepositories(),
        // SkripsiBot (PB-12) tetap memakai jawaban contoh sampai layanan AI siap.
        Provider(create: (_) => ChatRepository()),

        // ===== VIEWMODELS =====
        ChangeNotifierProvider.value(value: themeViewModel),
        // ViewModels mendapat Repository dari Provider di atas (via ctx.read).
        ChangeNotifierProvider(
          create: (ctx) => AuthViewModel(ctx.read<AuthRepository>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => TimelineViewModel(ctx.read<MilestoneRepository>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) =>
              ConsultationViewModel(ctx.read<ConsultationRepository>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ReferenceViewModel(ctx.read<ReferenceRepository>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => SquadViewModel(ctx.read<SquadRepository>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => WellnessViewModel(ctx.read<WellnessRepository>()),
        ),
        ChangeNotifierProvider(
          create: (ctx) => SkripsiBotViewModel(ctx.read<ChatRepository>()),
        ),
        // Pengingat H-1 dibuat langsung (lazy: false) agar jadwal notifikasi
        // ikut diperbarui walau layar pengaturan belum pernah dibuka.
        ChangeNotifierProvider(
          lazy: false,
          create: (ctx) => ReminderViewModel(
            reminderScheduler ?? LocalReminderScheduler(),
            ctx.read<TimelineViewModel>(),
            ctx.read<ConsultationViewModel>(),
          ),
        ),

        // ===== ROUTER =====
        // Dibuat sekali saja. Auth guard tetap jalan lewat refreshListenable,
        // jadi perubahan profil tidak membuat aplikasi kembali ke Beranda.
        Provider<GoRouter>(
          create: (ctx) => AppRouter.router(ctx.read<AuthViewModel>()),
        ),
      ],
      child: Consumer<ThemeViewModel>(
        builder: (context, themeVm, _) {
          final router = context.read<GoRouter>();
          final dark = themeVm.isDark;
          return MaterialApp.router(
            title: 'SkripsiKita',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            routerConfig: router,
            builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              value:
                  dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
              child: child!,
            ),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale('id', 'ID'),
              Locale('en', 'US'),
            ],
            locale: const Locale('id', 'ID'),
          );
        },
      ),
    );
  }
}
