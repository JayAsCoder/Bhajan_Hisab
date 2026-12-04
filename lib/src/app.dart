import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'format.dart';
import 'models.dart';
import 'services.dart';

class AppRoot extends StatelessWidget {
  const AppRoot({super.key});
  @override
  Widget build(BuildContext context) {
    if (!AppConfig.isConfigured) return const SetupNeededPage();
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        return Supabase.instance.client.auth.currentSession == null
            ? const LoginPage()
            : const HouseholdGate();
      },
    );
  }
}

class SetupNeededPage extends StatelessWidget {
  const SetupNeededPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: const [
              Icon(Icons.account_balance_wallet, size: 64),
              SizedBox(height: 16),
              Text('ભજન હિસાબ', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
              SizedBox(height: 12),
              Text('એપ શરૂ કરવા માટે પહેલાં Supabase પ્રોજેક્ટ બનાવો અને SUPABASE_URL તથા SUPABASE_PUBLISHABLE_KEY સેટ કરો.', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
            ]),
          ),
        ),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _register = false;
  String? _error;

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
    try {
      if (_register) {
        await Supabase.instance.client.auth.signUp(email: _email.text.trim(), password: _password.text);
        if (mounted) setState(() => _error = 'ખાતું બનાવાયું. ઇમેઇલ ચકાસવાની જરૂર હોય તો ચકાસો, પછી લોગિન કરો.');
      } else {
        await Supabase.instance.client.auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = 'લોગિન થઈ શક્યું નથી: ${e.message}');
    } catch (_) {
      if (mounted) setState(() => _error = 'કંઈક ખોટું થયું. ફરી પ્રયાસ કરો.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  void dispose() { _email.dispose(); _password.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Icon(Icons.temple_hindu, size: 72, color: Color(0xFF6845A5)),
            const SizedBox(height: 12),
            const Text('જય શ્રી કૃષ્ણ', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const Text('ભજન હિસાબ', textAlign: TextAlign.center, style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
            const SizedBox(height: 32),
            TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'ઇમેઇલ', prefixIcon: Icon(Icons.email))),
            const SizedBox(height: 16),
            TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'પાસવર્ડ', prefixIcon: Icon(Icons.lock))),
            if (_error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 16))),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'કૃપા કરીને રાહ જુઓ...' : _register ? 'નવું ખાતું બનાવો' : 'લોગિન કરો')),
            TextButton(onPressed: _busy ? null : () => setState(() { _register = !_register; _error = null; }), child: Text(_register ? 'પહેલેથી ખાતું છે? લોગિન કરો' : 'નવું કુટુંબ ખાતું બનાવો')),
          ]),
        )))),
      );
}

class HouseholdGate extends StatefulWidget {
  const HouseholdGate({super.key});
  @override
  State<HouseholdGate> createState() => _HouseholdGateState();
}
class _HouseholdGateState extends State<HouseholdGate> {
  bool _busy = true;
  String? _householdId;
  String? _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final rows = await Supabase.instance.client.from('household_members').select('household_id').eq('user_id', uid).limit(1);
      if (rows.isNotEmpty) _householdId = rows.first['household_id'] as String;
    } catch (_) { _error = 'કુટુંબની માહિતી મળી નથી. ડેટાબેઝ સેટઅપ તપાસો.'; }
    if (mounted) setState(() => _busy = false);
  }
  @override
  Widget build(BuildContext context) {
    if (_busy) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_householdId != null) return HomePage(householdId: _householdId!);
    return HouseholdSetupPage(error: _error);
  }
}

class HouseholdSetupPage extends StatefulWidget {
  const HouseholdSetupPage({super.key, this.error});
  final String? error;
  @override
  State<HouseholdSetupPage> createState() => _HouseholdSetupPageState();
}
class _HouseholdSetupPageState extends State<HouseholdSetupPage> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;
  String? _message;
  Future<void> _run(String rpc) async {
    setState(() { _busy = true; _message = null; });
    try {
      final result = rpc == 'create_household'
          ? await Supabase.instance.client.rpc(rpc, params: {'p_name': _name.text.trim()})
          : await Supabase.instance.client.rpc(rpc, params: {'p_invite_code': _code.text.trim().toUpperCase()});
      if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => HomePage(householdId: result.toString())));
    } catch (e) { if (mounted) setState(() => _message = 'કામ થઈ શક્યું નથી. આમંત્રણ કોડ અથવા માહિતી તપાસો.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  void dispose() { _name.dispose(); _code.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('કુટુંબ સેટ કરો')), body: ListView(padding: const EdgeInsets.all(20), children: [
    const Text('તમારું કુટુંબ જોડો', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const SizedBox(height: 12),
    const Text('પ્રથમ વ્યક્તિ નવું કુટુંબ બનાવે. બાકીના સભ્યો આમંત્રણ કોડથી જોડાય.', style: TextStyle(fontSize: 18)),
    const SizedBox(height: 24),
    TextField(controller: _name, decoration: const InputDecoration(labelText: 'કુટુંબનું નામ')),
    const SizedBox(height: 12),
    FilledButton(onPressed: _busy ? null : () => _run('create_household'), child: const Text('નવું કુટુંબ બનાવો')),
    const Divider(height: 40),
    TextField(controller: _code, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'આમંત્રણ કોડ')),
    const SizedBox(height: 12),
    OutlinedButton(onPressed: _busy ? null : () => _run('join_household'), child: const Text('કુટુંબમાં જોડાઓ')),
    if (widget.error != null || _message != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(_message ?? widget.error!, style: const TextStyle(color: Colors.red))),
  ]));
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.householdId});
  final String householdId;
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  int _index = 0;
  late final _service = BhajanService(Supabase.instance.client);
  Future<void> _showInviteCode() async {
    try {
      final code = await Supabase.instance.client.rpc('get_household_invite_code', params: {'p_household_id': widget.householdId});
      if (!mounted) return;
      showDialog(context: context, builder: (context) => AlertDialog(title: const Text('કુટુંબનો આમંત્રણ કોડ'), content: SelectableText(code.toString(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 3)), actions: [TextButton(onPressed: () async { await Clipboard.setData(ClipboardData(text: code.toString())); if (context.mounted) Navigator.pop(context); }, child: const Text('કોડ કૉપી કરો')), FilledButton(onPressed: () => Navigator.pop(context), child: const Text('બંધ કરો'))]));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('આમંત્રણ કોડ મેળવી શકાયો નથી.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardTab(householdId: widget.householdId, service: _service),
      BhajansTab(householdId: widget.householdId, service: _service),
      MembersTab(householdId: widget.householdId, service: _service),
      AccountsTab(householdId: widget.householdId, service: _service),
      ExpensesTab(householdId: widget.householdId, service: _service),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('ભજન હિસાબ'), actions: [IconButton(tooltip: 'કુટુંબનો આમંત્રણ કોડ', onPressed: _showInviteCode, icon: const Icon(Icons.group_add)), IconButton(tooltip: 'લોગઆઉટ', onPressed: () => Supabase.instance.client.auth.signOut(), icon: const Icon(Icons.logout))]),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(height: 76, selectedIndex: _index, onDestinationSelected: (i) => setState(() => _index = i), destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'મુખ્ય'),
        NavigationDestination(icon: Icon(Icons.event_note), label: 'ભજન'),
        NavigationDestination(icon: Icon(Icons.people_alt_outlined), label: 'સભ્યો'),
        NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'હિસાબ'),
        NavigationDestination(icon: Icon(Icons.receipt_long), label: 'ખર્ચ'),
      ]),
    );
  }
}

class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key, required this.householdId, required this.service});
  final String householdId; final BhajanService service;
  @override
  State<DashboardTab> createState() => _DashboardTabState();
}
class _DashboardTabState extends State<DashboardTab> {
  late Future<Map<String, dynamic>> _future;
  @override
  void initState() { super.initState(); _future = widget.service.summary(widget.householdId); }
  Future<void> _refresh() async { setState(() => _future = widget.service.summary(widget.householdId)); await _future; }
  @override
  Widget build(BuildContext context) => RefreshIndicator(onRefresh: _refresh, child: ListView(padding: const EdgeInsets.all(16), children: [
    const Text('જય શ્રી કૃષ્ણ 🙏', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    const SizedBox(height: 6), const Text('આપના ભજનનો સંપૂર્ણ હિસાબ', style: TextStyle(fontSize: 17)),
    const SizedBox(height: 18),
    FutureBuilder<Map<String, dynamic>>(future: _future, builder: (context, snap) {
      if (snap.hasError) return ErrorCard(message: 'હિસાબ લોડ થઈ શક્યો નથી. ડેટાબેઝ સેટઅપ તપાસો.');
      if (!snap.hasData) return const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
      final d = snap.data!;
      return Column(children: [
        Row(children: [Expanded(child: StatCard(title: 'કુલ આવક', value: moneyFromPaise(d['total_income_paise'] as int? ?? 0), icon: Icons.south_west)), const SizedBox(width: 10), Expanded(child: StatCard(title: 'કુલ ખર્ચ', value: moneyFromPaise(d['total_expense_paise'] as int? ?? 0), icon: Icons.north_east))]),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: StatCard(title: 'સભ્યો', value: guNumber(d['member_count'] as int? ?? 0), icon: Icons.people)), const SizedBox(width: 10), Expanded(child: StatCard(title: 'ભજન', value: guNumber(d['bhajan_count'] as int? ?? 0), icon: Icons.music_note))]),
      ]);
    }),
    const SizedBox(height: 20),
    const Text('ઝડપી કામ', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
    const SizedBox(height: 10),
    FilledButton.icon(onPressed: () => _openAddBhajan(context), icon: const Icon(Icons.add), label: const Text('નવું ભજન ઉમેરો')),
    const SizedBox(height: 10),
    OutlinedButton.icon(onPressed: () => _openAddMember(context), icon: const Icon(Icons.person_add_alt_1), label: const Text('નવો સભ્ય ઉમેરો')),
  ]));
  Future<void> _openAddBhajan(BuildContext context) async { await showDialog(context: context, builder: (_) => AddBhajanDialog(householdId: widget.householdId, service: widget.service)); if (mounted) _refresh(); }
  Future<void> _openAddMember(BuildContext context) async { await showDialog(context: context, builder: (_) => AddMemberDialog(householdId: widget.householdId, service: widget.service)); if (mounted) _refresh(); }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.title, required this.value, required this.icon});
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary), const SizedBox(height: 10), Text(title, style: const TextStyle(fontSize: 16)), const SizedBox(height: 4), FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)))])));
}

class BhajansTab extends StatefulWidget {
  const BhajansTab({super.key, required this.householdId, required this.service});
  final String householdId; final BhajanService service;
  @override
  State<BhajansTab> createState() => _BhajansTabState();
}
class _BhajansTabState extends State<BhajansTab> {
  late Future<List<BhajanRecord>> _future;
  @override
  void initState() { super.initState(); _future = widget.service.bhajans(widget.householdId); }
  Future<void> _reload() async { setState(() => _future = widget.service.bhajans(widget.householdId)); await _future; }
  @override
  Widget build(BuildContext context) => Scaffold(body: FutureBuilder<List<BhajanRecord>>(future: _future, builder: (context, snap) {
    if (snap.hasError) return const Center(child: Text('ભજનની યાદી મળી નથી.'));
    if (!snap.hasData) return const Center(child: CircularProgressIndicator());
    if (snap.data!.isEmpty) return const Center(child: Text('હજુ કોઈ ભજન ઉમેર્યું નથી.', style: TextStyle(fontSize: 19)));
    final cards = snap.data!.map((b) => Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.music_note)),
        title: Text(b.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
        subtitle: Text('${guDate(b.heldOn)} • ${guNumber(b.attendeeCount)} સભ્યો'),
        trailing: Text(moneyFromPaise(b.collectionPaise), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      ),
    )).toList();
    return RefreshIndicator(onRefresh: _reload, child: ListView(padding: const EdgeInsets.all(12), children: cards));
  }), floatingActionButton: FloatingActionButton.extended(onPressed: () async { await showDialog(context: context, builder: (_) => AddBhajanDialog(householdId: widget.householdId, service: widget.service)); if (mounted) _reload(); }, icon: const Icon(Icons.add), label: const Text('નવું ભજન')));
}

class MembersTab extends StatefulWidget {
  const MembersTab({super.key, required this.householdId, required this.service});
  final String householdId; final BhajanService service;
  @override
  State<MembersTab> createState() => _MembersTabState();
}
class _MembersTabState extends State<MembersTab> {
  late Future<List<Member>> _future;
  @override
  void initState() { super.initState(); _future = widget.service.members(widget.householdId); }
  Future<void> _reload() async { setState(() => _future = widget.service.members(widget.householdId)); await _future; }
  @override
  Widget build(BuildContext context) => Scaffold(body: FutureBuilder<List<Member>>(future: _future, builder: (context, snap) {
    if (snap.hasError) return const Center(child: Text('સભ્યોની યાદી મળી નથી.'));
    if (!snap.hasData) return const Center(child: CircularProgressIndicator());
    if (snap.data!.isEmpty) return const Center(child: Text('હજુ કોઈ સભ્ય નથી.'));
    final cards = snap.data!.map((m) => Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person)),
        title: Text(m.name, style: const TextStyle(fontSize: 19)),
        subtitle: m.phone == null ? null : Text(m.phone!),
      ),
    )).toList();
    return RefreshIndicator(onRefresh: _reload, child: ListView(padding: const EdgeInsets.all(12), children: cards));
  }), floatingActionButton: FloatingActionButton.extended(onPressed: () async { await showDialog(context: context, builder: (_) => AddMemberDialog(householdId: widget.householdId, service: widget.service)); if (mounted) _reload(); }, icon: const Icon(Icons.person_add), label: const Text('સભ્ય ઉમેરો')));
}

class AccountsTab extends StatefulWidget {
  const AccountsTab({super.key, required this.householdId, required this.service});
  final String householdId; final BhajanService service;
  @override
  State<AccountsTab> createState() => _AccountsTabState();
}
class _AccountsTabState extends State<AccountsTab> {
  late Future<List<Map<String, dynamic>>> _future;
  @override
  void initState() { super.initState(); _future = widget.service.balances(widget.householdId); }
  Future<void> _reload() async { setState(() => _future = widget.service.balances(widget.householdId)); await _future; }
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(future: _future, builder: (context, snap) {
    if (snap.hasError) return const Center(child: Text('હિસાબ મળી શક્યો નથી.'));
    if (!snap.hasData) return const Center(child: CircularProgressIndicator());
    if (snap.data!.isEmpty) return const Center(child: Text('હજુ કોઈ હિસાબ નથી.'));
    final cards = snap.data!.map((r) => Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.account_balance_wallet)),
        title: Text(r['member_name'] as String, style: const TextStyle(fontSize: 19)),
        subtitle: Text('મળેલ: ${moneyFromPaise(r['earned_paise'] as int)}  •  ખર્ચ: ${moneyFromPaise(r['expense_paise'] as int)}'),
        trailing: Text(
          moneyFromPaise(r['balance_paise'] as int),
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: (r['balance_paise'] as int) >= 0 ? Colors.green : Colors.red),
        ),
      ),
    )).toList();
    return RefreshIndicator(onRefresh: _reload, child: ListView(padding: const EdgeInsets.all(12), children: cards));
  });
}

class ExpensesTab extends StatefulWidget {
  const ExpensesTab({super.key, required this.householdId, required this.service});
  final String householdId; final BhajanService service;
  @override
  State<ExpensesTab> createState() => _ExpensesTabState();
}
class _ExpensesTabState extends State<ExpensesTab> {
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.receipt_long, size: 64), const SizedBox(height: 16), const Text('ખર્ચનો હિસાબ', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)), const SizedBox(height: 8), const Text('વ્યક્તિગત અથવા સામૂહિક ખર્ચ ઉમેરો.', textAlign: TextAlign.center, style: TextStyle(fontSize: 17)), const SizedBox(height: 18), FilledButton.icon(onPressed: () => showDialog(context: context, builder: (_) => AddExpenseDialog(householdId: widget.householdId, service: widget.service)), icon: const Icon(Icons.add), label: const Text('ખર્ચ ઉમેરો'))])));
}

class AddMemberDialog extends StatefulWidget {
  const AddMemberDialog({super.key, required this.householdId, required this.service});
  final String householdId; final BhajanService service;
  @override
  State<AddMemberDialog> createState() => _AddMemberDialogState();
}
class _AddMemberDialogState extends State<AddMemberDialog> {
  final _name = TextEditingController(); final _phone = TextEditingController(); bool _busy = false;
  @override
  void dispose() { _name.dispose(); _phone.dispose(); super.dispose(); }
  Future<void> _save() async { setState(() => _busy = true); try { await widget.service.addMember(householdId: widget.householdId, name: _name.text, phone: _phone.text); if (mounted) Navigator.pop(context); } catch (e) { if (mounted) _showError(context, 'સભ્ય ઉમેરી શકાયો નથી.'); } finally { if (mounted) setState(() => _busy = false); } }
  @override
  Widget build(BuildContext context) => AlertDialog(title: const Text('નવો સભ્ય'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: _name, decoration: const InputDecoration(labelText: 'સભ્યનું નામ')), const SizedBox(height: 12), TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'મોબાઇલ નંબર (વૈકલ્પિક)'))]), actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('રદ કરો')), FilledButton(onPressed: _busy ? null : _save, child: const Text('સેવ કરો'))]);
}

class AddBhajanDialog extends StatefulWidget {
  const AddBhajanDialog({super.key, required this.householdId, required this.service});
  final String householdId; final BhajanService service;
  @override
  State<AddBhajanDialog> createState() => _AddBhajanDialogState();
}
class _AddBhajanDialogState extends State<AddBhajanDialog> {
  final _title = TextEditingController(); final _amount = TextEditingController(); DateTime _date = DateTime.now(); List<Member> _members = []; final Set<String> _selected = {}; bool _busy = false; String? _error;
  @override
  void initState() { super.initState(); _loadMembers(); }
  Future<void> _loadMembers() async { try { final list = await widget.service.members(widget.householdId); if (mounted) setState(() => _members = list); } catch (_) { if (mounted) setState(() => _error = 'સભ્યો લોડ થઈ શક્યા નથી.'); } }
  @override
  void dispose() { _title.dispose(); _amount.dispose(); super.dispose(); }
  String _previewShare() { try { return moneyFromPaise(rupeesToPaise(_amount.text) ~/ _selected.length); } catch (_) { return '—'; } }
  Future<void> _save() async { try { setState(() { _busy = true; _error = null; }); await widget.service.addBhajan(householdId: widget.householdId, title: _title.text, heldOn: _date, collectionPaise: rupeesToPaise(_amount.text), attendeeIds: _selected.toList()); if (mounted) Navigator.pop(context); } catch (e) { if (mounted) setState(() => _error = e is FormatException ? e.message : 'ભજન સેવ થઈ શક્યું નથી.'); } finally { if (mounted) setState(() => _busy = false); } }
  @override
  Widget build(BuildContext context) => AlertDialog(title: const Text('નવું ભજન ઉમેરો'), content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [TextField(controller: _title, decoration: const InputDecoration(labelText: 'ભજનનું નામ / સ્થળ')), const SizedBox(height: 12), OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100), locale: const Locale('gu')); if (d != null) setState(() => _date = d); }, icon: const Icon(Icons.calendar_month), label: Text('તારીખ: ${guDate(_date)}')), const SizedBox(height: 12), TextField(controller: _amount, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'કુલ મળેલી રકમ (₹)')), if (_selected.isNotEmpty && _amount.text.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('દરેકનો હિસ્સો આશરે: ${_previewShare()}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.green))), const SizedBox(height: 16), const Text('હાજર સભ્યો પસંદ કરો', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), if (_members.isEmpty) const Text('પહેલાં સભ્યો ઉમેરો.'), ..._members.map((m) => CheckboxListTile(value: _selected.contains(m.id), onChanged: (v) => setState(() { if (v == true) { _selected.add(m.id); } else { _selected.remove(m.id); } }), title: Text(m.name, style: const TextStyle(fontSize: 17)), controlAffinity: ListTileControlAffinity.leading, contentPadding: EdgeInsets.zero)), if (_selected.isNotEmpty && _amount.text.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('હાજર સભ્યો: ${guNumber(_selected.length)}', style: const TextStyle(fontWeight: FontWeight.bold))), if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red))]))), actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('રદ કરો')), FilledButton(onPressed: _busy || _members.isEmpty ? null : _save, child: const Text('ભજન સેવ કરો'))]);
}

class AddExpenseDialog extends StatefulWidget {
  const AddExpenseDialog({super.key, required this.householdId, required this.service});
  final String householdId; final BhajanService service;
  @override
  State<AddExpenseDialog> createState() => _AddExpenseDialogState();
}
class _AddExpenseDialogState extends State<AddExpenseDialog> {
  final _title = TextEditingController(); final _amount = TextEditingController(); List<Member> _members = []; final Set<String> _selected = {}; String _type = 'shared'; bool _busy = false; String? _error;
  @override
  void initState() { super.initState(); widget.service.members(widget.householdId).then((v) { if (mounted) setState(() => _members = v); }); }
  @override
  void dispose() { _title.dispose(); _amount.dispose(); super.dispose(); }
  Future<void> _save() async { try { setState(() { _busy = true; _error = null; }); await widget.service.addExpense(householdId: widget.householdId, title: _title.text, amountPaise: rupeesToPaise(_amount.text), type: _type, memberIds: _selected.toList()); if (mounted) Navigator.pop(context); } catch (e) { if (mounted) setState(() => _error = e is FormatException ? e.message : 'ખર્ચ સેવ થઈ શક્યો નથી.'); } finally { if (mounted) setState(() => _busy = false); } }
  @override
  Widget build(BuildContext context) => AlertDialog(title: const Text('ખર્ચ ઉમેરો'), content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: _title, decoration: const InputDecoration(labelText: 'ખર્ચની વિગત')), const SizedBox(height: 12), TextField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'રકમ (₹)')), const SizedBox(height: 12), DropdownButtonFormField<String>(value: _type, decoration: const InputDecoration(labelText: 'ખર્ચનો પ્રકાર'), items: const [DropdownMenuItem(value: 'shared', child: Text('સામૂહિક ખર્ચ')), DropdownMenuItem(value: 'individual', child: Text('વ્યક્તિગત ખર્ચ'))], onChanged: (v) => setState(() { _type = v!; _selected.clear(); })), const SizedBox(height: 12), const Align(alignment: Alignment.centerLeft, child: Text('ખર્ચમાં ભાગ લેનાર સભ્યો')), ..._members.map((m) => CheckboxListTile(value: _selected.contains(m.id), onChanged: (v) => setState(() { if (v == true) { if (_type == 'individual') _selected.clear(); _selected.add(m.id); } else { _selected.remove(m.id); } }), title: Text(m.name), controlAffinity: ListTileControlAffinity.leading)), if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red))]))), actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('રદ કરો')), FilledButton(onPressed: _busy ? null : _save, child: const Text('ખર્ચ સેવ કરો'))]);
}

class ErrorCard extends StatelessWidget {
  const ErrorCard({super.key, required this.message}); final String message;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(18), child: Text(message, style: const TextStyle(fontSize: 17))));
}
void _showError(BuildContext context, String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
