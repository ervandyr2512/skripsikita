// MODEL: Squad, SquadMember & SquadActivity
// Squad = kelompok kecil mahasiswa dengan dosen pembimbing yang sama.

class SquadMember {
  final String name;
  final String prodi;
  final String avatar;
  final bool checkedInToday; // sudah berbagi rencana hari ini
  final String? currentChapter; // progres BAB yang terlihat oleh squad
  final bool invited; // undangan terkirim, belum bergabung

  const SquadMember({
    required this.name,
    required this.prodi,
    required this.avatar,
    this.checkedInToday = false,
    this.currentChapter,
    this.invited = false,
  });

  SquadMember copyWith({bool? checkedInToday}) => SquadMember(
        name: name,
        prodi: prodi,
        avatar: avatar,
        checkedInToday: checkedInToday ?? this.checkedInToday,
        currentChapter: currentChapter,
        invited: invited,
      );
}

class Squad {
  final String name;
  final String description;
  final List<SquadMember> members;
  final int defenseWindow; // weeks from now
  final String supervisor;
  final String inviteCode;

  const Squad({
    required this.name,
    required this.description,
    required this.members,
    required this.defenseWindow,
    this.supervisor = '',
    this.inviteCode = '',
  });

  Squad copyWith({List<SquadMember>? members}) => Squad(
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
