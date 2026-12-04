import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';

class BhajanService {
  BhajanService(this.client);
  final SupabaseClient client;

  Future<List<Member>> members(String householdId) async {
    final rows = await client.from('members').select().eq('household_id', householdId).eq('active', true).order('name');
    return rows.map(Member.fromMap).toList();
  }

  Future<void> addMember({required String householdId, required String name, String? phone}) async {
    await client.from('members').insert({'household_id': householdId, 'name': name.trim(), 'phone': phone?.trim().isEmpty == true ? null : phone?.trim()});
  }

  Future<List<BhajanRecord>> bhajans(String householdId) async {
    final rows = await client.from('bhajans').select('*, attendance(id)').eq('household_id', householdId).order('held_on', ascending: false);
    return rows.map((row) => BhajanRecord.fromMap({...row, 'attendee_count': (row['attendance'] as List).length})).toList();
  }

  Future<void> addBhajan({
    required String householdId,
    required String title,
    required DateTime heldOn,
    required int collectionPaise,
    required List<String> attendeeIds,
  }) async {
    if (title.trim().isEmpty) throw Exception('ભજનનું નામ અથવા સ્થળ લખો.');
    if (collectionPaise < 0) throw Exception('રકમ યોગ્ય નથી.');
    if (attendeeIds.isEmpty) throw Exception('ઓછામાં ઓછા એક હાજર સભ્ય પસંદ કરો.');
    await client.rpc('record_bhajan', params: {
      'p_household_id': householdId,
      'p_title': title.trim(),
      'p_held_on': heldOn.toIso8601String().split('T').first,
      'p_collection_paise': collectionPaise,
      'p_attendee_ids': attendeeIds,
    });
  }

  Future<void> addExpense({
    required String householdId,
    required String title,
    required int amountPaise,
    required String type,
    required List<String> memberIds,
    DateTime? spentOn,
  }) async {
    if (title.trim().isEmpty || amountPaise <= 0 || memberIds.isEmpty) throw Exception('ખર્ચની બધી વિગતો ભરો.');
    await client.rpc('record_expense', params: {
      'p_household_id': householdId,
      'p_title': title.trim(),
      'p_amount_paise': amountPaise,
      'p_expense_type': type,
      'p_member_ids': memberIds,
      'p_spent_on': (spentOn ?? DateTime.now()).toIso8601String().split('T').first,
    });
  }

  Future<List<Map<String, dynamic>>> balances(String householdId) async {
    final rows = await client.from('member_balances').select().eq('household_id', householdId).order('member_name');
    return rows;
  }

  Future<Map<String, dynamic>> summary(String householdId) async {
    final row = await client.from('household_summary').select().eq('household_id', householdId).single();
    return row;
  }
}
