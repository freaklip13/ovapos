import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import 'cart_state.dart';

final cartProvider = NotifierProvider<CartNotifier, CartState>(CartNotifier.new);

class CartNotifier extends Notifier<CartState> {
  @override
  CartState build() => const CartState();

  Future<bool> _allowNegative() async {
    final raw = await ref.read(settingsRepositoryProvider).get('stock.allow_negative');
    return raw == 'true';
  }

  Future<CartAddResult> addProduct(
    Product product, {
    int qty = 1,
    String? catatan,
    bool force = false,
  }) async {
    if (product.trackStock && !force) {
      final stock = await ref.read(productRepositoryProvider).currentStock(product.id);
      if (stock < qty) {
        if (!await _allowNegative()) {
          return CartAddResult.outOfStock;
        }
        return CartAddResult.requiresConfirmation;
      }
    }

    final existingIndex = state.items.indexWhere((item) => item.productId == product.id);
    final items = [...state.items];
    if (existingIndex >= 0) {
      final existing = items[existingIndex];
      items[existingIndex] = existing.copyWith(
        qty: existing.qty + qty,
        catatan: catatan ?? existing.catatan,
      );
    } else {
      final tipeOrder = state.items.isEmpty
          ? (product.tipe == 'fnb' ? 'dine_in' : 'retail')
          : state.tipeOrder;
      items.add(
        CartItem(
          productId: product.id,
          namaSnapshot: product.nama,
          skuSnapshot: product.sku,
          hargaJual: product.hargaJual,
          hargaModal: product.hargaModal,
          qty: qty,
          catatan: catatan,
          trackStock: product.trackStock,
        ),
      );
      state = state.copyWith(items: items, tipeOrder: tipeOrder);
      return CartAddResult.added;
    }
    state = state.copyWith(items: items);
    return CartAddResult.added;
  }

  void updateQty(String productId, int qty) {
    if (qty <= 0) {
      removeItem(productId);
      return;
    }
    final items = [
      for (final item in state.items) item.productId == productId ? item.copyWith(qty: qty) : item,
    ];
    state = state.copyWith(items: items);
  }

  void removeItem(String productId) {
    state = state.copyWith(items: state.items.where((item) => item.productId != productId).toList());
  }

  void updateItemNote(String productId, String? note) {
    final items = [
      for (final item in state.items)
        item.productId == productId
            ? item.copyWith(catatan: note, clearCatatan: note == null || note.isEmpty)
            : item,
    ];
    state = state.copyWith(items: items);
  }

  void setPelangganId(String? id) {
    state = state.copyWith(pelangganId: id, clearPelanggan: id == null);
  }

  void setCatatanPesanan(String? note) {
    state = state.copyWith(catatanPesanan: note, clearCatatan: note == null);
  }

  void setTipeOrder(String tipe) {
    state = state.copyWith(tipeOrder: tipe, clearMeja: tipe != 'dine_in');
  }

  void setMejaId(String? id) {
    state = state.copyWith(mejaId: id, clearMeja: id == null);
  }

  void setSumberOrder(String sumber) {
    state = state.copyWith(sumberOrder: sumber);
  }

  void setDiskonManualPersen(int basisPoint) {
    state = state.copyWith(diskonManualPersen: basisPoint, diskonManualNominal: 0);
  }

  void setDiskonManualNominal(int nominal) {
    state = state.copyWith(diskonManualNominal: nominal, diskonManualPersen: 0);
  }

  void setVoucher(String? kode, int diskonNominal) {
    state = state.copyWith(
      voucherKode: kode,
      voucherDiskon: diskonNominal,
      clearVoucher: kode == null,
    );
  }

  void clearVoucher() {
    state = state.copyWith(clearVoucher: true);
  }

  void clear() {
    state = const CartState();
  }
}
