class ReceiptItem {
  const ReceiptItem({
    required this.nama,
    required this.qty,
    required this.harga,
    required this.subtotal,
    this.modifiers = const [],
    this.catatan,
  });

  final String nama;
  final int qty;
  final int harga;
  final int subtotal;
  final List<String> modifiers;
  final String? catatan;
}

class ReceiptDiscount {
  const ReceiptDiscount({required this.label, required this.nominal});

  final String label;
  final int nominal;
}

class ReceiptPayment {
  const ReceiptPayment({required this.label, required this.jumlah});

  final String label;
  final int jumlah;
}

class ReceiptData {
  const ReceiptData({
    required this.storeNama,
    required this.nomor,
    required this.tanggalLabel,
    required this.kasir,
    this.storeAlamat = '',
    this.storeTelepon = '',
    this.storeEmail = '',
    this.storeNpwp = '',
    this.tipeOrderLabel = 'Retail',
    this.sumberOrder = 'pos',
    this.mejaLabel,
    this.items = const [],
    this.diskon = const [],
    this.payments = const [],
    this.subtotal = 0,
    this.service = 0,
    this.pajak = 0,
    this.pembulatan = 0,
    this.total = 0,
    this.dibayar = 0,
    this.kembalian = 0,
    this.pelanggan,
    this.qrText,
    this.qrisImagePath,
    this.logoPath,
    this.footer,
    this.showLogo = false,
    this.showCustomer = true,
    this.showQr = true,
    this.showNpwp = false,
    this.showAlamat = true,
    this.showTelepon = true,
    this.showEmail = false,
    this.taxInclusive = false,
    this.cashDrawer = false,
  });

  final String storeNama;
  final String storeAlamat;
  final String storeTelepon;
  final String storeEmail;
  final String storeNpwp;
  final String nomor;
  final String tanggalLabel;
  final String kasir;
  final String tipeOrderLabel;
  final String sumberOrder;
  final String? mejaLabel;
  final List<ReceiptItem> items;
  final List<ReceiptDiscount> diskon;
  final List<ReceiptPayment> payments;
  final int subtotal;
  final int service;
  final int pajak;
  final int pembulatan;
  final int total;
  final int dibayar;
  final int kembalian;
  final String? pelanggan;
  final String? qrText;
  final String? qrisImagePath;
  final String? logoPath;
  final String? footer;
  final bool showLogo;
  final bool showCustomer;
  final bool showQr;
  final bool showNpwp;
  final bool showAlamat;
  final bool showTelepon;
  final bool showEmail;
  final bool taxInclusive;
  final bool cashDrawer;
}

class KitchenItem {
  const KitchenItem({
    required this.nama,
    required this.qty,
    this.modifiers = const [],
    this.catatan,
  });

  final String nama;
  final int qty;
  final List<String> modifiers;
  final String? catatan;
}

class KitchenData {
  const KitchenData({
    required this.tipeOrderLabel,
    required this.waktuLabel,
    required this.kasir,
    this.mejaLabel,
    this.sumberOrder = 'pos',
    this.items = const [],
  });

  final String tipeOrderLabel;
  final String? mejaLabel;
  final String sumberOrder;
  final String waktuLabel;
  final String kasir;
  final List<KitchenItem> items;
}

class RekapShiftData {
  const RekapShiftData({
    required this.storeNama,
    required this.kasir,
    required this.periodeLabel,
    required this.kasAwal,
    required this.tunai,
    required this.nonTunai,
    required this.transaksi,
    required this.cashIn,
    required this.cashOut,
    required this.refundTunai,
    required this.kasSistem,
    required this.kasFisik,
    required this.selisih,
    this.catatan,
  });

  final String storeNama;
  final String kasir;
  final String periodeLabel;
  final int kasAwal;
  final int tunai;
  final int nonTunai;
  final int transaksi;
  final int cashIn;
  final int cashOut;
  final int refundTunai;
  final int kasSistem;
  final int kasFisik;
  final int selisih;
  final String? catatan;
}
