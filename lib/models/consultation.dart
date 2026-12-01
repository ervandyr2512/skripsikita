// MODEL: Consultation
// Mewakili satu sesi bimbingan dengan dosen pembimbing.

class Consultation {
  final String id;
  DateTime scheduledAt;
  int durationMinutes;
  String agenda;
  String supervisorName;
  String? notes;
  bool completed;

  /// Milestone yang dibahas di sesi ini (opsional), agar hasil bimbingan
  /// terlihat juga dari Timeline.
  String? milestoneId;

  Consultation({
    required this.id,
    required this.scheduledAt,
    required this.durationMinutes,
    required this.agenda,
    required this.supervisorName,
    this.notes,
    this.completed = false,
    this.milestoneId,
  });

  DateTime get endsAt => scheduledAt.add(Duration(minutes: durationMinutes));

  /// Sesi sudah lewat tetapi hasilnya belum dicatat.
  bool get needsNotes => !completed && endsAt.isBefore(DateTime.now());
}
