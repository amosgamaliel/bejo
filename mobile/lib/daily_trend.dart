part of 'main.dart';

class _DailyTrend extends StatefulWidget {
  const _DailyTrend({
    super.key,
    required this.car,
    required this.first,
    required this.last,
    required this.entries,
  });
  final bool car;
  final DateTime first, last;
  final Iterable entries;

  @override
  State<_DailyTrend> createState() => _DailyTrendState();
}

class _DailyTrendState extends State<_DailyTrend> {
  int? selected;

  @override
  Widget build(BuildContext context) {
    final car = widget.car;
    final color = car ? green : const Color(0xffb75216);
    final dates = <DateTime>[
      for (
        var d = widget.first;
        !d.isAfter(widget.last);
        d = DateTime(d.year, d.month, d.day + 1)
      )
        d,
    ];
    if (dates.isEmpty) return const SizedBox.shrink();
    final totals = <String, int>{};
    for (final e in widget.entries) {
      final data = e['data'];
      if (car && data['status'] != 'Terjual') continue;
      final String date = car ? data['saleDate'] : e['date'];
      final int revenue = data['result'][car ? 'revenue' : 'paid'];
      totals[date] = (totals[date] ?? 0) + revenue;
    }
    // Days without sales count as zero. Missing cash reports stay blank.
    final values = [for (final d in dates) totals[day(d)] ?? (car ? 0 : null)];
    final known = values.whereType<int>();
    final peak = known.fold<int>(0, (a, b) => a > b ? a : b);
    final low = known.fold<int>(peak, (a, b) => a < b ? a : b);
    final bottom = car || low == peak ? 0 : (low ~/ 1000000) * 1000000;
    final span = peak - bottom;
    final step = const [
      1000,
      5000,
      10000,
      25000,
      50000,
      100000,
      250000,
      500000,
      1000000,
      2000000,
      5000000,
      10000000,
      20000000,
      50000000,
      100000000,
      250000000,
      500000000,
    ].firstWhere((n) => n * 4 >= span, orElse: () => (span / 4).ceil());
    final index = selected ?? values.indexOf(peak);
    final heading = car ? 'Omzet mobil' : 'Omzet ayam';
    if (known.isEmpty)
      return card([title(heading), const Text('Belum ada laporan tutup kas.')]);
    String tick(int v) => NumberFormat.compact(locale: 'id_ID').format(v);
    return card([
      Row(
        children: [
          Icon(
            car ? Icons.directions_car_outlined : Icons.storefront_outlined,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(child: title(heading)),
        ],
      ),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        children: [
          Text(
            values[index] == null ? 'Belum tutup kas' : money(values[index]),
            style: TextStyle(
              color: color,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            "${selected == null && peak > 0 && dates.length > 1 ? 'Puncak · ' : ''}${prettyDay(day(dates[index]))}",
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
      if (dates.length > 1) ...[
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 148,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (int i = 4; i >= 0; i--)
                    Text(
                      tick(bottom + i * step),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.black54,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final width = c.maxWidth - 12;
                  void choose(double x) {
                    final i =
                        (((x - 6) / width).clamp(0, 1) * (dates.length - 1))
                            .round();
                    if (i != selected) setState(() => selected = i);
                  }

                  return Column(
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => choose(d.localPosition.dx),
                        onHorizontalDragUpdate: (d) =>
                            choose(d.localPosition.dx),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 7,
                            horizontal: 6,
                          ),
                          child: CustomPaint(
                            size: Size(width, 134),
                            painter: _TrendPainter(
                              [
                                for (final v in values)
                                  v == null ? null : (v - bottom) / (4 * step),
                              ],
                              color,
                              index,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final i in {
                            0,
                            if (dates.length > 2) dates.length ~/ 2,
                            dates.length - 1,
                          })
                            Text(
                              DateFormat('d MMM', 'id_ID').format(dates[i]),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          values.contains(null)
              ? 'Garis terputus saat laporan belum masuk.'
              : 'Ketuk atau geser untuk melihat omzet harian.',
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
      ] else
        const Text('Pilih periode lebih panjang untuk melihat tren harian.'),
    ]);
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(this.points, this.color, this.selected);
  final List<double?> points;
  final Color color;
  final int selected;
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0xffe4ebe8);
    for (int i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final line = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = color;
    final white = Paint()..color = Colors.white;
    final dx = size.width / (points.length - 1);
    final x = dx * selected;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()..color = color.withValues(alpha: .35),
    );
    Offset? last;
    for (int i = 0; i < points.length; i++) {
      final v = points[i];
      if (v == null) {
        last = null;
        continue;
      }
      final p = Offset(i * dx, (1 - v) * size.height);
      if (last != null) canvas.drawLine(last, p, line);
      canvas.drawCircle(p, points.length > 20 ? 2 : 3, dot);
      last = p;
    }
    final v = points[selected];
    if (v != null) {
      final p = Offset(x, (1 - v) * size.height);
      canvas.drawCircle(p, 6, white);
      canvas.drawCircle(p, 4.5, dot);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) => true;
}
