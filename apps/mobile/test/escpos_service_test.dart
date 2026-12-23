import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/features/printing/data/escpos_service.dart';
import 'package:ovapos/features/printing/data/print_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const service = EscPosService();

  ReceiptData sample({bool showQr = false, String? qrText, String itemName = 'Kopi Susu'}) {
    return ReceiptData(
      storeNama: 'TOKO OVA',
      storeAlamat: 'Jl. Merdeka No. 10',
      storeTelepon: '0812-3456-7890',
      nomor: 'TRX-20261223-0001',
      tanggalLabel: '23/12/2026 10:15',
      kasir: 'Budi',
      tipeOrderLabel: 'Dine In',
      mejaLabel: 'A1',
      items: [
        ReceiptItem(
          nama: itemName,
          qty: 2,
          harga: 18000,
          subtotal: 36000,
          modifiers: const ['Extra Shot'],
        ),
        const ReceiptItem(nama: 'Croissant', qty: 1, harga: 22000, subtotal: 22000),
      ],
      diskon: const [ReceiptDiscount(label: 'Member 10%', nominal: 6800)],
      payments: const [
        ReceiptPayment(label: 'Tunai', jumlah: 50000),
        ReceiptPayment(label: 'QRIS', jumlah: 18000),
      ],
      subtotal: 68000,
      pajak: 6732,
      pembulatan: 68,
      total: 68000,
      dibayar: 68000,
      kembalian: 0,
      showQr: showQr,
      qrText: qrText,
    );
  }

  String ascii(List<int> bytes) =>
      String.fromCharCodes(bytes.where((b) => b >= 32 && b < 127));

  test('test print menghasilkan bytes dengan init command', () async {
    final bytes = await service.generateTest();
    expect(bytes, isNotEmpty);
    expect(bytes.take(2).toList(), [27, 64]);
    expect(ascii(bytes), contains('Test Print'));
  });

  test('struk 58mm tidak melebihi 32 karakter per baris', () {
    final lines = service.layoutStruk(sample(), width: 32);
    expect(lines, isNotEmpty);
    for (final line in lines) {
      expect(line.length, lessThanOrEqualTo(32), reason: line);
    }
  });

  test('struk 80mm tidak melebihi 48 karakter per baris', () {
    final lines = service.layoutStruk(sample(), width: 48);
    for (final line in lines) {
      expect(line.length, lessThanOrEqualTo(48), reason: line);
    }
  });

  test('nama item panjang di-wrap maksimal 2 baris', () {
    const longName =
        'Nasi Goreng Spesial dengan Telur Mata Sapi dan Ayam Goreng Extra Pedas Level Lima';
    final lines = service.layoutStruk(sample(itemName: longName), width: 32);
    expect(lines.where((l) => l.contains('Nasi Goreng')), isNotEmpty);
    expect(lines.any((l) => l.endsWith('…')), isTrue);
  });

  test('konten struk memuat nomor, toko, item, total, payment', () async {
    final bytes = await service.generateStruk(sample());
    final text = ascii(bytes);
    expect(text, contains('TRX-20261223-0001'));
    expect(text, contains('TOKO OVA'));
    expect(text, contains('Kopi Susu'));
    expect(text, contains('TOTAL'));
    expect(text, contains('QRIS'));
  });

  test('diskon per komponen tampil dengan label dan nominal', () {
    final lines = service.layoutStruk(sample());
    expect(lines.any((l) => l.contains('Member 10%') && l.contains('-6.800')), isTrue);
  });

  test('split payment menampilkan semua payment', () {
    final lines = service.layoutStruk(sample());
    expect(lines.any((l) => l.contains('Tunai')), isTrue);
    expect(lines.any((l) => l.contains('QRIS')), isTrue);
  });

  test('inclusive tax memakai label Termasuk PPN', () {
    const data = ReceiptData(
      storeNama: 'Toko',
      nomor: 'TRX-1',
      tanggalLabel: '23/12/2026',
      kasir: 'Budi',
      pajak: 5500,
      total: 55500,
      taxInclusive: true,
    );
    final lines = service.layoutStruk(data);
    expect(lines.any((l) => l.contains('Termasuk PPN')), isTrue);
  });

  test('kitchen ticket tanpa harga', () {
    final lines = service.layoutKitchen(
      const KitchenData(
        tipeOrderLabel: 'Dine In',
        mejaLabel: 'A1',
        waktuLabel: '23/12/2026 10:15',
        kasir: 'Budi',
        items: [
          KitchenItem(nama: 'Kopi Susu', qty: 2, modifiers: ['Extra Shot'], catatan: 'less sugar'),
        ],
      ),
    );
    final text = lines.join('\n');
    expect(text, contains('2x Kopi Susu'));
    expect(text, contains('+ Extra Shot'));
    expect(text, isNot(contains('Rp')));
    expect(text, isNot(contains('18.000')));
  });

  test('QR code menambah bytes saat showQr aktif', () async {
    final withoutQr = await service.generateStruk(sample());
    final withQr = await service.generateStruk(
      sample(showQr: true, qrText: 'https://ovapos.id/r/TRX-20261223-0001'),
    );
    expect(withQr.length, greaterThan(withoutQr.length));
  });

  test('paper 80mm memakai generator PaperSize.mm80', () async {
    final bytes = await service.generateStruk(sample(), paper: PaperSize.mm80);
    expect(bytes, isNotEmpty);
  });

  test('rekap shift: komponen tampil dan baris <= 32 karakter', () {
    const data = RekapShiftData(
      storeNama: 'TOKO OVA',
      kasir: 'Budi',
      periodeLabel: '23/12/2026 08:00 - 17:00',
      kasAwal: 100000,
      tunai: 500000,
      nonTunai: 200000,
      transaksi: 12,
      cashIn: 50000,
      cashOut: 30000,
      refundTunai: 20000,
      kasSistem: 600000,
      kasFisik: 590000,
      selisih: -10000,
      catatan: 'kurang 10rb',
    );
    final lines = service.layoutRekapShift(data);
    final text = lines.join('\n');

    expect(text, contains('REKAP SHIFT'));
    expect(text, contains('Kas Sistem'));
    expect(text, contains('Tanda tangan'));
    expect(lines.any((l) => l.contains('Selisih') && l.contains('-10.000')), isTrue);
    for (final line in lines) {
      expect(line.length, lessThanOrEqualTo(32), reason: line);
    }
  });

  test('generateRekapShift menghasilkan bytes', () async {
    const data = RekapShiftData(
      storeNama: 'Toko',
      kasir: 'Budi',
      periodeLabel: 'periode',
      kasAwal: 0,
      tunai: 0,
      nonTunai: 0,
      transaksi: 0,
      cashIn: 0,
      cashOut: 0,
      refundTunai: 0,
      kasSistem: 0,
      kasFisik: 0,
      selisih: 0,
    );
    expect(await service.generateRekapShift(data), isNotEmpty);
  });
}
