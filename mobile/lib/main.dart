import 'dart:convert';
import 'package:excel/excel.dart' as xl;
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
part 'editor.dart';
part 'showroom_card.dart';
part 'daily_trend.dart';
part 'demo.dart';

typedef J = Map<String, dynamic>;
const green = Color(0xff006451),
    ink = Color(0xff132f32),
    paper = Color(0xfff4f6f3),
    lime = Color(0xffdafa9c);
const uuid = Uuid();
String money(dynamic n) => n == null
    ? 'Belum lengkap'
    : 'Rp${NumberFormat.decimalPattern("id_ID").format(n)}';
String day(DateTime d) => d.toIso8601String().substring(0, 10);
DateTime now([String? zone]) => DateTime.now().toUtc().add(
  Duration(
    hours: zone == 'Asia/Jayapura'
        ? 9
        : zone == 'Asia/Makassar'
        ? 8
        : 7,
  ),
);
J clone(dynamic v) => jsonDecode(jsonEncode(v));
String error(Object e) => e.toString().replaceFirst('Exception: ', '');
void toast(BuildContext c, String s) {
  if (c.mounted)
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s)));
}

class Store extends ChangeNotifier {
  final demo = Demo();
  bool get owner => account['role'] == 'owner';
  final drafts = <String, J>{};
  J account = {}, cache = {}, board = {};
  String filter = '';
  int period = 0;
  static const customPeriod = 5;
  DateTimeRange? customRange;

  String get user => account['id'] ?? '';
  List rows(String kind) => cache[kind] ?? [];
  J branch(String id) => rows(
    'branches',
  ).firstWhere((x) => x['id'] == id, orElse: () => <String, dynamic>{});
  String name(String id) => branch(id)['data']?['name'] ?? id;
  String get query {
    final t = now(branch(filter)['data']?['zone']);
    final end = period == 4 ? t.subtract(const Duration(days: 1)) : t;
    final start = switch (period) {
      0 => t.subtract(Duration(days: t.weekday - DateTime.monday)),
      2 => t.subtract(const Duration(days: 6)),
      3 => DateTime(t.year, t.month),
      4 => end.subtract(const Duration(days: 13)),
      _ => t,
    };
    final custom = period == customPeriod ? customRange : null;
    return 'from=${day(custom?.start ?? start)}&to=${day(custom?.end ?? end)}&branch=${Uri.encodeComponent(filter)}';
  }

  Future<void> init() => switchTo(demo.boss);
  Future<void> switchTo(J person) async {
    account = person;
    filter = '';
    period = 0;
    customRange = null;
    await reload();
  }

  Future<J> read(String id) async => clone(drafts['$user/$id'] ?? {});
  Future<void> save(String id, J data) async {
    drafts['$user/$id'] = clone(data);
  }

  Future<void> reload() async {
    cache = demo.view(account);
    board = owner ? demo.dashboard(Uri.splitQueryString(query)) : {};
    notifyListeners();
  }

  Future<void> export(String type) async {
    final bytes = await report(board, type);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: type == 'pdf'
                ? 'application/pdf'
                : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          ),
        ],
        fileNameOverrides: ['Bejo-Demo.$type'],
      ),
    );
  }
}

final provider = ChangeNotifierProvider<Store>(
  (ref) => throw UnimplementedError(),
);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final s = Store();
  await s.init();
  runApp(
    ProviderScope(
      overrides: [provider.overrideWith((ref) => s)],
      child: const Bejo(),
    ),
  );
}

class Bejo extends StatelessWidget {
  const Bejo({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('id', 'ID'),
    supportedLocales: const [Locale('id', 'ID')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    ),
    home: Consumer(
      builder: (c, r, _) => Home(key: ValueKey(r.watch(provider).user)),
    ),
  );
}

Widget title(String s, {double top = 18}) => Padding(
  padding: EdgeInsets.only(top: top, bottom: 12),
  child: Text(
    s,
    style: const TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.w700,
      color: ink,
      letterSpacing: -.5,
    ),
  ),
);
Widget card(List<Widget> children, {Color color = Colors.white}) => Container(
  width: double.infinity,
  margin: const EdgeInsets.only(bottom: 12),
  padding: const EdgeInsets.all(17),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(21),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);
Widget pair(String a, dynamic b) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 5),
  child: Row(
    children: [
      Expanded(child: Text(a)),
      Flexible(
        child: Text(
          '$b',
          textAlign: TextAlign.end,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  ),
);
Widget bars(String heading, List? rows, {bool qty = false}) {
  if (rows == null || rows.isEmpty) return const SizedBox.shrink();
  final max = rows.fold<num>(
    1,
    (m, e) => e['value'].abs() > m ? e['value'].abs() : m,
  );
  return card([
    title(heading, top: 0),
    for (final r in rows) ...[
      Text(
        "${prettyDay(r['name'])}  ·  ${qty ? r['value'] : money(r['value'])}",
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      LinearProgressIndicator(
        borderRadius: BorderRadius.circular(6),
        minHeight: 7,
        value: r['value'].abs() / max,
        color: r['value'] < 0 ? Colors.red : green,
        backgroundColor: paper,
      ),
      const SizedBox(height: 9),
    ],
  ]);
}

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _Home();
}

class _Home extends ConsumerState<Home> with WidgetsBindingObserver {
  bool get owner => s.owner;
  int tab = 0;
  Future<void> roles() async {
    final choice = await showModalBottomSheet<J>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Simulasi offline'),
              subtitle: Text(
                'Data hanya berlaku selama sesi ini. Mulai ulang aplikasi untuk mengembalikan contoh awal.',
              ),
            ),
            for (final p in s.demo.people)
              ListTile(
                title: Text(p['name']),
                subtitle: Text(
                  p['role'] == 'owner'
                      ? 'Pemilik'
                      : s.demo.branchName(p['branch']),
                ),
                trailing: p['id'] == s.user ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(c, p),
              ),
          ],
        ),
      ),
    );
    if (mounted && choice != null) await s.switchTo(choice);
  }

  final _searchFocus = FocusNode();
  bool get _searching => _searchFocus.hasFocus || vehicleSearch.text.isNotEmpty;

  void _changeTab(int index) {
    _searchFocus.unfocus();
    setState(() => tab = index);
    if (owner && (index == 1 || index == 2) && s.filter.isNotEmpty) {
      s.filter = '';
      s.reload();
    }
  }

  String vehicleStatus = 'Semua';
  final vehicleSearch = TextEditingController();

  String _searchKey(String text) =>
      text.toLowerCase().replaceAll(RegExp(r'[\s.-]+'), '');

  bool _matchesVehicle(J data, String query) {
    if (vehicleStatus != 'Semua' && data['status'] != vehicleStatus)
      return false;
    return query.isEmpty ||
        _searchKey(data['plate']).contains(query) ||
        _searchKey(
          "${data['brand']} ${data['model']} ${data['type']}",
        ).contains(query);
  }

  late Store s;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    vehicleSearch.dispose();

    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) s.reload();
  }

  Future<void> edit(String kind, [J? e]) async {
    final branches = s
        .rows('branches')
        .where(
          (b) =>
              b['data']['type'] == (kind == 'menus' ? 'closings' : kind) ||
              kind == 'users',
        )
        .toList();
    String? id = e?['branch'];
    if (id == null && kind != 'branches') {
      if (branches.isEmpty) {
        toast(context, 'Tambahkan cabang terlebih dahulu');
        return;
      }
      id = branches.length == 1
          ? branches.first['id']
          : await showModalBottomSheet<String>(
              context: context,
              builder: (c) => SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final b in branches)
                      ListTile(
                        title: Text(b['data']['name']),
                        onTap: () => Navigator.pop(c, b['id']),
                      ),
                  ],
                ),
              ),
            );
      if (id == null) return;
    }
    if (!mounted) return;
    final key = 'draft/$kind/$id/${e?["id"] ?? "new"}';
    final draft = await s.read(key);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Editor(s, kind, id ?? '', key, e, draft),
      ),
    );
  }

  Widget shortcut(
    String label,
    IconData icon,
    VoidCallback fn, [
    String? sub,
  ]) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: CircleAvatar(
      backgroundColor: const Color(0xffe1f4ed),
      child: Icon(icon, color: green),
    ),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
    subtitle: sub == null ? null : Text(sub),
    trailing: const Icon(Icons.chevron_right),
    onTap: fn,
  );
  Future<void> _choosePeriod(int value) async {
    if (value == Store.customPeriod) {
      final today = now(s.branch(s.filter)['data']?['zone']);
      final selected = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1900),
        lastDate: today,
        currentDate: today,
        initialDateRange: s.period == Store.customPeriod
            ? s.customRange
            : (s.board['from'] != null &&
                      s.board['to'] != null &&
                      !DateTime.parse(s.board['to']).isAfter(today)
                  ? DateTimeRange(
                      start: DateTime.parse(s.board['from']),
                      end: DateTime.parse(s.board['to']),
                    )
                  : null),
        helpText: 'Pilih rentang tanggal',
        fieldStartLabelText: 'Tanggal awal',
        fieldEndLabelText: 'Tanggal akhir',
        saveText: 'Terapkan',
        confirmText: 'Terapkan',
        cancelText: 'Batal',
      );
      if (!mounted || selected == null) return;
      s.customRange = selected;
    } else if (value == s.period) {
      return;
    }
    s.period = value;
    await s.reload();
  }

  Widget _dateStrip() {
    final from = s.board['from'];
    final to = s.board['to'];
    Widget endpoint(String label, String? value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
          Text(
            prettyDay(value),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ],
      ),
    );
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _choosePeriod(Store.customPeriod),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 12,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      size: 19,
                      color: green,
                    ),
                    const SizedBox(width: 9),
                    endpoint('Tanggal awal', from),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 7),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: green,
                      ),
                    ),
                    endpoint('Tanggal akhir', to),
                  ],
                ),
              ),
            ),
          ),
          PopupMenuButton<int>(
            enabled: true,
            tooltip: 'Periode cepat',
            onSelected: _choosePeriod,
            icon: const Icon(Icons.expand_more, color: green),
            itemBuilder: (_) => [
              for (final e in periods.asMap().entries)
                CheckedPopupMenuItem(
                  value: e.key,
                  checked: e.key == s.period,
                  child: Text(e.value),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static const periods = [
    'Minggu ini',
    'Hari ini',
    '7 hari',
    'Bulan ini',
    '14 hari s.d. kemarin',
    'Rentang khusus',
  ];
  Widget _dashboardFilters() {
    final branches = <String, String>{
      '': 'Semua cabang',
      for (final b in s.rows('branches')) b['id']: b['data']['name'],
    };
    final from = DateTime.tryParse(s.board['from'] ?? '');
    final to = DateTime.tryParse(s.board['to'] ?? '');
    var range = periods[s.period];
    if (from != null && to != null) {
      final fmt = DateFormat('d MMM', 'id_ID');
      range = from.year != to.year
          ? "${DateFormat('dd/MM/yy').format(from)}–${DateFormat('dd/MM/yy').format(to)}"
          : from == to
          ? fmt.format(to)
          : "${from.month == to.month ? from.day : fmt.format(from)}–${fmt.format(to)}";
      if (from.year == to.year && to.year != now().year) range += " ${to.year}";
    }
    Widget picker<T>(
      IconData icon,
      String hint,
      String label,
      T current,
      Map<T, String> choices,
      ValueChanged<T> apply,
    ) => Expanded(
      child: PopupMenuButton<T>(
        tooltip: hint,
        enabled: true,
        position: PopupMenuPosition.under,
        onSelected: (value) {
          apply(value);
        },
        itemBuilder: (_) => [
          for (final option in choices.entries)
            CheckedPopupMenuItem<T>(
              value: option.key,
              checked: option.key == current,
              child: Text(option.value),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 16, color: green),
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              const Icon(Icons.expand_more, size: 16, color: Colors.black54),
            ],
          ),
        ),
      ),
    );
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          picker(
            Icons.storefront_outlined,
            'Pilih cabang',
            branches[s.filter] ?? 'Semua cabang',
            s.filter,
            branches,
            (v) {
              if (v == s.filter) return;
              s.filter = v;
              s.reload();
            },
          ),
          const SizedBox(height: 18, child: VerticalDivider(width: 1)),
          picker(
            Icons.calendar_today_outlined,
            'Periode · ${periods[s.period]}',
            range,
            s.period,
            periods.asMap(),
            _choosePeriod,
          ),
        ],
      ),
    );
  }

  List<Widget> overview(J b) => [
    if (s.filter.isEmpty) _summary(b),
    if (s.filter.isEmpty || s.branch(s.filter)['data']?['type'] == 'vehicles')
      _summary(b, car: true, open: () => _changeTab(1)),
    if (s.filter.isEmpty || s.branch(s.filter)['data']?['type'] == 'closings')
      _summary(b, car: false, open: () => _changeTab(2)),
    if (b['from'] != null && b['to'] != null)
      for (final kind in ['vehicles', 'closings'])
        if (s.filter.isEmpty || s.branch(s.filter)['data']?['type'] == kind)
          _DailyTrend(
            key: ValueKey("${s.filter}/$kind/${b['from']}/${b['to']}"),
            car: kind == 'vehicles',
            first: DateTime.parse(b['from']),
            last: DateTime.parse(b['to']),
            entries: s
                .rows(kind)
                .where((e) => s.filter.isEmpty || e['branch'] == s.filter),
          ),
    if ((b['warnings'] ?? []).isNotEmpty)
      card([
        title('Perlu diperiksa'),
        for (final w in b['warnings'])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: Text(w),
          ),
      ], color: const Color(0xffffedcd)),
  ];
  List<Widget> records(String k) {
    final car = k == 'vehicles';
    final query = car ? _searchKey(vehicleSearch.text) : '';
    final filterDates =
        owner && !car && s.board['from'] != null && s.board['to'] != null;
    final list = s
        .rows(k)
        .where((e) => s.filter == '' || e['branch'] == s.filter)
        .where((e) => !car || _matchesVehicle(e['data'], query))
        .where(
          (e) =>
              !filterDates ||
              (e['date'].compareTo(s.board['from']) >= 0 &&
                  e['date'].compareTo(s.board['to']) <= 0),
        )
        .toList();
    final b = s.board;
    return [
      if (car) ...[
        TextField(
          key: const ValueKey('vehicle-search'),
          controller: vehicleSearch,
          focusNode: _searchFocus,
          textInputAction: TextInputAction.search,
          scrollPadding: const EdgeInsets.only(bottom: 180),
          onChanged: (_) => setState(() {}),
          onTapOutside: (_) => FocusScope.of(context).unfocus(),
          decoration: InputDecoration(
            hintText: 'Cari pelat nomor atau nama mobil',
            hintStyle: const TextStyle(fontSize: 14),
            prefixIcon: const Icon(Icons.search, color: green),
            fillColor: Colors.white,
            isDense: true,
            suffixIcon: !_searching
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _searchFocus.unfocus();
                      setState(vehicleSearch.clear);
                    },
                  ),
          ),
        ),
        const SizedBox(height: 6),
      ],
      if (!car || !_searching) ...[
        if (owner) ...[_dateStrip(), const SizedBox(height: 10)],
        FilledButton.icon(
          onPressed: () => edit(k),
          icon: const Icon(Icons.add),
          label: Text(car ? 'Catat pembelian' : 'Tutup kas'),
        ),
        const SizedBox(height: 12),
        if (owner) _summary(b, car: car),
        if (owner && car)
          card([
            title('Persediaan saat ini'),
            Wrap(
              children: [
                _fact('Modal aktif', money(b['capital'])),
                _fact('Dana titipan', money(b['deposit'])),
                _fact('Perbaikan kumulatif', money(b['repairs'])),
                _fact(
                  'Margin penjualan',
                  "${NumberFormat.decimalPattern('id_ID').format(b['margin'] ?? 0)}%",
                ),
              ],
            ),
            Text("${b['active'] ?? 0} kendaraan aktif"),
          ]),
        if (owner && !car) ...[
          _fact('Laba kotor', money(b['gross'])),
          bars('Pembayaran', b['payments']),
          bars('Pengeluaran', b['costs']),
        ],
      ],
      if (car) ...[
        _statusSelector(
          vehicleStatus,
          states,
          (v) => setState(() => vehicleStatus = v),
          all: true,
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          card([
            Text(
              query.isEmpty
                  ? 'Belum ada kendaraan dengan status ini.'
                  : 'Mobil tidak ditemukan. Coba kata lain atau ubah filter status.',
            ),
          ]),
        for (final e in list) _vehicleTile(e, owner, () => edit(k, e)),
      ] else ...[
        title(filterDates ? 'Laporan dalam periode ini' : 'Semua laporan'),
        if (list.isEmpty) card([const Text('Belum ada transaksi.')]),
        for (final e in list)
          card([
            shortcut(
              s.name(e['branch']),
              Icons.receipt_long,
              () => edit(k, e),
              "${prettyDay(e['date'])} • Terkirim",
            ),
            if (owner) ...[
              Wrap(
                children: [
                  _fact('Omzet', money(e['data']['result']['paid'])),
                  _fact('Laba', money(e['data']['result']['profit'])),
                ],
              ),
              for (final w in e['data']['result']['warnings'] ?? [])
                Text(w, style: const TextStyle(color: Colors.deepOrange)),
            ],
          ]),
      ],
    ];
  }

  List<Widget> account() {
    final branches = s.rows('branches');
    final staff = s
        .rows('users')
        .where((e) => e['data']['role'] != 'owner')
        .toList();
    final menus = s.rows('menus');
    final String name = s.account['name'];
    String initial(String v) =>
        v.trim().isEmpty ? '?' : v.trim().characters.first.toUpperCase();
    Widget heading(String label, String kind) => Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 17,
              color: ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => edit(kind),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Tambah'),
        ),
      ],
    );
    Widget branchTile(J e) {
      final car = e['data']['type'] == 'vehicles';
      final accent = car ? green : const Color(0xff934210);
      final count = staff.where((u) => u['branch'] == e['id']).length;
      return Material(
        color: car ? const Color(0xffdaf2eb) : const Color(0xffffebd5),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => edit('branches', e),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.white,
                      radius: 17,
                      child: Icon(
                        car
                            ? Icons.directions_car_rounded
                            : Icons.storefront_rounded,
                        color: accent,
                        size: 20,
                      ),
                    ),
                    const Spacer(),
                    Icon(Icons.arrow_outward_rounded, color: accent, size: 17),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  e['data']['name'],
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  "$count karyawan · ${{'Asia/Jakarta': 'WIB', 'Asia/Makassar': 'WITA', 'Asia/Jayapura': 'WIT'}[e['data']['zone']] ?? e['data']['zone']}",
                  style: TextStyle(color: accent, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return [
      card([
        Row(
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: lime,
              child: Text(
                initial(name),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 23,
                  color: ink,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 21,
                    ),
                  ),
                  Text(
                    owner ? 'Pemilik usaha' : s.name(s.account['branch'] ?? ''),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Ganti peran',
              onPressed: roles,
              icon: const Icon(
                Icons.switch_account_rounded,
                color: Colors.white70,
                size: 21,
              ),
            ),
          ],
        ),
        if (owner) ...[
          const Divider(color: Colors.white24, height: 30),
          Row(
            children: [
              for (final item in [
                ('Cabang', branches.length),
                ('Karyawan', staff.length),
                ('Menu', menus.length),
              ])
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${item.$2}',
                        style: const TextStyle(
                          color: lime,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        item.$1,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ], color: ink),
      if (owner) ...[
        heading('Cabang usaha', 'branches'),
        for (int i = 0; i < branches.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: branchTile(branches[i])),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < branches.length
                        ? branchTile(branches[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        heading('Akses karyawan', 'users'),
        card([
          if (staff.isEmpty) const Text('Belum ada akun karyawan.'),
          for (final u in staff)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              onTap: () => edit('users', u),
              leading: CircleAvatar(
                radius: 19,
                backgroundColor: paper,
                child: Text(
                  initial(u['data']['name']),
                  style: const TextStyle(
                    color: green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                u['data']['name'],
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              subtitle: Text(s.name(u['branch'])),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    u['data']['active'] == true ? '● Aktif' : 'Nonaktif',
                    style: TextStyle(
                      fontSize: 12,
                      color: u['data']['active'] == true
                          ? green
                          : Colors.black54,
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            ),
        ]),
        card([
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.restaurant_menu, color: green),
            title: const Text(
              'Menu dan HPP',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('${menus.length} menu'),
            children: [
              TextButton.icon(
                onPressed: () => edit('menus'),
                icon: const Icon(Icons.add),
                label: const Text('Tambah menu'),
              ),
              for (final e in menus)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(e['data']['name']),
                  subtitle: Text(s.name(e['branch'])),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => edit('menus', e),
                ),
            ],
          ),
        ]),
      ],
    ];
  }

  @override
  Widget build(BuildContext c) {
    s = ref.watch(provider);
    final k = s.branch(s.account['branch'] ?? '')['data']?['type'];
    final names = owner
        ? ['Beranda', 'Showroom', 'Warung', 'Laporan', 'Akun']
        : ['Transaksi', 'Akun'];
    final icons = owner
        ? [
            Icons.home_outlined,
            Icons.directions_car_outlined,
            Icons.storefront_outlined,
            Icons.assessment_outlined,
            Icons.person_outline,
          ]
        : [Icons.receipt_long, Icons.person_outline];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          tab == 0 ? 'Bejo  /  ${s.account["name"]}' : names[tab],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton.icon(
            onPressed: roles,
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Demo'),
          ),
          IconButton(onPressed: s.reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 70,
        selectedIndex: tab,
        onDestinationSelected: _changeTab,
        indicatorColor: lime,
        destinations: [
          for (int i = 0; i < names.length; i++)
            NavigationDestination(icon: Icon(icons[i]), label: names[i]),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: s.reload,
        child: ListView(
          key: ValueKey(tab),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (owner && (tab == 0 || tab == 3)) ...[
              _dashboardFilters(),
              const SizedBox(height: 8),
            ],
            if (tab == names.length - 1)
              ...account()
            else if (!owner) ...[
              title(s.name(s.account['branch'] ?? '')),
              if (k != null) ...records(k),
            ] else if (tab == 0)
              ...overview(s.board)
            else if (tab < 3)
              ...records(tab == 1 ? 'vehicles' : 'closings')
            else ...[
              card([
                title('Ekspor rekap'),
                for (final t in ['pdf', 'xlsx'])
                  shortcut(t.toUpperCase(), Icons.share_outlined, () async {
                    try {
                      await s.export(t);
                    } catch (e) {
                      if (c.mounted) toast(c, error(e));
                    }
                  }),
              ]),
              title('Aktivitas terbaru'),
              for (final a in s.rows('reports/audit'))
                card([
                  Text("${a['actor']} • ${a['reason']}"),
                  Text(
                    "${a['snapshot']['kind']} • v${a['version']} • ${DateFormat('d MMM yyyy, HH.mm', 'id_ID').format(DateTime.parse(a['at']).toLocal())}",
                  ),
                  Text(a['entry']),
                ]),
            ],
          ],
        ),
      ),
    );
  }
}
