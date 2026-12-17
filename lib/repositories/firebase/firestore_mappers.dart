// MAPPER Firestore <-> Model
// Model tetap bebas dari dependensi Firebase; konversi dilakukan di sini.
// Struktur data:
//   users/{uid}                       -> profil mahasiswa
//   users/{uid}/milestones/{id}       -> milestone
//   users/{uid}/references/{id}       -> referensi
//   users/{uid}/consultations/{id}    -> jadwal & catatan bimbingan (Sprint 2)
//   users/{uid}/moods/{epochMs}       -> catatan mood (Sprint 2)
//   users/{uid}/meta/squad            -> squad yang diikuti (Sprint 2)
//   squads/{id}, squads/{id}/members/{uid}, squads/{id}/activities/{id},
//   squadCodes/{kode}                 -> squad bersama (Sprint 2)
// Berkas PDF: Cloud Storage users/{uid}/references/{id}.pdf

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/consultation.dart';
import '../../models/milestone.dart';
import '../../models/mood_log.dart';
import '../../models/reference_item.dart';
import '../../models/user_profile.dart';

DateTime _date(Object? v, {DateTime? fallback}) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v) ?? fallback ?? DateTime.now();
  return fallback ?? DateTime.now();
}

// ===== UserProfile =====
Map<String, dynamic> userProfileToMap(UserProfile u) => {
      'name': u.name,
      'email': u.email,
      'nim': u.nim,
      'prodi': u.prodi,
      'semester': u.semester,
      'supervisor': u.supervisor,
      'targetDefenseDate': Timestamp.fromDate(u.targetDefenseDate),
      'avatarSeed': u.avatarSeed,
    };

UserProfile userProfileFromMap(Map<String, dynamic> m) {
  final name = (m['name'] as String?) ?? '';
  return UserProfile(
    name: name,
    email: (m['email'] as String?) ?? '',
    nim: (m['nim'] as String?) ?? '',
    prodi: (m['prodi'] as String?) ?? '',
    semester: (m['semester'] as num?)?.toInt() ?? 1,
    supervisor: (m['supervisor'] as String?) ?? '',
    targetDefenseDate: _date(m['targetDefenseDate'],
        fallback: DateTime.now().add(const Duration(days: 120))),
    avatarSeed: (m['avatarSeed'] as String?) ??
        (name.isNotEmpty ? name[0].toUpperCase() : 'U'),
  );
}

// ===== Milestone =====
Map<String, dynamic> milestoneToMap(Milestone m) => {
      'title': m.title,
      'chapter': m.chapter,
      'description': m.description,
      'dueDate': Timestamp.fromDate(m.dueDate),
      'status': m.status.name,
      'priority': m.priority,
      'updatedAt': FieldValue.serverTimestamp(),
    };

Milestone milestoneFromMap(String id, Map<String, dynamic> m) => Milestone(
      id: id,
      title: (m['title'] as String?) ?? '',
      chapter: (m['chapter'] as String?) ?? 'BAB 1',
      description: (m['description'] as String?) ?? '',
      dueDate: _date(m['dueDate']),
      status: MilestoneStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => MilestoneStatus.todo,
      ),
      priority: (m['priority'] as num?)?.toInt() ?? 2,
    );

// ===== ReferenceItem =====
Map<String, dynamic> referenceToMap(ReferenceItem r) => {
      'title': r.title,
      'authors': r.authors,
      'year': r.year,
      'tag': r.tag,
      'fileName': r.fileName,
      'summary': r.summary,
      'starred': r.starred,
      'journal': r.journal,
      'volume': r.volume,
      'issue': r.issue,
      'pages': r.pages,
      'doi': r.doi,
      'url': r.url,
      'fileUrl': r.fileUrl,
      'storagePath': r.storagePath,
      'localPath': r.localPath,
    };

ReferenceItem referenceFromMap(String id, Map<String, dynamic> m) =>
    ReferenceItem(
      id: id,
      title: (m['title'] as String?) ?? '',
      authors: (m['authors'] as String?) ?? '',
      year: (m['year'] as num?)?.toInt() ?? DateTime.now().year,
      tag: (m['tag'] as String?) ?? 'Lainnya',
      fileName: (m['fileName'] as String?) ?? '',
      summary: (m['summary'] as String?) ?? '',
      starred: (m['starred'] as bool?) ?? false,
      journal: m['journal'] as String?,
      volume: m['volume'] as String?,
      issue: m['issue'] as String?,
      pages: m['pages'] as String?,
      doi: m['doi'] as String?,
      url: m['url'] as String?,
      fileUrl: m['fileUrl'] as String?,
      storagePath: m['storagePath'] as String?,
      localPath: m['localPath'] as String?,
    );

// ===== Consultation =====
Map<String, dynamic> consultationToMap(Consultation c) => {
      'scheduledAt': Timestamp.fromDate(c.scheduledAt),
      'durationMinutes': c.durationMinutes,
      'agenda': c.agenda,
      'supervisorName': c.supervisorName,
      'notes': c.notes,
      'completed': c.completed,
      'milestoneId': c.milestoneId,
      'updatedAt': FieldValue.serverTimestamp(),
    };

Consultation consultationFromMap(String id, Map<String, dynamic> m) =>
    Consultation(
      id: id,
      scheduledAt: _date(m['scheduledAt']),
      durationMinutes: (m['durationMinutes'] as num?)?.toInt() ?? 30,
      agenda: (m['agenda'] as String?) ?? '',
      supervisorName: (m['supervisorName'] as String?) ?? '',
      notes: m['notes'] as String?,
      completed: (m['completed'] as bool?) ?? false,
      milestoneId: m['milestoneId'] as String?,
    );

// ===== MoodLog =====
/// ID dokumen mood = waktu pencatatan dalam milidetik, sehingga satu catatan
/// bisa dihapus lewat waktunya saja.
String moodDocId(DateTime loggedAt) => '${loggedAt.millisecondsSinceEpoch}';

Map<String, dynamic> moodToMap(MoodLog m) => {
      'loggedAt': Timestamp.fromDate(m.loggedAt),
      'mood': m.mood.name,
      'note': m.note,
    };

MoodLog moodFromMap(Map<String, dynamic> m) => MoodLog(
      loggedAt: _date(m['loggedAt']),
      mood: Mood.values.firstWhere(
        (v) => v.name == m['mood'],
        orElse: () => Mood.neutral,
      ),
      note: m['note'] as String?,
    );
