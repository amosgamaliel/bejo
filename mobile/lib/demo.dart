part of 'main.dart';

class Demo {
  final boss = <String, dynamic>{
    'id': 'owner',
    'name': 'Pemilik',
    'role': 'owner',
  };
  final tables = <String, List<J>>{
    for (final k in [
      'branches',
      'users',
      'menus',
      'vehicles',
      'closings',
      'reports/audit',
    ])
      k: [],
  };
  List<J> get people => [
    boss,
    for (final u in tables['users']!)
      if (u['data']['active'] == true)
        {
          'id': u['id'],
          'name': u['data']['name'],
          'role': 'staff',
          'branch': u['branch'],
        },
  ];
  String branchName(String id) =>
      tables['branches']!.firstWhere((e) => e['id'] == id)['data']['name'];
  J view(J person) => {
    for (final t in tables.entries)
      t.key: [
        for (final e in t.value)
          if (person['role'] == 'owner' ||
              (!['users', 'reports/audit'].contains(t.key) &&
                  e['branch'] == person['branch']))
            clone(e),
      ],
  };

  Demo() {
    String ago(int days) => day(now().subtract(Duration(days: days)));
    void seed(String kind, String branch, int days, J data) => submit(kind, {
      'branch': branch,
      'date': ago(days),
      'data': data,
      'version': 0,
    }, boss);
    for (final (id, name, type, staff) in [
      ('warung', 'Warung Bejo', 'closings', 'Sari'),
      ('mobil', 'Showroom Bejo', 'vehicles', 'Bima'),
    ]) {
      seed('branches', id, 30, {
        'name': name,
        'zone': 'Asia/Jakarta',
        'type': type,
      });
      seed('users', id, 30, {
        'name': staff,
        'login': staff.toLowerCase(),
        'active': true,
      });
    }
    for (final (name, price, hpp) in [
      ('Ayam bakar', 25000, 14000),
      ('Sate ayam', 20000, 11000),
      ('Es teh', 5000, 1500),
    ]) {
      seed('menus', 'warung', 30, {
        'name': name,
        'unit': 'porsi',
        'salesUnit': 'porsi',
        'price': price,
        'hpp': hpp,
      });
    }
    for (int i = 13; i > 0; i--) {
      final items = <J>[];
      int sales = 0;
      for (final m in tables['menus']!) {
        final int price = m['data']['price'];
        final qty = 15 + (i * 7 + items.length * 5) % 21;
        sales += qty * price;
        items.add({
          'menu': m['id'],
          'name': m['data']['name'],
          'price': price,
          'sold': qty,
          'add': qty,
          'damaged': 0,
          'start': 5,
          'left': 5,
          'adjust': 0,
        });
      }
      seed('closings', 'warung', i, {
        'items': items,
        'meals': [],
        'discount': 0,
        'fee': 0,
        'expenses': [
          {
            'category': cats.first,
            'name': 'Gas',
            'source': 'Kas',
            'operating': true,
            'qty': 0,
            'price': 0,
            'amount': 50000,
          },
        ],
        'payments': [
          {'name': 'Tunai', 'amount': sales - 400000},
          {'name': 'QRIS', 'amount': 400000},
        ],
      });
    }
    for (int i = 0; i < 4; i++) {
      seed('vehicles', 'mobil', 10 + i, {
        'brand': ['Honda', 'Toyota', 'Suzuki', 'Honda'][i],
        'model': ['Brio', 'Avanza', 'Ertiga', 'Jazz'][i],
        'type': 'AT',
        'plate': 'AB 100$i BJ',
        'color': 'Putih',
        'year': 2020,
        'km': 45000,
        'seller': 'Dian',
        'status': states[i],
        'buy': 120000000 + i * 5000000,
        'broker': 500000,
        'travel': 250000,
        'extra': 0,
        'saleBroker': 0,
        'saleTravel': 0,
        'saleExtra': 0,
        if (i == 3) ...{'buyer': 'Ari', 'saleDate': ago(0), 'sell': 150000000},
        'ledger': [
          if (i == 1) ...[
            {
              'kind': 'Deposit',
              'date': ago(5),
              'name': 'Titipan bengkel',
              'amount': 4000000,
            },
            {
              'kind': 'Perbaikan',
              'date': ago(4),
              'name': 'Ganti ban',
              'amount': 2200000,
            },
          ],
        ],
      });
    }
  }
  void submit(String kind, J input, J actor) {
    final e = clone(input);
    final J d = e['data'];
    final rows = tables[kind]!;
    final old = rows.where((x) => x['id'] == e['id']).firstOrNull;
    final branch = e['branch'];
    if (actor['role'] != 'owner' &&
        (actor['branch'] != branch ||
            !['vehicles', 'closings'].contains(kind) ||
            old != null && kind == 'closings'))
      throw Exception('Akses terbatas');
    if (old != null) {
      if (old['version'] != e['version'])
        throw Exception('Data sudah berubah. Buka ulang catatan.');
      if (actor['role'] == 'owner')
        requiredText(e, 'reason', 'Alasan perubahan');
    }
    if (['users', 'branches', 'menus'].contains(kind))
      requiredText(d, 'name', 'Nama');
    if (kind == 'users') {
      requiredText(d, 'login', 'Nama pengguna');
      e['id'] ??= 'staff:${d['login']}';
      if (old == null && rows.any((x) => x['id'] == e['id']))
        throw Exception('Nama pengguna sudah ada');
      d['role'] = 'staff';
    }
    e['id'] ??= kind == 'branches' && branch != '' ? branch : uuid.v4();
    if (kind == 'branches') e['branch'] = e['id'];
    if (kind == 'menus') {
      if ((d['price'] ?? 0) <= 0) throw Exception('Isi harga jual');
      d['history'] = [
        for (final h in old?['data']['history'] ?? [])
          if (h['date'] != e['date']) h,
        {'date': e['date'], 'price': d['price'], 'hpp': d['hpp']},
      ];
    }
    if (kind == 'vehicles') vehicle(d, e['date']);
    if (kind == 'closings') {
      if (rows.any(
        (x) => x != old && x['branch'] == branch && x['date'] == e['date'],
      ))
        throw Exception('Sudah ada tutup kas pada tanggal ini');
      closing(d, e['date']);
    }
    e['kind'] = kind;
    e['version'] = (old?['version'] ?? 0) + 1;
    rows.remove(old);
    rows.insert(0, e);
    rows.sort((a, b) => b['date'].compareTo(a['date']));
    tables['reports/audit']!.insert(0, {
      'actor': actor['name'],
      'reason': e['reason'] ?? 'Tambah data',
      'snapshot': {'kind': kind},
      'version': e['version'],
      'at': DateTime.now().toIso8601String(),
      'entry': d['name'] ?? d['plate'] ?? e['date'],
    });
  }

  void requiredText(J d, String key, String label) {
    if ((d[key] ?? '').trim().isEmpty) throw Exception('$label wajib diisi');
  }

  void vehicle(J d, String date) {
    for (final k in ['brand', 'model', 'plate']) {
      requiredText(d, k, 'Merek, model dan nomor polisi');
    }
    if ((d['buy'] ?? 0) <= 0) throw Exception('Isi harga beli');
    int balance = 0, repair = 0;
    var last = date;
    for (final l in d['ledger']) {
      if (l['date'].compareTo(last) < 0)
        throw Exception('Urutkan tanggal buku perbaikan');
      last = l['date'];
      final int amount = l['amount'];
      if (amount <= 0) throw Exception('Isi nominal transaksi');
      if (l['kind'] == 'Perbaikan') repair += amount;
      balance += l['kind'] == 'Deposit' ? amount : -amount;
      if (balance < 0) throw Exception('Dana titipan tidak cukup');
      l['balance'] = balance;
    }
    final int capital =
        d['buy'] + d['broker'] + d['travel'] + d['extra'] + repair;
    int revenue = 0, net = 0, profit = 0, days = 0;
    if (d['status'] == 'Terjual') {
      if ((d['saleDate'] ?? '').compareTo(last) < 0 || (d['sell'] ?? 0) <= 0)
        throw Exception('Periksa tanggal dan harga jual');
      requiredText(d, 'buyer', 'Pembeli');
      revenue = d['sell'];
      net =
          revenue -
          (d['saleBroker'] as int) -
          (d['saleTravel'] as int) -
          (d['saleExtra'] as int);
      profit = net - capital;
      days = DateTime.parse(
        d['saleDate'],
      ).difference(DateTime.parse(date)).inDays;
    }
    d['result'] = {
      'capital': capital,
      'balance': balance,
      'repair': repair,
      'revenue': revenue,
      'net': net,
      'profit': profit,
      'days': days,
      'margin': revenue == 0 ? 0 : profit * 100 / revenue,
    };
  }

  void closing(J d, String date) {
    int cost = 0, loss = 0, sales = 0, ops = 0, out = d['fee'];
    bool complete = true;
    final warnings = <String>[];
    for (final i in d['items']) {
      final menu = tables['menus']!.firstWhere(
        (m) => m['id'] == i['menu'],
      )['data'];
      final prices =
          (menu['history'] as List)
              .where((h) => h['date'].compareTo(date) <= 0)
              .toList()
            ..sort((a, b) => b['date'].compareTo(a['date']));
      final int? hpp = i.containsKey('hpp')
          ? i['hpp']
          : prices.firstOrNull?['hpp'];
      final eaten = sum(
        (d['meals'] as List).where((m) => m['menu'] == i['menu']),
        'qty',
      );
      final int lost = eaten + (i['damaged'] as int);
      final int sold = i['sold'];
      final int sub = sold * (i['price'] as int);
      final gap = i['start'] + i['add'] + i['adjust'] - i['left'] - sold - lost;
      if (menu['unit'] == menu['salesUnit'] && gap != 0)
        warnings.add("${menu['name']} • selisih stok $gap");
      if ((i['damaged'] as int) != 0 || i['adjust'] != 0)
        requiredText(i, 'reason', 'Alasan penyesuaian');
      if (hpp == null && sold + lost > 0) complete = false;
      cost += sold * (hpp ?? 0);
      loss += lost * (hpp ?? 0);
      sales += sub;
      i.addAll({
        'hpp': hpp,
        'sub': sub,
        'eaten': eaten,
        'contribution': hpp == null ? null : sub - sold * hpp,
      });
    }
    for (final x in d['expenses']) {
      if (x['qty'] != 0) x['amount'] = x['qty'] * x['price'];
      final int amount = x['amount'];
      out += amount;
      if (x['operating'] == true) ops += amount;
    }
    final paid = sum(d['payments'], 'amount');
    final int gap = paid - sales + (d['discount'] as int);
    if (gap != 0) {
      complete = false;
      warnings.add('Selisih omzet ${money(gap)}');
    }
    if (warnings.isNotEmpty) requiredText(d, 'note', 'Catatan selisih');
    d['result'] = {
      'sales': sales,
      'paid': paid,
      'out': out,
      'gap': gap,
      'warnings': warnings,
      'remaining': paid - out,
      'complete': complete,
      'gross': complete ? paid - cost : null,
      'profit': complete ? paid - cost - ops - loss - d['fee'] : null,
      'loss': loss,
      'ops': ops,
      'cost': cost,
    };
  }

  int sum(Iterable rows, String key) =>
      rows.fold<int>(0, (v, e) => v + (e[key] as int));
  J dashboard(Map<String, String> q) {
    final from = q['from']!, to = q['to']!;
    bool inside(String date) =>
        date.compareTo(from) >= 0 && date.compareTo(to) <= 0;
    List<J> selected(String k) => tables[k]!
        .where((e) => q['branch'] == '' || e['branch'] == q['branch'])
        .toList();
    final food = selected('closings').where((e) => inside(e['date'])).toList();
    final cars = selected('vehicles');
    final active = cars.where((e) => e['data']['status'] != 'Terjual');
    final sold = cars.where(
      (e) => e['data']['status'] == 'Terjual' && inside(e['data']['saleDate']),
    );
    int total(Iterable<J> a, String key) =>
        sum(a.map((e) => e['data']['result']), key);
    final complete = food.every((e) => e['data']['result']['complete'] == true);
    final paid = total(food, 'paid'),
        out = total(food, 'out'),
        profit = total(sold, 'profit'),
        sales = total(sold, 'revenue');
    final foodProfit = complete ? total(food, 'profit') : null;
    List<J> group(bool costs) {
      final sums = <String, int>{};
      for (final e in food) {
        final d = e['data'];
        for (final x in [
          ...d[costs ? 'expenses' : 'payments'],
          if (costs) {'category': 'Platform', 'amount': d['fee']},
        ]) {
          final String name = x[costs ? 'category' : 'name'];
          sums[name] = (sums[name] ?? 0) + (x['amount'] as int);
        }
      }
      return [
        for (final a in sums.entries) {'name': a.key, 'value': a.value},
      ];
    }

    return {
      'from': from,
      'to': to,
      'complete': complete,
      'paid': paid,
      'out': out,
      'remaining': paid - out,
      'gross': complete ? total(food, 'gross') : null,
      'foodProfit': foodProfit,
      'profit': complete ? profit + foodProfit! : null,
      'revenue': paid + sales,
      'carProfit': profit,
      'carSales': sales,
      'margin': sales == 0 ? 0 : profit * 100 / sales,
      'active': active.length,
      'sold': sold.length,
      'ready': active.where((e) => e['data']['status'] == states[2]).length,
      'repairing': active.where((e) => e['data']['status'] == states[1]).length,
      'capital': total(active, 'capital'),
      'deposit': total(cars, 'balance'),
      'repairs': total(cars, 'repair'),
      'costs': group(true),
      'payments': group(false),
      'warnings': [
        for (final e in food) ...e['data']['result']['warnings'],
        for (final b in selected('branches'))
          if (b['data']['type'] == 'closings' &&
              !food.any((e) => e['branch'] == b['id'] && e['date'] == to))
            "${b['data']['name']} belum tutup kas • $to",
      ],
      'data': [
        for (final e in [...sold, ...food])
          {
            'date': e['data']['saleDate'] ?? e['date'],
            'name': branchName(e['branch']),
            'ref': e['data']['plate'] ?? 'Tutup kas',
            'revenue':
                e['data']['result']['revenue'] ?? e['data']['result']['paid'],
            'profit': e['data']['result']['profit'],
          },
      ],
    };
  }
}

Future<Uint8List> report(J board, String type) async {
  final title = "Bejo Demo  ${board['from']} - ${board['to']}";
  final rows = <List<Object>>[
    ['Tanggal', 'Cabang', 'Transaksi', 'Omzet (Rp)', 'Laba (Rp)'],
    for (final e in board['data'])
      [
        e['date'],
        e['name'],
        e['ref'],
        e['revenue'],
        e['profit'] ?? 'Belum lengkap',
      ],
    ['Total', '', '', board['revenue'], board['profit'] ?? 'Belum lengkap'],
  ];
  if (type == 'pdf') {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text(title),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            data: [
              for (final row in rows)
                [
                  for (final cell in row)
                    cell is int ? money(cell) : cell.toString(),
                ],
            ],
            cellStyle: const pw.TextStyle(fontSize: 9),
          ),
        ],
      ),
    );
    return doc.save();
  }
  final book = xl.Excel.createExcel();
  final sheet = book['Sheet1'];
  sheet.appendRow([xl.TextCellValue(title)]);
  for (final row in rows) {
    sheet.appendRow([
      for (final cell in row)
        cell is int ? xl.IntCellValue(cell) : xl.TextCellValue(cell.toString()),
    ]);
  }
  for (int i = 0; i < 5; i++) {
    sheet.setColumnWidth(i, 22);
  }
  return Uint8List.fromList(book.encode()!);
}
