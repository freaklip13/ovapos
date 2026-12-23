class CartItem {
  const CartItem({
    required this.productId,
    required this.namaSnapshot,
    this.skuSnapshot,
    required this.hargaJual,
    required this.hargaModal,
    required this.qty,
    this.catatan,
    this.trackStock = true,
  });

  final String productId;
  final String namaSnapshot;
  final String? skuSnapshot;
  final int hargaJual;
  final int hargaModal;
  final int qty;
  final String? catatan;
  final bool trackStock;

  int get subtotal => hargaJual * qty;

  CartItem copyWith({int? qty, String? catatan, bool clearCatatan = false}) {
    return CartItem(
      productId: productId,
      namaSnapshot: namaSnapshot,
      skuSnapshot: skuSnapshot,
      hargaJual: hargaJual,
      hargaModal: hargaModal,
      qty: qty ?? this.qty,
      catatan: clearCatatan ? null : (catatan ?? this.catatan),
      trackStock: trackStock,
    );
  }
}

class CartState {
  const CartState({
    this.items = const [],
    this.pelangganId,
    this.catatanPesanan,
    this.tipeOrder = 'retail',
    this.mejaId,
    this.sumberOrder = 'pos',
    this.diskonManualPersen = 0,
    this.diskonManualNominal = 0,
    this.voucherKode,
    this.voucherDiskon = 0,
  });

  final List<CartItem> items;
  final String? pelangganId;
  final String? catatanPesanan;
  final String tipeOrder;
  final String? mejaId;
  final String sumberOrder;
  final int diskonManualPersen;
  final int diskonManualNominal;
  final String? voucherKode;
  final int voucherDiskon;

  int get subtotal => items.fold(0, (sum, item) => sum + item.subtotal);
  int get total => subtotal;
  int get itemCount => items.fold(0, (sum, item) => sum + item.qty);
  bool get isEmpty => items.isEmpty;

  CartState copyWith({
    List<CartItem>? items,
    String? pelangganId,
    String? catatanPesanan,
    String? tipeOrder,
    String? mejaId,
    String? sumberOrder,
    int? diskonManualPersen,
    int? diskonManualNominal,
    String? voucherKode,
    int? voucherDiskon,
    bool clearMeja = false,
    bool clearPelanggan = false,
    bool clearCatatan = false,
    bool clearVoucher = false,
  }) {
    return CartState(
      items: items ?? this.items,
      pelangganId: clearPelanggan ? null : (pelangganId ?? this.pelangganId),
      catatanPesanan: clearCatatan ? null : (catatanPesanan ?? this.catatanPesanan),
      tipeOrder: tipeOrder ?? this.tipeOrder,
      mejaId: clearMeja ? null : (mejaId ?? this.mejaId),
      sumberOrder: sumberOrder ?? this.sumberOrder,
      diskonManualPersen: diskonManualPersen ?? this.diskonManualPersen,
      diskonManualNominal: diskonManualNominal ?? this.diskonManualNominal,
      voucherKode: clearVoucher ? null : (voucherKode ?? this.voucherKode),
      voucherDiskon: clearVoucher ? 0 : (voucherDiskon ?? this.voucherDiskon),
    );
  }
}

enum CartAddResult { added, outOfStock, requiresConfirmation }
