import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;

import '../../../core/utils/money_formatter.dart';
import 'print_data.dart';

enum _LineStyle { normal, bold, center, centerBold, doubleBold }

sealed class _Line {}

class _TextLine extends _Line {
  _TextLine(this.text, [this.style = _LineStyle.normal]);

  final String text;
  final _LineStyle style;
}

class _QrLine extends _Line {
  _QrLine(this.text);

  final String text;
}

class _ImageLine extends _Line {
  _ImageLine(this.path);

  final String path;
}

class _DrawerLine extends _Line {}

/// Generator perintah ESC/POS untuk struk, kitchen ticket, dan test print.
class EscPosService {
  const EscPosService();

  static Future<CapabilityProfile>? _profileFuture;

  Future<CapabilityProfile> _profile() => _profileFuture ??= CapabilityProfile.load();

  int widthFor(PaperSize paper) => paper == PaperSize.mm58 ? 32 : 48;

  /// Baris teks struk (tanpa style) untuk verifikasi panjang baris.
  List<String> layoutStruk(ReceiptData data, {int width = 32}) {
    return _strukLines(data, width)
        .whereType<_TextLine>()
        .map((line) => line.text)
        .toList();
  }

  List<String> layoutKitchen(KitchenData data, {int width = 32}) {
    return _kitchenLines(data, width)
        .whereType<_TextLine>()
        .map((line) => line.text)
        .toList();
  }

  List<String> layoutRekapShift(RekapShiftData data, {int width = 32}) {
    return _rekapLines(data, width)
        .whereType<_TextLine>()
        .map((line) => line.text)
        .toList();
  }

  Future<List<int>> generateStruk(
    ReceiptData data, {
    PaperSize paper = PaperSize.mm58,
  }) {
    return _render(_strukLines(data, widthFor(paper)), paper);
  }

  Future<List<int>> generateKitchen(
    KitchenData data, {
    PaperSize paper = PaperSize.mm58,
  }) {
    return _render(_kitchenLines(data, widthFor(paper)), paper);
  }

  Future<List<int>> generateRekapShift(
    RekapShiftData data, {
    PaperSize paper = PaperSize.mm58,
  }) {
    return _render(_rekapLines(data, widthFor(paper)), paper);
  }

  Future<List<int>> generateTest({PaperSize paper = PaperSize.mm58}) {    final width = widthFor(paper);
    return _render(
      [
        _TextLine('OvaPOS', _LineStyle.centerBold),
        _TextLine('Test Print', _LineStyle.center),
        _TextLine('-' * width),
        _TextLine('Printer terhubung.', _LineStyle.center),
        _TextLine(DateTime.now().toUtc().toIso8601String(), _LineStyle.center),
      ],
      paper,
    );
  }

  List<_Line> _strukLines(ReceiptData d, int width) {
    final lines = <_Line>[];
    void add(String text, [_LineStyle style = _LineStyle.normal]) =>
        lines.add(_TextLine(text, style));
    void row(String left, String right, [_LineStyle style = _LineStyle.normal]) =>
        add(_rowText(left, right, width), style);

    if (d.showLogo && d.logoPath != null) {
      lines.add(_ImageLine(d.logoPath!));
    }
    add(d.storeNama, _LineStyle.centerBold);
    if (d.showAlamat && d.storeAlamat.isNotEmpty) add(d.storeAlamat, _LineStyle.center);
    if (d.showTelepon && d.storeTelepon.isNotEmpty) add('Telp ${d.storeTelepon}', _LineStyle.center);
    if (d.showEmail && d.storeEmail.isNotEmpty) add(d.storeEmail, _LineStyle.center);
    if (d.showNpwp && d.storeNpwp.isNotEmpty) add('NPWP ${d.storeNpwp}', _LineStyle.center);

    add('-' * width);
    add('No: ${d.nomor}');
    row(d.tanggalLabel, 'Kasir: ${d.kasir}');
    var order = d.tipeOrderLabel;
    if (d.mejaLabel != null) order += ' - Meja ${d.mejaLabel}';
    add(order);
    if (d.sumberOrder != 'pos') add('Sumber: ${d.sumberOrder}');
    add('-' * width);

    for (final item in d.items) {
      for (final line in _wrapName(item.nama, width)) {
        add(line);
      }
      for (final modifier in item.modifiers) {
        add('  + $modifier');
      }
      if (item.catatan != null && item.catatan!.isNotEmpty) {
        add('  Catatan: ${item.catatan}');
      }
      row('  ${item.qty} x ${_money(item.harga)}', _money(item.subtotal));
    }

    add('-' * width);
    row('Subtotal', _money(d.subtotal));
    for (final discount in d.diskon) {
      row(discount.label, '-${_money(discount.nominal)}');
    }
    if (d.service > 0) row('Service', _money(d.service));
    if (d.pajak > 0) row(d.taxInclusive ? 'Termasuk PPN' : 'PPN', _money(d.pajak));
    if (d.pembulatan != 0) row('Pembulatan', _money(d.pembulatan));
    add('=' * width);
    row('TOTAL', _money(d.total), _LineStyle.bold);
    add('-' * width);

    for (final payment in d.payments) {
      row(payment.label, _money(payment.jumlah));
    }
    if (d.kembalian > 0) row('Kembalian', _money(d.kembalian));
    add('-' * width);

    if (d.showCustomer && d.pelanggan != null) add('Pelanggan: ${d.pelanggan}');
    if (d.showQr) {
      if (d.qrisImagePath != null) {
        lines.add(_ImageLine(d.qrisImagePath!));
      } else if (d.qrText != null) {
        lines.add(_QrLine(d.qrText!));
      }
    }
    if (d.footer != null && d.footer!.isNotEmpty) add(d.footer!, _LineStyle.center);
    add('Terima kasih', _LineStyle.center);
    if (d.cashDrawer) lines.add(_DrawerLine());
    return lines;
  }

  List<_Line> _kitchenLines(KitchenData d, int width) {
    final lines = <_Line>[];
    void add(String text, [_LineStyle style = _LineStyle.normal]) =>
        lines.add(_TextLine(text, style));

    add('KITCHEN', _LineStyle.centerBold);
    var order = d.tipeOrderLabel;
    if (d.mejaLabel != null) order += ' - Meja ${d.mejaLabel}';
    add(order, _LineStyle.bold);
    add('Sumber: ${d.sumberOrder}');
    add('Waktu: ${d.waktuLabel}');
    add('Kasir: ${d.kasir}');
    add('=' * width);

    for (final item in d.items) {
      add('${item.qty}x ${item.nama}', _LineStyle.doubleBold);
      for (final modifier in item.modifiers) {
        add('  + $modifier');
      }
      if (item.catatan != null && item.catatan!.isNotEmpty) {
        add('  Catatan: ${item.catatan}');
      }
    }
    add('-' * width);
    return lines;
  }

  List<_Line> _rekapLines(RekapShiftData d, int width) {
    final lines = <_Line>[];
    void add(String text, [_LineStyle style = _LineStyle.normal]) =>
        lines.add(_TextLine(text, style));
    void row(String left, String right) => add(_rowText(left, right, width));

    add('REKAP SHIFT', _LineStyle.centerBold);
    add(d.storeNama, _LineStyle.center);
    add('Kasir: ${d.kasir}');
    add(d.periodeLabel);
    add('-' * width);
    row('Kas Awal', _money(d.kasAwal));
    row('Penjualan Tunai', _money(d.tunai));
    row('Non-Tunai', _money(d.nonTunai));
    row('Transaksi', '${d.transaksi}');
    row('Cash In', _money(d.cashIn));
    row('Cash Out', '-${_money(d.cashOut)}');
    row('Refund Tunai', '-${_money(d.refundTunai)}');
    add('-' * width);
    row('Kas Sistem', _money(d.kasSistem));
    row('Kas Fisik', _money(d.kasFisik));
    row('Selisih', _money(d.selisih));
    if (d.catatan != null && d.catatan!.isNotEmpty) {
      add('Catatan: ${d.catatan}');
    }
    add('-' * width);
    add('Tanda tangan:');
    add('Kasir: ${d.kasir}');
    add('Manager: ____________');
    return lines;
  }

  Future<List<int>> _render(List<_Line> lines, PaperSize paper) async {    final profile = await _profile();
    final generator = Generator(paper, profile);
    var bytes = <int>[];
    bytes += generator.reset();

    for (final line in lines) {
      switch (line) {
        case _TextLine():
          bytes += generator.text(line.text, styles: _styles(line.style));
        case _QrLine():
          bytes += generator.qrcode(line.text, size: QRSize.size4, cor: QRCorrection.M);
        case _ImageLine():
          final image = await _loadImage(line.path, paper == PaperSize.mm58 ? 320 : 480);
          if (image != null) {
            bytes += generator.image(image);
          }
        case _DrawerLine():
          bytes += generator.drawer();
      }
    }

    bytes += generator.feed(1);
    return bytes;
  }

  PosStyles _styles(_LineStyle style) {
    return switch (style) {
      _LineStyle.normal => const PosStyles(),
      _LineStyle.bold => const PosStyles(bold: true),
      _LineStyle.center => const PosStyles(align: PosAlign.center),
      _LineStyle.centerBold => const PosStyles(align: PosAlign.center, bold: true),
      _LineStyle.doubleBold =>
        const PosStyles(bold: true, height: PosTextSize.size2, width: PosTextSize.size2),
    };
  }

  Future<img.Image?> _loadImage(String path, int maxWidth) async {
    final file = File(path);
    if (!await file.exists()) {
      return null;
    }
    final decoded = img.decodeImage(await file.readAsBytes());
    if (decoded == null) {
      return null;
    }
    if (decoded.width <= maxWidth) {
      return decoded;
    }
    return img.copyResize(decoded, width: maxWidth, interpolation: img.Interpolation.linear);
  }

  String _rowText(String left, String right, int width) {
    final maxLeft = width - right.length - 1;
    final safeLeft = left.length > maxLeft && maxLeft > 0 ? left.substring(0, maxLeft) : left;
    final padding = width - safeLeft.length - right.length;
    return padding > 0 ? '$safeLeft${' ' * padding}$right' : '$safeLeft $right';
  }

  List<String> _wrapName(String text, int width) {
    if (text.length <= width) {
      return [text];
    }
    final first = text.substring(0, width);
    final rest = text.substring(width);
    final second = rest.length <= width ? rest : '${rest.substring(0, width - 1)}…';
    return [first, second];
  }

  String _money(int value) => formatRupiah(value).replaceFirst('Rp ', '');
}
