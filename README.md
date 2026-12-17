# SkripsiKita — MVVM Implementation

**Pendamping Cerdas Perjalanan Skripsi Mahasiswa Indonesia**

> "Skripsimu, perjalanan kita."

Aplikasi mobile Flutter yang dibangun mengikuti **arsitektur MVVM (Model–View–ViewModel)** untuk mendemonstrasikan separation of concerns yang bersih antara UI, business logic, dan data management.

Tugas ini adalah AFL 2 dari mata kuliah **Mobile Application Development (IMT01303401)** — IMT UC Online, melanjutkan konsep yang sudah dirancang di AFL 1 (Mobile App Concept Proposal).

---

## 📚 Overview Arsitektur MVVM

**MVVM** adalah pola arsitektur yang memisahkan aplikasi menjadi tiga lapisan utama, masing-masing dengan tanggung jawab yang jelas:

### 1. **Model** — Data & Business Rules

Model merepresentasikan **data dan aturan bisnis murni**. Tidak tahu tentang UI dan tidak bergantung pada Flutter widgets.

Dalam SkripsiKita, kami memiliki tujuh entity classes:

| Model | Lokasi | Deskripsi |
|---|---|---|
| `UserProfile` | `lib/models/user_profile.dart` | Profil mahasiswa (nama, NIM, prodi, target sidang) |
| `Milestone` | `lib/models/milestone.dart` | Satu target/tugas skripsi |
| `Consultation` | `lib/models/consultation.dart` | Sesi bimbingan dengan dosen |
| `ReferenceItem` | `lib/models/reference_item.dart` | Referensi jurnal/buku |
| `Squad`, `SquadMember` | `lib/models/squad.dart` | Kelompok mahasiswa |
| `MoodLog` | `lib/models/mood_log.dart` | Catatan mood harian |
| `ChatMessage` | `lib/models/chat_message.dart` | Pesan chat SkripsiBot |

Setiap model dapat berisi computed properties (contoh: `Milestone.statusColor`, `MoodLog.score`) yang merupakan business rule murni.

### 2. **Repository** — Data Source Abstraction

Repository adalah lapisan abstraksi antara ViewModel dan sumber data. Dia bertanggung jawab atas **operasi CRUD (Create, Read, Update, Delete)**. Implementasi saat ini menggunakan in-memory + SharedPreferences, namun bisa di-swap ke API backend nanti **tanpa mengubah ViewModel**.

| Repository | CRUD Operations |
|---|---|
| `AuthRepository` | login, register, logout, restoreSession, updateProfile |
| `MilestoneRepository` | getAll, getByChapter, getUpcoming, add, update, updateStatus, delete |
| `ConsultationRepository` | getAll, getUpcoming, getPast, add, completeWithNotes, delete |
| `ReferenceRepository` | getAll, search (query+tag), getAllTags, add, toggleStar, update, delete |
| `SquadRepository` | getCurrentSquad, getCheckedInCount, joinSquad, addMember, removeMember |
| `WellnessRepository` | getAll, getLast, getAverageScore, logMood, deleteLog, getWellnessContent |
| `ChatRepository` | getAll, addUserMessage, addBotMessage, generateReply, clearAll |

### 3. **ViewModel** — UI State & Logic

ViewModel **extends `ChangeNotifier`** dan:
- Menerima Repository melalui constructor injection
- Mengexpose state ke View (data yang siap ditampilkan)
- Menyediakan method untuk aksi user (yang memanggil Repository)
- Memanggil `notifyListeners()` saat state berubah agar View otomatis rebuild

| ViewModel | Tanggung Jawab |
|---|---|
| `AuthViewModel` | Login/register/logout state, profil user, onboarding flag |
| `TimelineViewModel` | Milestone list, filter, progress per BAB, CRUD milestone |
| `ConsultationViewModel` | Daftar bimbingan (upcoming/past), CRUD consultation |
| `ReferenceViewModel` | Referensi + search query + filter tag, CRUD reference |
| `SquadViewModel` | Data squad, daily check-in, member management |
| `WellnessViewModel` | Mood selection + logging + history, wellness content |
| `SkripsiBotViewModel` | Chat messages, typing state, send/receive simulation |

### 4. **View** — UI Pure

View hanya **menampilkan UI dan mengirim event ke ViewModel**. Tidak ada business logic di View. View membaca state dari ViewModel menggunakan widget `Consumer` atau `context.watch<ViewModel>()` dari package `provider`.

Contoh:
```dart
// View membaca state dari ViewModel
final vm = context.watch<TimelineViewModel>();

// View mengirim event ke ViewModel
context.read<TimelineViewModel>().addMilestone(milestone);

// View menggunakan Consumer untuk rebuild partial
Consumer<TimelineViewModel>(
  builder: (_, vm, __) => Text('${vm.doneCount}/${vm.totalCount}'),
)
```

---

## 🏗️ Struktur Folder

```
lib/
├── main.dart                          ← Entry + MultiProvider setup
├── core/
│   ├── constants/app_constants.dart   ← Colors, strings, spacing
│   ├── theme/app_theme.dart           ← Material 3 theme
│   └── router/app_router.dart         ← GoRouter dengan auth guards
├── models/                            ← MODEL LAYER
│   ├── user_profile.dart
│   ├── milestone.dart
│   ├── consultation.dart
│   ├── reference_item.dart
│   ├── squad.dart
│   ├── mood_log.dart
│   ├── chat_message.dart
│   └── models.dart                    ← Barrel export
├── repositories/                      ← REPOSITORY LAYER (CRUD)
│   ├── auth_repository.dart
│   ├── milestone_repository.dart
│   ├── consultation_repository.dart
│   ├── reference_repository.dart
│   ├── squad_repository.dart
│   ├── wellness_repository.dart
│   └── chat_repository.dart
├── viewmodels/                        ← VIEWMODEL LAYER
│   ├── auth_viewmodel.dart
│   ├── timeline_viewmodel.dart
│   ├── consultation_viewmodel.dart
│   ├── reference_viewmodel.dart
│   ├── squad_viewmodel.dart
│   ├── wellness_viewmodel.dart
│   ├── skripsibot_viewmodel.dart
│   └── viewmodels.dart                ← Barrel export
├── features/                          ← VIEW LAYER (organized by feature)
│   ├── splash/
│   ├── onboarding/
│   ├── auth/                          ← login, register
│   ├── main_shell/                    ← bottom navigation
│   ├── dashboard/
│   ├── timeline/                      ← list + add milestone
│   ├── bimbingan/                     ← list + schedule
│   ├── references/                    ← list + add
│   ├── squad/
│   ├── wellness/                      ← mood + history
│   ├── skripsibot/                    ← AI chat
│   └── profile/                       ← profile + edit
├── shared/
│   └── widgets/                       ← Reusable widgets
└── data/
    └── mock_data.dart                 ← Seed data
```

---

## 🔄 Aliran Data (Data Flow)

```
┌─────────────┐   user action    ┌──────────────┐   call         ┌──────────────┐
│    View     │ ───────────────► │  ViewModel   │ ─────────────► │  Repository  │
│             │                  │              │                │              │
│ (Consumer / │ ◄──────────────  │ (Change-     │ ◄────────────  │   (CRUD)     │
│  watch VM)  │  notifyListeners │  Notifier)   │  data returned │              │
└─────────────┘                  └──────────────┘                └──────┬───────┘
                                                                        │
                                                                        ▼
                                                                 ┌──────────────┐
                                                                 │    Model     │
                                                                 │  (Data + BR) │
                                                                 └──────────────┘
```

**Contoh konkret: User menambah milestone**
1. **View** (AddMilestoneScreen): user submit form → `context.read<TimelineViewModel>().addMilestone(m)`
2. **ViewModel** (TimelineViewModel): menerima call, panggil `_repository.add(m)`, lalu `notifyListeners()`
3. **Repository** (MilestoneRepository): simpan ke in-memory list, lalu sort by due date
4. **Model** (Milestone): instance baru ditambahkan ke list
5. **View** (TimelineScreen): otomatis rebuild karena watch ViewModel → tampilkan milestone baru

---

## 🚀 Cara Menjalankan Aplikasi

### Prasyarat

- Flutter SDK 3.5.0 atau lebih baru
- Dart SDK 3.5+
- Android Studio dengan Android Emulator, atau Xcode dengan iOS Simulator
- Untuk iOS: macOS + CocoaPods (`brew install cocoapods`)

### Langkah-langkah

```bash
# 1. Clone repository
git clone git@github.com:ervandyr2512/skripsikita.git
cd skripsikita

# 2. Install dependencies
flutter pub get

# 3. Pastikan ada emulator/simulator yang berjalan
flutter devices

# 4. Run aplikasi
flutter run

# 5. (Opsional) Build APK
flutter build apk --debug
```

### Mode Demo vs Mode Cloud

Aplikasi memilih sumber data saat start (`lib/core/backend/app_backend.dart`):

- **Mode cloud (Firebase):** mode bawaan. Aplikasi terhubung ke proyek Firebase `skripsikita-app`. Akun memakai Firebase Authentication. Milestone, referensi, jadwal dan catatan bimbingan, mood, serta squad tersimpan di Cloud Firestore. Selama proyek masih di paket Spark, PDF artikel disimpan di perangkat (lihat di bawah).
- **Mode demo:** aktif jika Firebase tidak bisa diinisialisasi, atau jika aplikasi dijalankan dengan `flutter run --dart-define=SKRIPSIKITA_DEMO=true`. Semua data memakai data contoh lokal. Form login terisi akun demo:
  - **Email:** `rina.pratiwi@student.uc.ac.id`
  - **Password:** `password123`

### Proyek Firebase

Proyek `skripsikita-app` dibuat pada 17 Desember 2026 dengan paket Spark (gratis):

- **Authentication:** login Email/Password dan Google aktif.
- **Cloud Firestore:** database `(default)` di `asia-southeast2` (Jakarta). Lokasi ini tidak bisa diubah setelah database dibuat.
- **Aturan keamanan:** `firestore.rules` sudah di-deploy.
- **Aplikasi terdaftar:** Android dan iOS dengan id `com.skripsikita.skripsikita`. Konfigurasinya ada di `lib/firebase_options.dart`, `android/app/google-services.json`, dan `ios/Runner/GoogleService-Info.plist`.

**Masuk dengan Google.** Android memakai Credential Manager dan butuh sidik jari SHA-1 sertifikat penanda tangan APK yang terdaftar di aplikasi Android Firebase. Saat ini yang terdaftar adalah sertifikat debug laptop pengembang, yang juga dipakai untuk build rilis. Jika APK ditandatangani dengan kunci lain, daftarkan SHA-1 kunci itu lalu jalankan ulang `flutterfire configure`:

```bash
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android
firebase apps:android:sha:create <ANDROID_APP_ID> <SHA1>
```

Di iOS, client ID dibaca dari `GoogleService-Info.plist`, dan `REVERSED_CLIENT_ID` terdaftar sebagai URL scheme di `ios/Runner/Info.plist`. Akun Google yang baru pertama kali masuk mendapat profil berisi nama dan email; NIM dan prodi tampil sebagai "belum diisi". Di mode demo, tombol ini langsung masuk sebagai akun contoh. Emulator Android harus memakai image dengan Google Play services dan RAM minimal 4 GB, karena layar tambah akun Google memakai WebView.

Kunci API di berkas-berkas itu bukan rahasia. Kunci itu hanya menandai proyek, sedangkan akses data dijaga oleh aturan keamanan Firestore.

Perintah yang dipakai untuk menyiapkannya (butuh akses pemilik proyek):

```bash
firebase login
firebase projects:create skripsikita-app --display-name "SkripsiKita"
flutterfire configure --project=skripsikita-app --platforms=android,ios
firebase firestore:databases:create "(default)" --location asia-southeast2
firebase deploy --only auth,firestore:rules
```

`firebase.json` mencatat lokasi Firestore serta penyedia login Email/Password dan Google, jadi `firebase deploy` berikutnya tidak membuat database di lokasi lain. Email dukungan untuk layar persetujuan Google cukup diisi sekali saat penyedia Google pertama kali diaktifkan (lewat Firebase Console atau `supportEmail` di `firebase.json`), dan sengaja tidak disimpan di repo.

**Cloud Storage (PDF) dan paket Blaze.** Cloud Storage for Firebase hanya bisa dipakai pada paket Blaze. Selama proyek masih di paket Spark (gratis), PDF referensi disalin ke folder aplikasi di perangkat (`references/{uid}/{id}.pdf`), dan Firestore hanya mencatat nama berkas dan lokasinya. Setelah proyek di-upgrade ke Blaze:

```bash
firebase deploy --only storage
flutter run --dart-define=SKRIPSIKITA_CLOUD_STORAGE=true
```

Struktur data:

| Lokasi | Isi |
|---|---|
| `users/{uid}` | Profil mahasiswa (nama, NIM, prodi, pembimbing, target sidang) |
| `users/{uid}/milestones/{id}` | Milestone per BAB |
| `users/{uid}/references/{id}` | Referensi beserta metadata DOI dan lokasi PDF |
| `users/{uid}/consultations/{id}` | Jadwal, agenda, dan catatan hasil bimbingan (bisa dikaitkan ke milestone) |
| `users/{uid}/moods/{epochMs}` | Catatan mood harian |
| `users/{uid}/meta/squad` | Squad yang sedang diikuti |
| `squads/{id}` | Squad: nama, pembimbing, kode undangan, pemilik |
| `squads/{id}/members/{uid}` | Anggota squad dan rencana hari ini |
| `squads/{id}/activities/{id}` | Aktivitas squad (bergabung, berbagi rencana) |
| `squadCodes/{kode}` | Kode undangan → id squad |
| Storage `users/{uid}/references/{id}.pdf` | Berkas PDF artikel (maks. 25 MB, hanya dengan paket Blaze) |

Aturan keamanan hanya mengizinkan pemilik akun membaca dan mengubah datanya sendiri. Data squad hanya bisa dibaca anggotanya, dan bergabung hanya bisa dengan kode undangan yang benar.

**Pengingat H-1.** Pengingat tenggat milestone (pukul 09.00 sehari sebelumnya) dan jadwal bimbingan (24 jam sebelumnya) dijadwalkan sebagai notifikasi lokal di perangkat, jadi tidak butuh server atau paket Blaze. Izin notifikasi diminta saat pengguna pertama kali menambah milestone atau menjadwalkan bimbingan, dan pengingat bisa dimatikan di Profil → Pengaturan Notifikasi.

### Menguji alur cloud dengan Firebase Emulator

Alur cloud (daftar, masuk, milestone, referensi, dan aturan keamanan) bisa diuji di laptop tanpa proyek Firebase sungguhan. Emulator memakai proyek `demo-skripsikita` dan butuh Java 21 atau lebih baru.

```bash
firebase emulators:start --project demo-skripsikita
```

Di terminal lain:

```bash
flutter run --dart-define=SKRIPSIKITA_EMULATOR=true
```

Emulator Android terhubung ke laptop lewat `10.0.2.2` (build debug mengizinkan HTTP ke alamat itu), sedangkan simulator iOS lewat `127.0.0.1`. Data emulator bisa dilihat di http://127.0.0.1:4000.

Akun uji untuk demo (hanya ada di emulator, hilang saat emulator dimatikan). Buat ulang sebelum demo beserta beberapa milestone contoh:

```bash
python3 tool/isi_data_demo.py
```

| Nama | Email | Password |
|---|---|---|
| Rina Pratiwi | `mahasiswa.uji@skripsikita.test` | `UjiEmulator2026` |
| Dimas Arya | `teman.uji@skripsikita.test` | `UjiEmulator2026` |

Untuk mencoba squad, masuk dengan akun pertama di satu perangkat dan akun kedua di perangkat lain, lalu bergabung lewat kode undangan.

Uji aturan keamanan (dua akun uji mencoba membaca dan menulis data satu sama lain):

```bash
bash tool/uji_aturan_keamanan.sh
```

---

## ✨ Fitur Aplikasi

| # | Fitur | Deskripsi |
|---|---|---|
| 1 | **Smart Timeline & Milestone Tracker** | Pecah skripsi menjadi milestone kecil, visualisasi progres per BAB |
| 2 | **Bimbingan Hub** | Jadwalkan bimbingan (jadwal bentrok ditolak), tulis agenda, catat hasil per milestone, pengingat H-1 |
| 3 | **Reference Vault** | Simpan jurnal PDF, beri tag, generate sitasi APA |
| 4 | **Squad (Komunitas Sebaya)** | Buat squad atau bergabung lewat kode undangan, berbagi rencana harian secara langsung |
| 5 | **Wellness Corner & Mood Check** | Logging mood harian, grafik tren, konten wellness |
| 6 | **SkripsiBot AI Assistant** | Chatbot untuk diskusi struktur BAB & metodologi (mock AI) |

---

## 📦 Dependencies

| Package | Versi | Fungsi |
|---|---|---|
| `provider` | ^6.1.2 | State management (ChangeNotifierProvider untuk ViewModel) |
| `go_router` | ^14.6.2 | Declarative routing dengan auth guards |
| `shared_preferences` | ^2.3.3 | Persisten lokal untuk auth & onboarding flag |
| `fl_chart` | ^0.69.2 | Grafik mood history |
| `intl` | ^0.20.0 | Formatting tanggal Bahasa Indonesia |
| `google_fonts` | ^6.2.1 | Typography (Plus Jakarta Sans) |
| `flutter_localizations` | sdk | Lokalisasi widget Material |
| `uuid` | ^4.5.1 | Generate unique ID untuk entity baru |
| `firebase_core` | ^5.1.0 | Inisialisasi Firebase |
| `firebase_auth` | ^7.0.1 | Daftar, masuk, dan verifikasi email |
| `cloud_firestore` | ^7.1.0 | Penyimpanan milestone, referensi, dan profil (dengan cache offline) |
| `firebase_storage` | ^14.0.1 | Penyimpanan PDF artikel |
| `file_picker` | ^13.6.3 | Memilih PDF dari perangkat |

Paket uji: `fake_cloud_firestore`, `firebase_auth_mocks`, `firebase_storage_mocks`, dan `mock_exceptions` dipakai agar repository Firebase bisa diuji tanpa server.

---

## 🎯 Usability Improvements (Sesi 15)

Berdasarkan hasil **Usability Testing** dengan 5 partisipan (SUS score 79.0), berikut 5 perbaikan yang sudah diimplementasi:

| # | Improvement | Pain Point Yang Ditangani | File |
|---|---|---|---|
| 1 | **Reposisi SkripsiBot ke Bottom Nav** | P3 gagal menemukan SkripsiBot dari Quick Actions | `main_shell.dart`, `app_router.dart` |
| 2 | **Perbaiki Affordance Date Picker** | 3/5 partisipan bingung field clickable atau harus diketik | `add_milestone_screen.dart`, `schedule_consultation_screen.dart`, `register_screen.dart` |
| 3 | **Rename "Squad" → "Komunitas"** | P3 & P4 tidak familiar dengan istilah "Squad" | `main_shell.dart`, `squad_screen.dart`, `onboarding_screen.dart` |
| 4 | **In-App Feature Tour** | P1 & P2 skip onboarding lalu bingung dengan fitur | `feature_tour_overlay.dart`, `dashboard_screen.dart` |
| 5 | **Perjelas Upload Area Referensi** | P3 mencoba long-press & swipe dulu | `add_reference_screen.dart` |

Setiap perbaikan diberi komentar `UPDATE Sesi 15:` di kode untuk traceability.

---

## 🧪 Unit Testing & Widget Testing (AFL 3)

Project ini dilengkapi dengan **180 test cases** yang mencakup unit testing untuk model, repository, viewmodel, serta widget testing untuk komponen UI utama. Semua test mengikuti **pola Arrange-Act-Assert (AAA)** dengan komentar eksplisit di setiap test case.

### Struktur Folder Test

```
test/
├── widget_test.dart                              ← smoke test (1)
├── models/                                       ← MODEL UNIT TESTS (29 tests)
│   ├── milestone_test.dart                       ← Milestone (12 tests)
│   ├── mood_log_test.dart                        ← MoodLog (16 tests)
│   ├── reference_item_test.dart                  ← ReferenceItem (8 tests)
│   └── user_profile_test.dart                    ← UserProfile (8 tests)
├── repositories/                                 ← REPOSITORY UNIT TESTS (66 tests)
│   ├── milestone_repository_test.dart            ← MilestoneRepository (14 tests)
│   ├── reference_repository_test.dart            ← ReferenceRepository (14 tests)
│   ├── consultation_repository_test.dart         ← ConsultationRepository (10 tests)
│   ├── wellness_repository_test.dart             ← WellnessRepository (10 tests)
│   └── chat_repository_test.dart                 ← ChatRepository (14 tests)
├── viewmodels/                                   ← VIEWMODEL UNIT TESTS (40 tests)
│   ├── timeline_viewmodel_test.dart              ← TimelineViewModel (14 tests)
│   ├── wellness_viewmodel_test.dart              ← WellnessViewModel (10 tests)
│   ├── reference_viewmodel_test.dart             ← ReferenceViewModel (10 tests)
│   └── skripsibot_viewmodel_test.dart            ← SkripsiBotViewModel (9 tests)
└── widgets/                                      ← WIDGET TESTS (10 tests)
    └── login_widget_test.dart                    ← LoginScreen (10 tests)
```

### Fungsi yang Dipilih untuk Unit Testing

Untuk AFL 3, kami memilih beberapa **functionality dengan logic yang kaya** untuk diuji secara isolated:

#### 1. **`MoodLog.score` & `MoodLog.emoji`** — Calculation/Mapping Logic
Mapping enum `Mood` ke skor numerik (1-5) yang menjadi dasar perhitungan rata-rata mood mingguan. Test memverifikasi setiap dari 5 mood value menghasilkan skor yang benar dan emoji yang tepat.

#### 2. **`MilestoneRepository.add()` & filter operations** — Data Manipulation (CRUD)
Operasi CREATE/READ/UPDATE/DELETE pada koleksi milestone, plus filtering by chapter dan sorting by due date. Test memverifikasi data integrity setelah operasi mutasi.

#### 3. **`TimelineViewModel.overallProgress`** — Computed Property dengan Kasus Edge
Menghitung persentase milestone yang sudah selesai. Test mencakup edge case: list kosong (avoid division-by-zero), semua selesai (1.0), semua todo (0.0), dan setengah selesai (0.5).

#### 4. **`ChatRepository.generateReply()`** — Rule-based Business Logic
Logic mapping keyword user ke balasan SkripsiBot AI. Test memverifikasi tiap rule (BAB 1, gap, metode, halo, default) menghasilkan response yang sesuai dan bersifat case-insensitive.

#### 5. **`ReferenceRepository.search(query, tag)`** — Multi-Parameter Filtering
Mencari referensi berdasarkan kombinasi query teks + filter tag. Test memverifikasi case-insensitive search, kombinasi AND (query+tag), dan handling string kosong.

#### 6. **Login Form Validation (Widget Test)** — UI State Change
Memverifikasi `TextFormField` validator menampilkan pesan error yang benar untuk input invalid (email kosong, format salah, password pendek), dan toggle visibility password berfungsi.

### Pola Arrange-Act-Assert (AAA)

Setiap test mengikuti struktur ini secara eksplisit:

```dart
test('contoh test mengikuti AAA pattern', () {
  // ARRANGE — siapkan kondisi awal & data input
  final repo = MilestoneRepository();
  final milestone = Milestone(id: '1', title: 'Test', ...);

  // ACT — panggil function/method yang diuji
  repo.add(milestone);

  // ASSERT — verifikasi expected output
  expect(repo.getAll(), contains(milestone));
});
```

### Cara Menjalankan Test

```bash
# Jalankan semua test
flutter test

# Jalankan kategori tertentu
flutter test test/models/
flutter test test/repositories/
flutter test test/viewmodels/
flutter test test/widgets/

# Jalankan file spesifik
flutter test test/repositories/milestone_repository_test.dart

# Dengan coverage report
flutter test --coverage
```

### Hasil Eksekusi

```
✓ 176 tests passed in 5 seconds
✗ 0 tests failed
```

---

## 🧪 Verifikasi Build

```bash
flutter analyze        # → 0 error, 0 warning
flutter test           # → 176/176 tests passed
flutter build apk      # → app-debug.apk berhasil dibangun
```

---

## 💭 Refleksi MVVM (AFL 2 — 150 kata)

Menerapkan pola MVVM di Flutter mengajarkan saya bahwa **separation of concerns bukan sekadar teori akademik**, melainkan kebutuhan praktis ketika aplikasi mulai tumbuh kompleks. Pada iterasi sebelumnya, saya sempat menggunakan satu `ChangeNotifier` raksasa yang menampung semua state — hasilnya kode sulit dirawat dan view-nya terlalu tahu banyak tentang implementasi data.

Tantangan terbesar adalah **mendesain batas yang jelas antar lapisan**, terutama memutuskan apa yang menjadi tanggung jawab ViewModel versus Repository. Saya menetapkan aturan sederhana: Repository hanya untuk CRUD murni, ViewModel untuk state UI + komposisi logic, View untuk tampilan saja. Hasilnya luar biasa: ketika saya menambah fitur "Edit Profil", saya tidak perlu menyentuh satu pun View lain — cukup menambah method di AuthRepository + AuthViewModel.

Pelajaran terpenting: **MVVM membuat kode lebih testable**. Setiap ViewModel kini bisa diuji dengan mock Repository, tanpa perlu widget tree. Ini fondasi yang krusial untuk maintenance jangka panjang.

## 💭 Refleksi Unit Testing (AFL 3 — 180 kata)

Mengerjakan AFL 3 — menambahkan 176 unit & widget test ke aplikasi SkripsiKita — sangat membuktikan klaim refleksi AFL 2 di atas: **arsitektur MVVM yang bersih membuat testing terasa natural, bukan beban**. Karena setiap Repository dan ViewModel sudah terpisah dari widget tree, saya bisa membuat instance murni di test environment dengan `new Repository()` — tidak perlu mock framework yang rumit.

Tantangan terbesar adalah **memutuskan apa yang patut dites**. Awalnya saya tergoda menguji semuanya, termasuk getter sederhana — tapi saya sadar itu hanya membuat test suite lambat tanpa menambah confidence. Saya lalu memfokuskan tes pada (1) computed properties dengan edge case (seperti `overallProgress` yang harus avoid division-by-zero), (2) operasi CRUD yang melibatkan sorting/filtering, dan (3) rule-based logic seperti `generateReply()`.

Hal paling tidak terduga adalah **bug yang ditemukan saat menulis test**: rule `metodologi` di ChatRepository ternyata tidak pernah ter-trigger jika input mengandung "penelitian" karena rule "gap" dievaluasi lebih dulu. Saya tidak akan menemukan bug ini tanpa test. Sekarang saya percaya: **test bukan tugas tambahan, tapi alat berpikir desain yang membuat kode lebih kokoh.**

---

## 📄 Lisensi & Kredit

Dibangun sebagai assignment **AFL 2 — MVVM Implementation** dan **AFL 3 — Unit Testing Implementation** untuk mata kuliah **Mobile Application Development (IMT01303401)** di IMT UC Online.

Konsep awal dari **AFL 1 — Mobile App Concept Proposal**.

Dibuat dengan ❤️ menggunakan Flutter oleh **Ervandy Rangganata**.
