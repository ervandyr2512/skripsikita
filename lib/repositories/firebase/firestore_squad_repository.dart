// REPOSITORY: FirestoreSquadRepository (PB-10)
// Squad dibagikan antarakun:
//   squads/{id}                     -> nama, pembimbing, kode undangan, pemilik
//   squads/{id}/members/{uid}       -> profil singkat + rencana hari ini
//   squads/{id}/activities/{autoId} -> umpan aktivitas squad
//   squadCodes/{kode}               -> kode undangan -> id squad
//   users/{uid}/meta/squad          -> squad yang sedang diikuti
// Aturan keamanan (firestore.rules) hanya mengizinkan anggota membaca squad,
// dan bergabung hanya bisa dengan kode undangan yang benar.
// Rencana harian anggota lain diperbarui secara langsung lewat snapshot.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../models/squad.dart';
import '../squad_repository.dart';

class FirestoreSquadRepository extends SquadRepository {
  final FirebaseFirestore _db;
  final DateTime Function() _clock;
  StreamSubscription<String?>? _uidSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _metaSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _squadSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _membersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _activitySub;
  String? _uid;
  String? _squadId;
  Map<String, dynamic>? _squadData;
  List<SquadMember> _members = const [];

  FirestoreSquadRepository(this._db, Stream<String?> uidChanges,
      {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(withSampleData: false) {
    _uidSub = uidChanges.listen(_bindUser);
  }

  @override
  String? get myId => _uid;

  @override
  bool get supportsEmailInvite => false;

  String get _todayKey {
    final d = _clock();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  DocumentReference<Map<String, dynamic>> _meta(String uid) =>
      _db.collection('users').doc(uid).collection('meta').doc('squad');

  DocumentReference<Map<String, dynamic>> _squadDoc(String id) =>
      _db.collection('squads').doc(id);

  // ====== BINDING ======
  void _bindUser(String? uid) {
    if (uid == _uid) return;
    _metaSub?.cancel();
    _bindSquad(null);
    _uid = uid;
    if (uid == null) return;
    // Squad baru diikat setelah server mengonfirmasi dokumen meta. Kalau
    // diikat dari salinan lokal, listener bisa sampai ke server sebelum
    // batch "gabung" tersimpan dan ditolak aturan keamanan (belum anggota).
    _metaSub = _meta(uid).snapshots(includeMetadataChanges: true).listen(
      (snap) {
        if (snap.metadata.hasPendingWrites) return;
        _bindSquad(snap.data()?['squadId'] as String?);
      },
      onError: (Object e) => debugPrint('Gagal memuat squad: $e'),
    );
  }

  void _bindSquad(String? squadId) {
    if (squadId == _squadId && squadId != null) return;
    _squadSub?.cancel();
    _membersSub?.cancel();
    _activitySub?.cancel();
    _squadId = squadId;
    _squadData = null;
    _members = const [];
    if (squadId == null) {
      setSquad(null);
      setActivities(const []);
      return;
    }
    final ref = _squadDoc(squadId);
    _squadSub = ref.snapshots().listen((snap) {
      _squadData = snap.data();
      _publish();
    }, onError: (Object e) => debugPrint('Gagal memuat squad: $e'));
    _membersSub = ref.collection('members').snapshots().listen((snap) {
      _members = snap.docs.map((d) => _memberFromMap(d.id, d.data())).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      _publish();
    }, onError: (Object e) => debugPrint('Gagal memuat anggota squad: $e'));
    _activitySub = ref
        .collection('activities')
        .orderBy('at', descending: true)
        .limit(30)
        .snapshots()
        .listen(
          (snap) =>
              setActivities(snap.docs.map((d) => _activityFromMap(d.data()))),
          onError: (Object e) => debugPrint('Gagal memuat aktivitas squad: $e'),
        );
  }

  void _publish() {
    final d = _squadData;
    final id = _squadId;
    if (d == null || id == null) {
      setSquad(null);
      return;
    }
    setSquad(Squad(
      id: id,
      name: (d['name'] as String?) ?? 'Squad',
      description: (d['description'] as String?) ?? '',
      supervisor: (d['supervisor'] as String?) ?? '',
      inviteCode: (d['inviteCode'] as String?) ?? '',
      defenseWindow: 16,
      members: _members,
    ));
  }

  // ====== MAPPERS ======
  SquadMember _memberFromMap(String uid, Map<String, dynamic> m) {
    final today = m['planDate'] == _todayKey;
    return SquadMember(
      memberId: uid,
      name: (m['name'] as String?) ?? 'Anggota',
      prodi: (m['prodi'] as String?) ?? '',
      avatar: (m['avatar'] as String?) ?? '?',
      colorValue: (m['colorValue'] as num?)?.toInt() ?? 0xFF3B5BFE,
      currentChapter: m['chapter'] as String?,
      checkedInToday: today,
      todayPlan: today ? m['plan'] as String? : null,
    );
  }

  Map<String, dynamic> _memberToMap(SquadMember me, String code) => {
        'name': me.name,
        'prodi': me.prodi,
        'avatar': me.avatar,
        'colorValue': me.colorValue,
        if (me.currentChapter != null) 'chapter': me.currentChapter,
        'code': code,
        'joinedAt': FieldValue.serverTimestamp(),
      };

  SquadActivity _activityFromMap(Map<String, dynamic> m) {
    final at = m['at'];
    return SquadActivity(
      name: (m['name'] as String?) ?? 'Anggota',
      avatar: (m['avatar'] as String?) ?? '?',
      colorValue: (m['colorValue'] as num?)?.toInt() ?? 0xFF3B5BFE,
      action: (m['action'] as String?) ?? '',
      at: at is Timestamp ? at.toDate() : _clock(),
    );
  }

  Map<String, dynamic> _activityToMap(SquadMember who, String action) => {
        'uid': _uid,
        'name': who.name,
        'avatar': who.avatar,
        'colorValue': who.colorValue,
        'action': action,
        // Waktu dari perangkat agar urutan langsung benar sebelum server
        // membalas (serverTimestamp masih kosong di snapshot lokal).
        'at': Timestamp.fromDate(_clock()),
      };

  Future<String?> _commit(WriteBatch batch, String failMessage) async {
    try {
      await batch.commit().timeout(const Duration(seconds: 15));
      return null;
    } on TimeoutException {
      return 'Koneksi lambat atau terputus. Coba lagi saat online.';
    } on FirebaseException catch (e) {
      debugPrint('$failMessage: ${e.code} ${e.message}');
      return failMessage;
    }
  }

  // ====== ACTIONS ======
  @override
  Future<String?> createSquad({
    required String name,
    required String description,
    required String supervisor,
    required SquadMember me,
  }) async {
    final uid = _uid;
    if (uid == null) return 'Masuk dulu untuk membuat squad.';
    String? code;
    try {
      for (var i = 0; i < 5 && code == null; i++) {
        final candidate = SquadRepository.newInviteCode();
        final taken =
            (await _db.collection('squadCodes').doc(candidate).get()).exists;
        if (!taken) code = candidate;
      }
    } on FirebaseException catch (e) {
      debugPrint('Gagal memeriksa kode squad: ${e.code}');
      return 'Gagal membuat squad. Periksa koneksi lalu coba lagi.';
    }
    if (code == null) return 'Gagal membuat kode squad. Coba lagi.';

    final squadRef = _db.collection('squads').doc();
    final batch = _db.batch()
      ..set(squadRef, {
        'name': name,
        'description': description,
        'supervisor': supervisor,
        'inviteCode': code,
        'ownerUid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..set(_db.collection('squadCodes').doc(code), {
        'squadId': squadRef.id,
        'name': name,
        'supervisor': supervisor,
        'ownerUid': uid,
      })
      ..set(squadRef.collection('members').doc(uid), _memberToMap(me, code))
      ..set(squadRef.collection('activities').doc(),
          _activityToMap(me, 'membuat $name'));
    _leaveInBatch(batch);
    batch.set(_meta(uid), {'squadId': squadRef.id});
    return _commit(batch, 'Gagal membuat squad. Coba lagi.');
  }

  @override
  Future<String?> joinByCode(String code, SquadMember me) async {
    final uid = _uid;
    if (uid == null) return 'Masuk dulu untuk bergabung ke squad.';
    final norm = SquadRepository.normalizeCode(code);
    if (norm.length != 6) return 'Kode squad terdiri dari 6 huruf atau angka.';

    final DocumentSnapshot<Map<String, dynamic>> codeSnap;
    try {
      codeSnap = await _db.collection('squadCodes').doc(norm).get();
    } on FirebaseException catch (e) {
      debugPrint('Gagal membaca kode squad: ${e.code}');
      return 'Gagal memeriksa kode. Periksa koneksi lalu coba lagi.';
    }
    final squadId = codeSnap.data()?['squadId'] as String?;
    if (squadId == null) {
      return 'Kode squad tidak ditemukan. Periksa lagi kodenya.';
    }
    final squadName = (codeSnap.data()?['name'] as String?) ?? 'squad ini';
    if (squadId == _squadId) return 'Kamu sudah bergabung di $squadName.';

    final ref = _squadDoc(squadId);
    final batch = _db.batch()
      ..set(ref.collection('members').doc(uid), _memberToMap(me, norm))
      ..set(ref.collection('activities').doc(),
          _activityToMap(me, 'bergabung ke $squadName 👋'));
    _leaveInBatch(batch);
    batch.set(_meta(uid), {'squadId': squadId});
    final error = await _commit(batch, 'Gagal bergabung ke squad. Coba lagi.');
    if (error != null) return error;

    // Batas anggota diperiksa setelah bergabung, karena daftar anggota hanya
    // boleh dibaca oleh anggota squad.
    try {
      final members = await ref.collection('members').get();
      if (members.size > SquadRepository.maxMembers) {
        await (_db.batch()
              ..delete(ref.collection('members').doc(uid))
              ..delete(_meta(uid)))
            .commit();
        return '$squadName sudah penuh (maksimal ${SquadRepository.maxMembers} orang).';
      }
    } on FirebaseException catch (e) {
      debugPrint('Gagal memeriksa jumlah anggota: ${e.code}');
    }
    return null;
  }

  /// Keluar dari squad lama (jika ada) di batch yang sama.
  void _leaveInBatch(WriteBatch batch) {
    final uid = _uid;
    final old = _squadId;
    if (uid != null && old != null) {
      batch.delete(_squadDoc(old).collection('members').doc(uid));
    }
  }

  @override
  void shareTodayPlan(String plan, {String? chapter}) {
    final uid = _uid;
    final squadId = _squadId;
    final me = getMe();
    super.shareTodayPlan(plan, chapter: chapter);
    if (uid == null || squadId == null || me == null) return;
    final ref = _squadDoc(squadId);
    (_db.batch()
          ..set(
              ref.collection('members').doc(uid),
              {
                'plan': plan,
                'planDate': _todayKey,
                if (chapter != null) 'chapter': chapter,
                'updatedAt': FieldValue.serverTimestamp(),
              },
              SetOptions(merge: true))
          ..set(ref.collection('activities').doc(),
              _activityToMap(me, 'berbagi rencana: "$plan"')))
        .commit()
        .catchError((Object e) => debugPrint('Gagal membagikan rencana: $e'));
  }

  @override
  Future<void> leaveSquad() async {
    final uid = _uid;
    final squadId = _squadId;
    if (uid == null || squadId == null) return;
    final batch = _db.batch()
      ..delete(_squadDoc(squadId).collection('members').doc(uid))
      ..delete(_meta(uid));
    await _commit(batch, 'Gagal keluar dari squad.');
  }

  @override
  void dispose() {
    _activitySub?.cancel();
    _membersSub?.cancel();
    _squadSub?.cancel();
    _metaSub?.cancel();
    _uidSub?.cancel();
    super.dispose();
  }
}
