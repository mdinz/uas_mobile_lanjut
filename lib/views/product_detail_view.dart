import 'package:flutter/material.dart';

import '../models/product_model.dart';
import '../theme/app_theme.dart';

class ProductDetailView extends StatelessWidget {
  const ProductDetailView({
    super.key,
    required this.product,
    required this.isAdmin,
    this.onEdit,
    this.onDelete,
  });

  final ProductModel product;
  final bool isAdmin;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  String _formatRupiah(double value) {
    final intVal = value.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < intVal.length; i++) {
      final revIndex = intVal.length - i;
      buffer.write(intVal[i]);
      if (revIndex > 1 && revIndex % 3 == 1) {
        buffer.write('.');
      }
    }
    return 'Rp $buffer';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Produk'),
        actions: [
          if (isAdmin && onEdit != null)
            IconButton(
              tooltip: 'Edit Produk',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () {
                Navigator.pop(context);
                onEdit!();
              },
            ),
          if (isAdmin && onDelete != null)
            IconButton(
              tooltip: 'Hapus Produk',
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                Navigator.pop(context);
                onDelete!();
              },
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  height: 230,
                  decoration: AppTheme.cardDecoration,
                  clipBehavior: Clip.antiAlias,
                  child: product.imageUrl.isEmpty
                      ? const Center(
                          child: Icon(
                            Icons.inventory_2_outlined,
                            size: 64,
                            color: AppTheme.textMuted,
                          ),
                        )
                      : Image.network(
                          product.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 56,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppTheme.cardDecoration,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.softSurface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppTheme.border),
                            ),
                            child: Text(
                              product.categoryName,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.navy,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'SKU: ${product.sku}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        product.name,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _formatRupiah(product.price),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.navy,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _infoChip(
                            Icons.inventory_outlined,
                            'Stok: ${product.stock}',
                          ),
                          if (product.weight > 0) ...[
                            const SizedBox(width: 8),
                            _infoChip(
                              Icons.scale_outlined,
                              '${product.weight.round()} g',
                            ),
                          ],
                        ],
                      ),
                      if (product.description.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Divider(height: 1, color: AppTheme.border),
                        const SizedBox(height: 12),
                        const Text(
                          'Deskripsi',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          product.description,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.softSurface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.navy),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
