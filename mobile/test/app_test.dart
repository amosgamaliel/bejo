import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bejo/main.dart';

void main() {
  test('Rupiah dan status HPP', () {
    expect(money(null), 'Belum lengkap');
    expect(money(1223000), 'Rp1.223.000');
  });
  test('Transaksi staf muncul di rekap pemilik dan ekspor lokal', () async {
    final s = Store();
    await s.init();
    expect(s.board['deposit'], 1800000);
    expect(s.board['repairs'], 2200000);
    await s.switchTo(s.demo.people.firstWhere((p) => p['branch'] == 'warung'));
    expect(s.rows('vehicles'), isEmpty);
    final e = clone(s.rows('closings').first)
      ..remove('id')
      ..['date'] = day(now())
      ..['version'] = 0;
    s.demo.submit('closings', e, s.account);
    expect(() => s.demo.submit('closings', e, s.account), throwsException);
    await s.switchTo(s.demo.boss);
    s.period = 1;
    await s.reload();
    expect(s.board['paid'], e['data']['result']['paid']);
    expect(s.board['foodProfit'], s.board['gross'] - 50000);
    expect((await report(s.board, 'pdf')).take(4), [37, 80, 68, 70]);
    expect((await report(s.board, 'xlsx')).take(2), [80, 75]);
  });
  test('Draf dan foto terisolasi per akun dan sesi', () async {
    final s = Store();
    await s.init();
    await s.save('draft', {'photo': 'sample'});
    await s.switchTo(s.demo.people.last);
    expect(await s.read('draft'), isEmpty);
    await s.switchTo(s.demo.boss);
    expect((await s.read('draft'))['photo'], 'sample');
    final next = Store();
    await next.init();
    expect(await next.read('draft'), isEmpty);
  });

  test(
    'Koreksi kendaraan memperbarui modal dan saldo tanpa menghitung deposit sebagai biaya',
    () async {
      final s = Store();
      await s.init();
      final car = s
          .rows('vehicles')
          .firstWhere((e) => e['data']['status'] == 'Perbaikan');
      final before = s.board['capital'];
      car['data']['ledger'].add({
        'kind': 'Perbaikan',
        'amount': 300000,
        'date': day(now()),
        'name': 'Oli',
      });
      expect(() => s.demo.submit('vehicles', car, s.account), throwsException);
      car['reason'] = 'Tambah perbaikan';
      s.demo.submit('vehicles', car, s.account);
      await s.reload();
      expect(s.board['capital'], before + 300000);
      expect(s.board['deposit'], 1500000);
      expect(s.rows('reports/audit').first['reason'], 'Tambah perbaikan');
    },
  );
  testWidgets('Aplikasi langsung terbuka dan bisa berganti peran', (t) async {
    final s = Store();
    await s.init();
    await t.pumpWidget(
      ProviderScope(
        overrides: [provider.overrideWith((ref) => s)],
        child: const Bejo(),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Kata sandi'), findsNothing);
    for (final name in ['Showroom', 'Warung', 'Laporan', 'Akun', 'Beranda']) {
      await t.tap(find.text(name).last);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    for (final name in ['Sari', 'Bima', 'Pemilik']) {
      await t.tap(find.text('Demo'));
      await t.pumpAndSettle();
      await t.tap(find.text(name).first);
      await t.pumpAndSettle();
      expect(s.account['name'], name);
      expect(t.takeException(), isNull);
    }
  });
}
