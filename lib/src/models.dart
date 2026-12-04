class Member {
  const Member({required this.id, required this.name, this.phone, this.active = true});
  final String id;
  final String name;
  final String? phone;
  final bool active;
  factory Member.fromMap(Map<String, dynamic> map) => Member(
        id: map['id'] as String,
        name: map['name'] as String,
        phone: map['phone'] as String?,
        active: map['active'] as bool? ?? true,
      );
}

class BhajanRecord {
  const BhajanRecord({required this.id, required this.title, required this.heldOn, required this.collectionPaise, required this.attendeeCount});
  final String id;
  final String title;
  final DateTime heldOn;
  final int collectionPaise;
  final int attendeeCount;
  factory BhajanRecord.fromMap(Map<String, dynamic> map) => BhajanRecord(
        id: map['id'] as String,
        title: map['title'] as String,
        heldOn: DateTime.parse(map['held_on'] as String),
        collectionPaise: map['collection_paise'] as int,
        attendeeCount: map['attendee_count'] as int? ?? 0,
      );
}

class MemberBalance {
  const MemberBalance({required this.member, required this.balancePaise, required this.earnedPaise, required this.expensePaise});
  final Member member;
  final int balancePaise;
  final int earnedPaise;
  final int expensePaise;
}
