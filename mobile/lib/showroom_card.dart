part of 'main.dart';

String prettyDay(String? raw) {
  final parsed = DateTime.tryParse(raw ?? '');
  return parsed == null
      ? raw ?? 'Pilih tanggal'
      : DateFormat('d MMM yyyy', 'id_ID').format(parsed);
}

class _RupiahInput extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue next,
  ) {
    final digits = next.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return TextEditingValue.empty;
    final value = int.tryParse(digits);
    if (value == null) return oldValue;
    final text = NumberFormat.decimalPattern('id_ID').format(value);
    final tail = next.text
        .substring(next.selection.extentOffset.clamp(0, next.text.length))
        .replaceAll(RegExp(r'\D'), '')
        .length;
    var offset = text.length;
    for (var count = 0; offset > 0 && count < tail;) {
      if (text[--offset] != '.') count++;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

Widget _tags(List<String> values) => Wrap(
  spacing: 6,
  runSpacing: 6,
  children: [
    for (final value in values)
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .8),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            color: ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
  ],
);

Widget _summary(J b, {bool? car, VoidCallback? open, String? caption}) {
  final total = car == null;
  final sales =
      b[total
          ? 'revenue'
          : car == true
          ? 'carSales'
          : 'paid'];
  final profit =
      b[total
          ? 'profit'
          : car == true
          ? 'carProfit'
          : 'foodProfit'];
  final fg = total ? Colors.white : ink;
  final accent = total
      ? lime
      : car == true
      ? green
      : const Color(0xff904310);
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: total
          ? ink
          : car == true
          ? const Color(0xffdbf2eb)
          : const Color(0xffffedd9),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    total
                        ? Icons.pie_chart_outline
                        : car == true
                        ? Icons.directions_car_rounded
                        : Icons.storefront_rounded,
                    color: accent,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      caption ??
                          (total
                              ? 'Gabungan usaha'
                              : car == true
                              ? 'Showroom mobil'
                              : 'Warung ayam'),
                      style: TextStyle(
                        color: fg,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (open != null)
                    Icon(Icons.arrow_outward_rounded, color: accent, size: 19),
                ],
              ),
              const SizedBox(height: 14),
              Text('Omzet', style: TextStyle(color: fg, fontSize: 13)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  money(sales),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: total ? 31 : 26,
                    letterSpacing: -.7,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(Icons.show_chart_rounded, size: 18, color: accent),
                  Text(
                    car == true ? 'Laba' : 'Estimasi laba',
                    style: TextStyle(color: fg, fontSize: 13),
                  ),
                  Text(
                    money(profit),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              if (!total) ...[
                const SizedBox(height: 12),
                if (car == true)
                  _statusStrip(b)
                else
                  _tags([
                    'Keluar ${money(b['out'])}',
                    'Sisa kas ${money(b['remaining'])}',
                  ]),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _logLine(J l, int balance) {
  final incoming = l['kind'] == 'Deposit';
  final repair = l['kind'] == 'Perbaikan';
  final color = incoming
      ? green
      : repair
      ? const Color(0xffa54c14)
      : ink;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CircleAvatar(
        radius: 16,
        backgroundColor: color.withValues(alpha: .09),
        child: Icon(
          incoming
              ? Icons.south_west
              : repair
              ? Icons.build_outlined
              : Icons.undo,
          size: 16,
          color: color,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${prettyDay(l['date'])} · ${l['kind']}",
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
            Text(
              (l['name'] ?? '').toString().trim().isEmpty
                  ? 'Transaksi baru'
                  : l['name'],
              style: const TextStyle(fontWeight: FontWeight.bold, color: ink),
            ),
            Wrap(
              spacing: 8,
              children: [
                Text(
                  "${incoming ? '+' : '−'}${money(l['amount'] ?? 0)}",
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
                Text(
                  "Saldo ${money(balance)}",
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _fact(String label, dynamic value) => Padding(
  padding: const EdgeInsets.only(bottom: 10, right: 16),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Colors.black54, fontSize: 12)),
      Text(
        '$value',
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: ink,
          fontSize: 16,
        ),
      ),
    ],
  ),
);

const _statusNames = ['Baru beli', 'Bengkel', 'Siap jual', 'Terjual'];
const _statusColors = [
  Color(0xff275791),
  Color(0xff974907),
  green,
  Color(0xff7449a0),
];
Widget _statusStrip(J b) {
  final counts = [
    (b['active'] ?? 0) - (b['repairing'] ?? 0) - (b['ready'] ?? 0),
    b['repairing'] ?? 0,
    b['ready'] ?? 0,
    b['sold'] ?? 0,
  ];
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      color: Colors.white,
    ),
    child: Row(
      children: [
        for (int i = 0; i < 4; i++)
          Expanded(
            child: Column(
              children: [
                Text(
                  '${counts[i]}',
                  style: TextStyle(
                    color: _statusColors[i],
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _statusNames[i],
                    style: const TextStyle(fontSize: 12, color: ink),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

Widget _statusSelector(
  String? value,
  List<String> allowed,
  ValueChanged<String> choose, {
  bool all = false,
}) => SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      for (final state in [if (all) 'Semua', ...allowed])
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            showCheckmark: false,
            selected: value == state,
            label: Text(
              state == 'Semua' ? state : _statusNames[states.indexOf(state)],
            ),
            onSelected: (_) => choose(state),
          ),
        ),
    ],
  ),
);

Widget _vehicleTile(J e, bool owner, VoidCallback open) {
  final d = e['data'];
  final color = _statusColors[states.indexOf(d['status'])];
  return Padding(
    key: ValueKey(e['id']),
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        title: Row(
          children: [
            Expanded(
              child: Text(
                "${d['brand']} ${d['model']}",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                d['status'],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        subtitle: Text(
          "${d['plate']} · ${prettyDay(e['date'])}",
          style: const TextStyle(fontSize: 12),
        ),
        childrenPadding: const EdgeInsets.symmetric(horizontal: 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (owner)
            Wrap(
              children: [
                _fact('Saldo titipan', money(d['result']['balance'])),
                if (d['status'] == 'Terjual')
                  _fact('Laba', money(d['result']['profit'])),
              ],
            ),
          if ((d['ledger'] as List).isNotEmpty) title('Riwayat perbaikan'),
          for (final l in (d['ledger'] as List).reversed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _logLine(l, l['balance']),
            ),
          TextButton.icon(
            onPressed: open,
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Detail kendaraan'),
          ),
        ],
      ),
    ),
  );
}
