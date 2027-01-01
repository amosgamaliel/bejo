part of 'main.dart';

const cats = [
  'Pengeluaran malam',
  'Belanja malam',
  'Belanja sayuran',
  'Barang lain',
  'Belanja gudang',
  'Ayam dan sate-satean',
];
const states = ['Pembelian', 'Perbaikan', 'Siap Dijual', 'Terjual'];
const steps = [
  'Stok dan penjualan',
  'Pengeluaran',
  'Pembayaran',
  'Konsumsi',
  'Periksa dan kirim',
];

class Editor extends StatefulWidget {
  final Store s;
  final String kind, branch, keyId;
  final J? entry;
  final J draft;
  const Editor(
    this.s,
    this.kind,
    this.branch,
    this.keyId,
    this.entry,
    this.draft, {
    super.key,
  });
  @override
  State<Editor> createState() => _Editor();
}

class _Editor extends State<Editor> {
  Store get s => widget.s;
  String get k => widget.kind;
  bool get old => widget.entry != null;
  bool get locked => !owner && old;
  late J b, d;
  int step = 0;
  bool busy = false;
  bool editingVehicle = false;
  bool correctingClosing = false;
  final scroll = ScrollController();
  List get menus =>
      s.rows('menus').where((e) => e['branch'] == widget.branch).toList();
  String get today => day(now(s.branch(widget.branch)['data']?['zone']));
  J price(J m) {
    final h =
        (m['data']['history'] as List)
            .where((e) => e['date'].compareTo(b['date']) <= 0)
            .toList()
          ..sort((a, b) => b['date'].compareTo(a['date']));
    return h.isEmpty ? {} : h.first;
  }

  J item(J m) => {
    'menu': m['id'],
    'name': m['data']['name'],
    'price': price(m)['price'] ?? 0,
    'start': 0,
    'add': 0,
    'left': 0,
    'sold': 0,
    'damaged': 0,
    'adjust': 0,
  };
  @override
  void initState() {
    super.initState();
    init();
  }

  void init() {
    b = {
      'branch': widget.branch,
      'date': today,
      'key': uuid.v4(),
      'version': 0,
      if (old) ...clone(widget.entry),
    };
    if (widget.draft.isNotEmpty) {
      b = widget.draft;
      d = b['data'];
      return;
    }
    d = b['data'] ?? <String, dynamic>{};
    b['data'] = d;
    if (k == 'users') {
      d['login'] = (b['id'] ?? '').split(':').last;
      d['active'] ??= true;
    }
    if (k == 'branches') {
      d['zone'] ??= 'Asia/Jakarta';
      d['type'] ??= 'closings';
    }
    if (k == 'menus' && old) {
      b['date'] = today;
      d.addAll(price(b));
    }
    if (!old && k == 'vehicles')
      d.addAll({
        'status': states.first,
        'ledger': [],
        for (final i in [
          'broker',
          'travel',
          'extra',
          'km',
          'saleBroker',
          'saleTravel',
          'saleExtra',
        ])
          i: 0,
      });
    if (!old && k == 'closings') {
      final last = s
          .rows(k)
          .where(
            (e) =>
                e['branch'] == widget.branch && e['date'].compareTo(today) < 0,
          )
          .firstOrNull;
      d.addAll({
        'items': [
          for (final m in menus)
            {
              ...item(m),
              'start':
                  (last?['data']['items'] as List?)
                      ?.where((i) => i['menu'] == m['id'])
                      .firstOrNull?['left'] ??
                  0,
            },
        ],
        'discount': 0,
        'fee': 0,
        'expenses': [],
        'meals': [],
        'payments': <J>[
          for (final n in ['Tunai', 'QRIS', 'Gojek/GoFood'])
            {'name': n, 'amount': 0},
        ],
      });
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() fn) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) toast(context, error(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (k == 'users') return;
    await s.save(widget.keyId, b);
  }

  Future<void> send() async {
    await save();
    for (final x in [d, ...d['expenses'] ?? []]) {
      if (x['photo'] != null) {
        x['file'] = await s.upload(widget.branch, x['photo']);
        x.remove('photo');
        await save();
      }
    }
    await s.request(k, b);
    await s.save(widget.keyId, {});
    await s.reload();
    if (mounted) {
      Navigator.pop(context);
      toast(context, 'Tersimpan di server');
    }
  }

  Widget field(
    J x,
    String key,
    String label, {
    bool number = false,
    bool lock = false,
  }) {
    final rupiah =
        number &&
        const {
          'buy',
          'broker',
          'travel',
          'extra',
          'sell',
          'saleBroker',
          'saleTravel',
          'saleExtra',
          'amount',
          'price',
          'hpp',
          'fee',
          'discount',
        }.contains(key);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: TextFormField(
        key: ValueKey('${identityHashCode(x)}$key'),
        enabled: !lock,
        initialValue: rupiah && x[key] != null
            ? NumberFormat.decimalPattern('id_ID').format(x[key])
            : x[key]?.toString() ?? '',
        inputFormatters: rupiah ? [_RupiahInput()] : null,
        obscureText: key == 'password',
        keyboardType: number
            ? TextInputType.numberWithOptions(signed: key == 'adjust')
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label.replaceAll(' (Rp)', ''),
          prefixText: rupiah ? 'Rp ' : null,
        ),
        onChanged: (v) => setState(() {
          x[key] = number
              ? (v.isEmpty && key == 'hpp'
                    ? null
                    : int.tryParse(v.replaceAll('.', '')) ??
                          (v.isEmpty ? 0 : -1))
              : v;
        }),
      ),
    );
  }

  Widget n(J x, String key, String label, [bool lock = false]) =>
      field(x, key, label, number: true, lock: lock);
  Widget two(Widget a, Widget b) => Row(
    children: [
      Expanded(child: a),
      const SizedBox(width: 8),
      Expanded(child: b),
    ],
  );
  Widget select(
    J x,
    String key,
    String label,
    List choices, {
    bool lock = false,
    Map? labels,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: x[key],
        decoration: InputDecoration(labelText: label),
        items: [
          for (final v in choices)
            DropdownMenuItem<String>(value: v, child: Text(labels?[v] ?? v)),
        ],
        onChanged: lock ? null : (v) => setState(() => x[key] = v),
      ),
    );
  }

  Widget dateInput(J x, String key, String label, [bool lock = false]) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.calendar_month),
        title: Text(label),
        subtitle: Text(prettyDay(x[key])),
        onTap: lock
            ? null
            : () async {
                final when = await showDatePicker(
                  context: context,
                  initialDate:
                      DateTime.tryParse(x[key] ?? '') ?? DateTime.parse(today),
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2100),
                );
                if (when != null)
                  setState(() {
                    x[key] = day(when);
                    if (k == 'closings' && !old)
                      for (final i in d['items']) {
                        final m = menus.firstWhere((e) => e['id'] == i['menu']);
                        i['price'] = price(m)['price'] ?? 0;
                      }
                  });
              },
      );
  Widget photo(J x, {bool viewOnly = false}) => Column(
    children: [
      if (x['photo'] != null)
        Image.memory(base64Decode(x['photo']), height: 100),
      if (x['file'] != null)
        TextButton(
          onPressed: () => run(() async {
            final res = await s.request('attachments/${x['file']}');
            await launchUrl(Uri.parse(res['url']));
          }),
          child: const Text('Buka lampiran'),
        ),
      if (!viewOnly)
        OutlinedButton.icon(
          onPressed: () => run(() async {
            final a = await ImagePicker().pickImage(
              source: ImageSource.gallery,
              maxWidth: 1400,
              imageQuality: 75,
            );
            if (a != null) {
              final bytes = await a.readAsBytes();
              if (mounted) setState(() => x['photo'] = base64Encode(bytes));
            }
          }),
          icon: const Icon(Icons.photo_outlined),
          label: const Text('Pilih foto'),
        ),
    ],
  );
  Widget add(String text, List list, J row) => TextButton.icon(
    onPressed: () => setState(() => list.add(row)),
    icon: const Icon(Icons.add),
    label: Text(text),
  );
  Widget remove(List list, J row) => Align(
    alignment: Alignment.centerRight,
    child: IconButton(
      onPressed: () => setState(() => list.remove(row)),
      icon: const Icon(Icons.delete_outline),
    ),
  );
  List<Widget> admin() => [
    card([
      field(d, 'name', 'Nama'),
      if (k == 'users') ...[
        field(d, 'login', 'Nama pengguna', lock: old),
        field(
          d,
          'password',
          old
              ? 'Kata sandi baru (opsional)'
              : 'Kata sandi • minimal 10 karakter',
        ),
        SwitchListTile(
          value: d['active'],
          onChanged: (v) => setState(() => d['active'] = v),
          title: const Text('Aktif'),
        ),
      ],
      if (k == 'branches') ...[
        select(
          d,
          'type',
          'Bisnis',
          ['vehicles', 'closings'],
          labels: const {'vehicles': 'Showroom', 'closings': 'Warung'},
          lock: old,
        ),
        select(d, 'zone', 'Zona waktu', [
          'Asia/Jakarta',
          'Asia/Makassar',
          'Asia/Jayapura',
        ]),
      ],
      if (k == 'menus') ...[
        field(d, 'unit', 'Satuan stok'),
        field(d, 'salesUnit', 'Satuan jual'),
        dateInput(b, 'date', 'Berlaku mulai'),
        n(d, 'price', 'Harga jual (Rp)'),
        n(d, 'hpp', 'HPP (Rp) • kosong jika belum tahu'),
        for (final h in d['history'] ?? [])
          pair(
            prettyDay(h['date']),
            "${money(h['price'])} / ${money(h['hpp'])}",
          ),
      ],
    ]),
  ];
  List<Widget> vehicleForm() {
    int balance = 0;
    final ledger = <Widget>[];
    final count = locked ? widget.entry!['data']['ledger'].length : 0;
    for (final l in d['ledger']) {
      final lock = ledger.length < count;
      balance +=
          ((l['amount'] ?? 0) as int) * (l['kind'] == 'Deposit' ? 1 : -1);
      final line = _logLine(l, balance);
      ledger.add(
        lock
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: line,
              )
            : ExpansionTile(
                key: ObjectKey(l),
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: (l['name'] ?? '').isEmpty,
                title: line,
                children: [
                  dateInput(l, 'date', 'Tanggal'),
                  select(l, 'kind', 'Transaksi', [
                    'Deposit',
                    'Perbaikan',
                    'Pengembalian',
                  ]),
                  field(l, 'name', 'Deskripsi'),
                  n(l, 'amount', 'Nominal'),
                  remove(d['ledger'], l),
                ],
              ),
      );
    }
    final pos = old ? states.indexOf(widget.entry!['data']['status']) : 0;
    return [
      card([
        title('Status kendaraan'),
        _statusSelector(
          d['status'],
          owner ? states : states.skip(pos).take(old ? 2 : 1).toList(),
          (v) => setState(() => d['status'] = v),
        ),
        for (final e in {
          'brand': 'Merek',
          'model': 'Model',
          'type': 'Tipe',
          'plate': 'Nomor polisi',
          'color': 'Warna',
          'seller': 'Beli dari',
        }.entries)
          field(d, e.key, e.value, lock: locked),
        two(n(d, 'year', 'Tahun', locked), n(d, 'km', 'Kilometer', locked)),
        dateInput(b, 'date', 'Tanggal pembelian', locked),
        for (final e in {
          'buy': 'Harga beli',
          'broker': 'Mediator beli',
          'travel': 'Akomodasi beli',
          'extra': 'Biaya tambahan beli',
        }.entries)
          n(d, e.key, e.value, locked),
      ]),
      card([
        title('Buku perbaikan'),
        _fact('Saldo titipan', money(balance)),
        ...ledger.reversed,
      ]),
      add('Tambah transaksi', d['ledger'], {
        'date': today,
        'amount': 0,
        'kind': 'Deposit',
      }),
      if (d['status'] == 'Terjual')
        card([
          title('Penjualan'),
          dateInput(d, 'saleDate', 'Tanggal jual'),
          field(d, 'buyer', 'Jual ke'),
          for (final e in {
            'sell': 'Harga jual',
            'saleBroker': 'Mediator jual',
            'saleTravel': 'Akomodasi jual',
            'saleExtra': 'Biaya tambahan jual',
          }.entries)
            n(d, e.key, e.value),
        ]),
      card([field(d, 'note', 'Catatan'), photo(d)]),
      if (owner && old)
        card([
          title('Rekap tersimpan'),
          for (final e in {
            'capital': 'Modal',
            'repair': 'Perbaikan',
            'balance': 'Saldo deposit',
            if (widget.entry!['data']['status'] == 'Terjual') ...{
              'net': 'Harga jual net',
              'profit': 'Laba',
            },
          }.entries)
            _fact(e.value, money(d['result'][e.key])),
          if (widget.entry!['data']['status'] == 'Terjual') ...[
            pair('Margin', "${d['result']['margin']}%"),
            pair('Lama penyimpanan', "${d['result']['days']} hari"),
          ],
        ]),
    ];
  }

  List<Widget> food() {
    final items = d['items'] as List,
        expenses = d['expenses'] as List,
        meals = d['meals'] as List,
        payments = d['payments'] as List;
    final labels = {for (final i in items) i['menu']: i['name']};
    if (step == 0)
      return [
        dateInput(b, 'date', 'Tanggal operasional', old),
        for (final i in items)
          card([
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(i['name']),
              subtitle: Text(
                "${i['sold']} terjual  •  ${money(i['sold'] * i['price'])}",
              ),
              children: [
                Text(
                  menus
                      .where((m) => m['id'] == i['menu'])
                      .map(
                        (m) =>
                            "Stok: ${m['data']['unit']}   Jual: ${m['data']['salesUnit']}",
                      )
                      .join(),
                ),
                two(n(i, 'start', 'Sebelumnya'), n(i, 'add', 'Baru')),
                two(n(i, 'left', 'Sisa'), n(i, 'sold', 'Terjual')),
                n(i, 'price', 'Harga jual satuan'),
                two(n(i, 'damaged', 'Rusak'), n(i, 'adjust', 'Penyesuaian ±')),
                if (i['damaged'] != 0 || i['adjust'] != 0)
                  field(i, 'reason', 'Alasan'),
              ],
            ),
          ]),
        for (final m in menus)
          if (!labels.containsKey(m['id']))
            add("Tambah ${m['data']['name']}", items, item(m)),
      ];
    if (step == 1)
      return [
        for (final e in expenses)
          card([
            select(e, 'category', 'Kategori', cats),
            field(e, 'name', 'Barang / uraian'),
            two(n(e, 'qty', 'Jumlah'), n(e, 'price', 'Harga satuan')),
            if (e['qty'] == 0)
              n(e, 'amount', 'Total langsung')
            else
              pair('Total', money(e['qty'] * e['price'])),
            field(e, 'source', 'Sumber pembayaran'),
            field(e, 'note', 'Keterangan'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Biaya operasional'),
              subtitle: const Text('Matikan untuk bahan yang sudah masuk HPP.'),
              value: e['operating'],
              onChanged: (v) => setState(() => e['operating'] = v),
            ),
            photo(e),
            remove(expenses, e),
          ]),
        add('Tambah pengeluaran', expenses, {
          'category': cats.first,
          'operating': true,
          'qty': 0,
          'price': 0,
          'amount': 0,
          'source': 'Kas',
        }),
      ];
    if (step == 2)
      return [
        card([
          const Text(
            'Masukkan penerimaan sesudah diskon, sebelum biaya platform.',
          ),
          for (final p in payments) ...[
            field(p, 'name', 'Metode'),
            n(p, 'amount', 'Diterima (Rp)'),
            if (payments.indexOf(p) > 2) remove(payments, p),
          ],
          add('Metode lain', payments, {'name': '', 'amount': 0}),
          n(d, 'discount', 'Diskon penjualan'),
          n(d, 'fee', 'Biaya platform'),
        ]),
      ];
    if (step == 3)
      return [
        for (final m in meals)
          card([
            field(m, 'name', 'Nama karyawan'),
            select(m, 'menu', 'Lauk', labels.keys.toList(), labels: labels),
            n(m, 'qty', 'Jumlah'),
            remove(meals, m),
          ]),
        add('Tambah konsumsi', meals, {
          'menu': labels.keys.firstOrNull,
          'qty': 1,
        }),
      ];
    int paid = 0, sales = 0, out = d['fee'];
    final warnings = <String>[];
    for (final p in payments) {
      paid += p['amount'] as int;
    }
    for (final e in expenses) {
      out += (e['qty'] == 0 ? e['amount'] : e['price'] * e['qty']) as int;
    }
    for (final i in items) {
      sales += (i['price'] * i['sold']) as int;
      final m = menus.where((x) => x['id'] == i['menu']).firstOrNull?['data'];
      final eaten = meals
          .where((x) => x['menu'] == i['menu'])
          .fold<int>(0, (v, x) => v + (x['qty'] as int));
      final gap =
          i['start'] +
          i['add'] +
          i['adjust'] -
          i['sold'] -
          i['left'] -
          i['damaged'] -
          eaten;
      if (gap != 0 && m?['unit'] == m?['salesUnit'])
        warnings.add("${i['name']} • selisih stok $gap");
    }
    final gap = paid - sales + d['discount'];
    if (gap != 0) warnings.add('Selisih omzet ${money(gap)}');
    return [
      card([
        pair('Penjualan barang', money(sales)),
        pair('Diskon', money(d['discount'])),
        pair('Omzet', money(paid)),
        pair('Pengeluaran', money(out)),
        const Divider(),
        pair('Sisa harian', money(paid - out)),
      ]),
      if (warnings.isNotEmpty)
        card([
          for (final w in warnings) Text(w),
        ], color: const Color(0xffffedcd)),
      field(d, 'note', warnings.isEmpty ? 'Catatan' : 'Jelaskan semua selisih'),
      if (owner && old)
        CheckboxListTile(
          value: b['refreshCost'] == true,
          onChanged: (v) => setState(() => b['refreshCost'] = v),
          title: const Text('Hitung ulang HPP sesuai tanggal laporan'),
        ),
    ];
  }

  Widget _expenseBreakdown(List expenses, int fee, int total) {
    if (expenses.isEmpty && fee == 0)
      return const Text('Tidak ada pengeluaran.');
    int sum(List<J> rows) =>
        rows.fold<int>(0, (v, e) => v + (e['amount'] as int));
    final groups = <String, List<J>>{};
    var ops = 0;
    for (final J e in expenses) {
      (groups[e['category']] ??= []).add(e);
      if (e['operating'] == true) ops += e['amount'] as int;
    }
    final sorted = groups.entries.toList()
      ..sort((a, b) => sum(b.value).compareTo(sum(a.value)));
    final parts = [
      ('Belanja', total - ops - fee, green),
      ('Operasional', ops, const Color(0xffb54e16)),
      ('Platform', fee, const Color(0xff6554b2)),
    ];
    Widget item(J e) {
      final operating = e['operating'] == true;
      final qty = e['qty'] ?? 0;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              e['name'],
              style: const TextStyle(fontWeight: FontWeight.w600, color: ink),
            ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  money(e['amount']),
                  style: TextStyle(
                    color: operating ? parts[1].$3 : green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (qty > 1)
                  Text(
                    "$qty × ${money(e['price'])}",
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
            Text(
              "${operating ? 'Operasional' : 'Belanja'} · ${e['source']}",
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            if (e['file'] != null) photo(e, viewOnly: true),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          money(total),
          style: const TextStyle(
            color: ink,
            fontWeight: FontWeight.w800,
            fontSize: 24,
          ),
        ),
        if (total > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                for (final p in parts)
                  if (p.$2 > 0)
                    Expanded(
                      flex: p.$2,
                      child: Container(height: 9, color: p.$3),
                    ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            for (final p in parts)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    p.$1,
                    style: TextStyle(
                      color: p.$3,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    money(p.$2),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ink,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 14),
        for (final group in sorted)
          Container(
            margin: const EdgeInsets.only(bottom: 7),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ExpansionTile(
              key: ValueKey(group.key),
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 13,
                vertical: 2,
              ),
              childrenPadding: const EdgeInsets.symmetric(horizontal: 13),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              title: Text(
                group.key,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ink,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                "${money(sum(group.value))}  ·  ${group.value.length} item",
                style: const TextStyle(fontSize: 13, color: green),
              ),
              children: [for (final e in group.value) item(e)],
            ),
          ),
        if (fee > 0)
          Text(
            "Biaya platform ${money(fee)} sudah termasuk dalam total.",
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
      ],
    );
  }

  Widget _menuInfo(J item, J? menu) {
    final format = NumberFormat.decimalPattern('id_ID');
    String amount(String key, String unit) =>
        "${format.format(item[key])} ${item[unit] ?? menu?[unit] ?? ''}".trim();
    final sold = amount('sold', 'salesUnit');
    final salesUnit = item['salesUnit'] ?? menu?['salesUnit'] ?? 'unit';
    final left = amount('left', 'unit');
    return Material(
      key: ValueKey(item['menu']),
      color: paper,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          builder: (_) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title(item['name']),
                  Text("Terjual $sold · Sisa $left"),
                  const SizedBox(height: 12),
                  Wrap(
                    children: [
                      _fact('Harga satuan', money(item['price'])),
                      _fact('Omzet', money(item['sub'])),
                    ],
                  ),
                  const Divider(),
                  Wrap(
                    children: [
                      for (final f in const {
                        'start': 'Awal',
                        'add': 'Masuk',
                        'eaten': 'Konsumsi',
                        'damaged': 'Rusak',
                        'adjust': 'Penyesuaian',
                      }.entries)
                        _fact(f.value, format.format(item[f.key] ?? 0)),
                    ],
                  ),
                  if ((item['reason'] ?? '').toString().trim().isNotEmpty)
                    Text(item['reason']),
                ],
              ),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item['name'],
                style: const TextStyle(
                  color: ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                "${money(item['price'])}/$salesUnit",
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
              Text(
                "Omzet ${money(item['sub'])}",
                style: const TextStyle(
                  color: green,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Terjual $sold',
                style: const TextStyle(fontSize: 12, color: ink),
              ),
              Text(
                'Sisa $left',
                style: TextStyle(
                  fontSize: 12,
                  color: item['left'] == 0 ? const Color(0xffad4215) : ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _closingDetail() {
    // Read the submitted snapshot even if a local correction draft exists.
    final entry = widget.entry!;
    final J data = entry['data'];
    final J? result = data['result'];
    final List payments = data['payments'],
        expenses = data['expenses'],
        meals = data['meals'],
        items = data['items'];
    final paid = payments.fold<int>(0, (v, p) => v + (p['amount'] as int));
    final out = expenses.fold<int>(
      data['fee'],
      (v, e) => v + (e['amount'] as int),
    );
    final names = {for (final i in items) i['menu']: i['name']};
    final units = {for (final m in menus) m['id']: m['data']};
    final List warnings = result?['warnings'] ?? [];
    Widget section(IconData icon, String label, List<Widget> children) => Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        leading: Icon(icon, color: green),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    Widget line(String label, String detail) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold, color: ink),
          ),
          Text(detail, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail laporan'),
        actions: [
          if (owner)
            TextButton.icon(
              onPressed: busy
                  ? null
                  : () => setState(() => correctingClosing = true),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text('Koreksi'),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          children: [
            card([
              Text(
                "${s.name(entry['branch'])} · ${prettyDay(entry['date'])}",
                style: const TextStyle(
                  color: lime,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              const Text('Omzet', style: TextStyle(color: Colors.white70)),
              FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  money(paid),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              if (owner)
                Text(
                  "Estimasi laba · ${money(result?['profit'])}",
                  style: const TextStyle(
                    color: lime,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ], color: ink),
            card([
              Wrap(
                spacing: 6,
                children: [
                  _fact('Pengeluaran', money(out)),
                  _fact('Sisa kas', money(paid - out)),
                ],
              ),
            ], color: const Color(0xffffedd9)),
            if (warnings.isNotEmpty)
              card([
                const Text(
                  'Perlu diperiksa',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                for (final w in warnings) Text(w),
              ], color: const Color(0xffffedcd)),
            if ((data['note'] ?? '').toString().trim().isNotEmpty ||
                data['file'] != null)
              card([
                const Text(
                  'Catatan',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(data['note'] ?? ''),
                photo(data, viewOnly: true),
              ]),
            if (owner && widget.draft.isNotEmpty)
              const Text('Ada draf lokal. Buka Koreksi untuk melanjutkan.'),
            section(Icons.payments_outlined, 'Pembayaran', [
              for (final p in payments) _fact(p['name'], money(p['amount'])),
              _fact('Diskon', money(data['discount'])),
            ]),
            section(Icons.receipt_long_outlined, 'Pengeluaran', [
              _expenseBreakdown(expenses, data['fee'], out),
            ]),
            section(Icons.storefront_outlined, 'Penjualan dan stok', [
              if (items.isEmpty)
                const Text('Belum ada menu dalam laporan ini.'),
              for (int i = 0; i < items.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _menuInfo(items[i], units[items[i]['menu']]),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: i + 1 < items.length
                              ? _menuInfo(
                                  items[i + 1],
                                  units[items[i + 1]['menu']],
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
            ]),
            if (meals.isNotEmpty)
              section(Icons.restaurant, 'Konsumsi tim', [
                for (final m in meals)
                  line(m['name'], "${names[m['menu']]} × ${m['qty']}"),
              ]),
            if (owner && result != null)
              section(Icons.insights, 'Rincian laba', [
                for (final e in const {
                  'cost': 'HPP terjual',
                  'gross': 'Laba kotor',
                  'ops': 'Operasional',
                  'loss': 'Konsumsi dan kerusakan',
                }.entries)
                  _fact(e.value, money(result[e.key])),
                _fact('Biaya platform', money(data['fee'])),
              ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final closing = k == 'closings',
        readOnly =
            locked && (closing || widget.entry!['data']['status'] == 'Terjual');
    if (closing && old && !correctingClosing) {
      return _closingDetail();
    }
    if (k == 'vehicles' && old && !editingVehicle) {
      final entry = widget.entry!;
      final J car = entry['data'];
      final J? result = car['result'];
      final List logs = car['ledger'];
      final sold = car['status'] == 'Terjual';
      Widget deal(bool sale) {
        final fees = {
          'Mediator': car[sale ? 'saleBroker' : 'broker'],
          'Akomodasi': car[sale ? 'saleTravel' : 'travel'],
          'Tambahan': car[sale ? 'saleExtra' : 'extra'],
        };
        final total = fees.values.fold<int>(0, (sum, x) => sum + (x as int));
        return card([
          Row(
            children: [
              Icon(
                sale ? Icons.sell_outlined : Icons.shopping_bag_outlined,
                color: green,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  sale ? 'Penjualan' : 'Pembelian',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              Text(
                prettyDay(sale ? car['saleDate'] : entry['date']),
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            money(car[sale ? 'sell' : 'buy']),
            style: const TextStyle(
              color: ink,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            sale ? "Dijual ke ${car['buyer']}" : "Dibeli dari ${car['seller']}",
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            dense: true,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(
              "Biaya lain · ${money(total)}",
              style: const TextStyle(color: green, fontSize: 13),
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                children: [
                  for (final e in fees.entries) _fact(e.key, money(e.value)),
                  if (sale && owner && result != null)
                    _fact('Penjualan neto', money(result['net'])),
                ],
              ),
            ],
          ),
        ]);
      }

      return Scaffold(
        appBar: AppBar(
          title: const Text('Detail kendaraan'),
          actions: [
            if (!readOnly)
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () => setState(() => editingVehicle = true),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(widget.draft.isEmpty ? 'Edit' : 'Lanjutkan draf'),
              ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              card([
                Row(
                  children: [
                    const Icon(Icons.directions_car_rounded, color: lime),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        car['plate'],
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: lime,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        car['status'],
                        style: const TextStyle(
                          color: ink,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  "${car['brand']} ${car['model']}",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "${car['type']}  ·  ${car['year']}  ·  ${car['color']}  ·  ${NumberFormat.decimalPattern('id_ID').format(car['km'])} km",
                  style: const TextStyle(color: Colors.white70),
                ),
              ], color: ink),
              if (owner && result != null)
                card([
                  Text(
                    sold ? 'Laba penjualan' : 'Total modal',
                    style: const TextStyle(
                      color: green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    money(result[sold ? 'profit' : 'capital']),
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 25,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _tags(
                    sold
                        ? [
                            'Modal ${money(result['capital'])}',
                            'Margin ${NumberFormat.decimalPattern('id_ID').format(result['margin'])}%',
                            '${result['days']} hari',
                          ]
                        : [
                            'Beli ${money(car['buy'])}',
                            'Perbaikan ${money(result['repair'])}',
                          ],
                  ),
                ], color: const Color(0xffdbf2eb)),
              deal(false),
              if (sold) deal(true),
              card([
                const Text(
                  'Buku perbaikan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                if (logs.isEmpty)
                  const Text(
                    'Belum ada transaksi.',
                    style: TextStyle(color: Colors.black54),
                  )
                else ...[
                  Text(
                    "Saldo titipan ${money(logs.last['balance'])}",
                    style: const TextStyle(
                      color: green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final l in logs.reversed)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _logLine(l, l['balance']),
                    ),
                ],
              ]),
              if ((car['note'] ?? '').toString().trim().isNotEmpty ||
                  car['file'] != null ||
                  car['photo'] != null)
                card([
                  if ((car['note'] ?? '').toString().trim().isNotEmpty)
                    Text(car['note']),
                  photo(car, viewOnly: true),
                ]),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          closing
              ? steps[step]
              : {
                  'branches': 'Cabang',
                  'users': 'Karyawan',
                  'menus': 'Harga menu',
                  'vehicles': 'Kendaraan',
                }[k]!,
        ),
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.draft.isNotEmpty)
                card([
                  const Text('Draf lokal dipulihkan'),
                  TextButton(
                    onPressed: () async {
                      await s.save(widget.keyId, {});
                      if (c.mounted) Navigator.pop(c);
                    },
                    child: const Text('Buang draf'),
                  ),
                ]),
              if (closing) ...[
                LinearProgressIndicator(value: (step + 1) / 5),
                title('Langkah ${step + 1} dari 5'),
              ],
              AbsorbPointer(
                absorbing: readOnly,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: closing
                      ? food()
                      : k == 'vehicles'
                      ? vehicleForm()
                      : admin(),
                ),
              ),
              if (owner && old && (!closing || step == 4))
                field(b, 'reason', 'Alasan perubahan'),
              if (busy) const LinearProgressIndicator(),
              if (!readOnly && k != 'users')
                TextButton(
                  onPressed: () => run(() async {
                    await save();
                    if (c.mounted) toast(c, 'Draf tersimpan di perangkat');
                  }),
                  child: const Text('Simpan draf'),
                ),
              if (closing && step > 0)
                OutlinedButton(
                  onPressed: () {
                    setState(() => step--);
                    scroll.jumpTo(0);
                  },
                  child: const Text('Sebelumnya'),
                ),
              if (closing && step < 4)
                FilledButton(
                  onPressed: () {
                    setState(() => step++);
                    scroll.jumpTo(0);
                  },
                  child: const Text('Lanjut'),
                )
              else if (!readOnly)
                FilledButton(
                  onPressed: () => run(send),
                  child: Text(old ? 'Simpan perubahan' : 'Kirim'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
