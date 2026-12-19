// lib/core/services/catalog_category_lookup.dart
//
// CHANGELOG
// 2026-12-07: Criado. Descobre a categoria de cada produto de um pedido para
// o título de categoria no cupom (ex.: [CAIPIRINHAS] antes de "Vodka Comum").
// - categoryNamesFor(ids): devolve {id do produto: nome da categoria}. Duas
//   consultas simples, sem depender de relação entre as tabelas:
//   catalog_products (id, category_id) e catalog_categories (id, name).
// - Cache em memória (10 minutos) por produto e por categoria: um pedido novo
//   com produtos já conhecidos não faz consulta nenhuma.
// - Nunca lança exceção nem atrasa a impressão: se a leitura do catálogo falhar
//   (sem permissão, sem rede), devolve só o que já está no cache e o cupom sai
//   sem o título dos demais.
// - Só lê; não grava nada no banco.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

const Duration _ttl = Duration(minutes: 10);

class _Entry {
  const _Entry(this.value, this.at);

  final String? value;
  final DateTime at;

  bool get fresh => DateTime.now().difference(at) < _ttl;
}

/// Categoria de cada produto (id do produto -> nome da categoria).
class CatalogCategoryLookup {
  CatalogCategoryLookup({SupabaseClient? client}) : _client = client;

  final SupabaseClient? _client;

  /// produto -> id da categoria (null = produto sem categoria).
  final Map<String, _Entry> _productCategory = {};

  /// categoria -> nome.
  final Map<String, _Entry> _categoryName = {};

  SupabaseClient get _db => _client ?? SupabaseService.instance.client;

  /// {id do produto: nome da categoria} para os [productIds] conhecidos.
  Future<Map<String, String>> categoryNamesFor(
    Iterable<String> productIds,
  ) async {
    final ids = productIds.toSet();
    if (ids.isEmpty) return const {};

    try {
      final missingProducts = [
        for (final id in ids)
          if (!(_productCategory[id]?.fresh ?? false)) id,
      ];
      if (missingProducts.isNotEmpty) {
        final rows = await _db
            .from('catalog_products')
            .select('id, category_id')
            .inFilter('id', missingProducts);
        final now = DateTime.now();
        final found = <String>{};
        for (final row in rows) {
          final id = row['id'] as String?;
          if (id == null) continue;
          found.add(id);
          _productCategory[id] = _Entry(row['category_id'] as String?, now);
        }
        for (final id in missingProducts) {
          if (!found.contains(id)) _productCategory[id] = _Entry(null, now);
        }
      }

      final categoryIds = <String>{
        for (final id in ids)
          if (_productCategory[id]?.value != null) _productCategory[id]!.value!,
      };
      final missingCategories = [
        for (final id in categoryIds)
          if (!(_categoryName[id]?.fresh ?? false)) id,
      ];
      if (missingCategories.isNotEmpty) {
        final rows = await _db
            .from('catalog_categories')
            .select('id, name')
            .inFilter('id', missingCategories);
        final now = DateTime.now();
        final found = <String>{};
        for (final row in rows) {
          final id = row['id'] as String?;
          if (id == null) continue;
          found.add(id);
          _categoryName[id] = _Entry(row['name'] as String?, now);
        }
        for (final id in missingCategories) {
          if (!found.contains(id)) _categoryName[id] = _Entry(null, now);
        }
      }
    } catch (_) {
      // Sem permissão ou sem rede: segue com o que já está no cache.
    }

    final result = <String, String>{};
    for (final id in ids) {
      final categoryId = _productCategory[id]?.value;
      if (categoryId == null) continue;
      final name = _categoryName[categoryId]?.value;
      if (name != null && name.trim().isNotEmpty) result[id] = name;
    }
    return result;
  }
}

/// Instância única usada pelo dashboard (o cache vale para a sessão).
final CatalogCategoryLookup catalogCategoryLookup = CatalogCategoryLookup();