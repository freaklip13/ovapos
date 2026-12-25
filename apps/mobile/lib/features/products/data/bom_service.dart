import 'package:drift/drift.dart';

import '../../../core/db/database.dart';

class BomException implements Exception {
  const BomException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RecipeInput {
  const RecipeInput({required this.bahanId, required this.qty});

  final String bahanId;
  final int qty;
}

class RecipeLine {
  const RecipeLine({
    required this.bahanId,
    required this.nama,
    required this.satuan,
    required this.qty,
    required this.hargaModal,
  });

  final String bahanId;
  final String nama;
  final String satuan;
  final int qty;
  final int hargaModal;

  int get subtotal => qty * hargaModal;
}

/// Resep / Bill of Materials (BOM): produk jadi → daftar bahan baku.
class BomService {
  BomService(this._db);

  final AppDatabase _db;

  /// Baris resep dasar (variant_id NULL) untuk sebuah produk.
  Future<List<RecipeLine>> getRecipeLines(String productId) async {
    final rows = await (_db.select(_db.productRecipes)
          ..where((t) => t.productId.equals(productId) & t.variantId.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    if (rows.isEmpty) {
      return const [];
    }
    final products = await _db.select(_db.products).get();
    final byId = {for (final p in products) p.id: p};
    return [
      for (final row in rows)
        if (byId[row.bahanId] != null)
          RecipeLine(
            bahanId: row.bahanId,
            nama: byId[row.bahanId]!.nama,
            satuan: row.satuan,
            qty: row.qty,
            hargaModal: byId[row.bahanId]!.hargaModal,
          ),
    ];
  }

  Future<int> recipeHpp(String productId) async {
    final lines = await getRecipeLines(productId);
    var total = 0;
    for (final line in lines) {
      total += line.subtotal;
    }
    return total;
  }

  /// Ganti seluruh resep dasar produk. Validasi: bahan harus bertipe bahan
  /// baku, qty > 0, dan tidak boleh duplikat.
  Future<void> replaceRecipes(String productId, List<RecipeInput> inputs) async {
    final seen = <String>{};
    final resolved = <(RecipeInput, Product)>[];
    for (final input in inputs) {
      if (input.qty <= 0) {
        throw const BomException('Qty bahan harus lebih dari 0.');
      }
      if (!seen.add(input.bahanId)) {
        throw const BomException('Bahan yang sama dipilih lebih dari sekali.');
      }
      final bahan = await (_db.select(_db.products)
            ..where((t) => t.id.equals(input.bahanId)))
          .getSingleOrNull();
      if (bahan == null) {
        throw const BomException('Bahan baku tidak ditemukan.');
      }
      if (bahan.tipe != 'bahan' && !bahan.isBahanBaku) {
        throw BomException('${bahan.nama} bukan bahan baku.');
      }
      resolved.add((input, bahan));
    }

    final product = await (_db.select(_db.products)
          ..where((t) => t.id.equals(productId)))
        .getSingleOrNull();
    if (product == null) {
      throw const BomException('Produk tidak ditemukan.');
    }
    if (product.tipe == 'bahan' || product.isBahanBaku) {
      if (inputs.isNotEmpty) {
        throw const BomException('Bahan baku tidak boleh memiliki resep.');
      }
    }

    await (_db.delete(_db.productRecipes)
          ..where((t) => t.productId.equals(productId) & t.variantId.isNull()))
        .go();
    for (final (input, bahan) in resolved) {
      await _db.into(_db.productRecipes).insert(
            ProductRecipesCompanion.insert(
              productId: productId,
              bahanId: input.bahanId,
              qty: input.qty,
              satuan: bahan.satuan,
            ),
          );
    }
  }

  /// Resep efektif untuk produk (varian menimpa resep dasar sesuai docs/05).
  Future<List<ProductRecipe>> effectiveRecipes(String productId, {String? variantId}) async {
    final base = await (_db.select(_db.productRecipes)
          ..where((t) => t.productId.equals(productId) & t.variantId.isNull()))
        .get();
    if (variantId == null) {
      return base;
    }
    final variant = await (_db.select(_db.productRecipes)
          ..where((t) => t.productId.equals(productId) & t.variantId.equals(variantId)))
        .get();
    return variant.isNotEmpty ? variant : base;
  }
}
