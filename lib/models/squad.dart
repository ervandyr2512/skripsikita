// MODEL: Squad, SquadMember & SquadActivity
// Squad = kelompok kecil mahasiswa dengan dosen pembimbing yang sama.

class SquadMember {
  /// ID anggota: uid di mode cloud. Data contoh memakai nama sebagai ID.
  final String? memberId;
  final String name;
  final String prodi;
  final String avatar;
  final bool checkedInToday; // sudah berbagi rencana hari ini
  final String? currentChapter; // progres BAB yang terlihat oleh squad
  final bool invited; // undangan terkirim, belum bergabung
  final String? todayPlan; // rencana yang dibagikan hari ini
  final int colorValue; // warna avatar di daftar aktivitas

  const SquadMember({
    this.memberId,
    required this.name,
    required this.prodi,
    required this.avatar,
    this.checkedInToday = false,
    this.currentChapter,
    this.invited = false,
    this.todayPlan,
    this.colorValue = 0xFF3B5BFE,
  });

  String get id => memberId ?? name;

  SquadMember copyWith(
          {bool? checkedInToday, String? todayPlan, String? currentChapter}) =>
      SquadMember(
        memberId: memberId,
        name: name,
        prodi: prodi,
        avatar: avatar,
        checkedInToday: checkedInToday ?? this.checkedInToday,
        currentChapter: currentChapter ?? this.currentChapter,
        invited: invited,
        todayPlan: todayPlan ?? this.todayPlan,
        colorValue: colorValue,
      );
}

class Squad {
  final String id;
  final String name;
  final String description;
  final List<SquadMember> members;
  final int defenseWindow; // weeks from now
  final String supervisor;
  final String inviteCode;

  const Squad({
    this.id = '',
    required this.name,
    required this.description,
    required this.members,
    required this.defenseWindow,
    this.supervisor = '',
    this.inviteCode = '',
  });

  Squad copyWith({List<SquadMember>? members}) => Squad(
        id: id,
        name: name,
        description: description,
        members: members ?? this.members,
        defenseWindow: defenseWindow,
        supervisor: supervisor,
        inviteCode: inviteCode,
      );

  List<SquadMember> get activeMembers =>
      members.where((m) => !m.invited).toList();
}

class SquadActivity {
  final String name;
  final String avatar;
  final int colorValue;
  final String action;
  final DateTime at;

  const SquadActivity({
    required this.name,
    required this.avatar,
    required this.colorValue,
    required this.action,
    required this.at,
  });
}
