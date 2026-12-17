import 'package:flutter/material.dart';

import '../models/product_model.dart';
import '../theme/app_theme.dart';
import '../viewmodels/home_viewmodel.dart';
import 'product_detail_view.dart';
import 'product_form_view.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final HomeViewModel _viewModel = HomeViewModel();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _viewModel.init();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.danger : AppTheme.snackDark,
      ),
    );
  }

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

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  Future<void> _openPage(String route) async {
    await Navigator.pushNamed(context, route);
    if (!mounted) return;
    await _viewModel.init();
  }

  Future<void> _openProductForm({ProductModel? product}) async {
    final payload = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => ProductFormView(
          categories: _viewModel.categories,
          product: product,
        ),
      ),
    );

    if (payload == null) return;

    try {
      await _viewModel.saveProduct(existing: product, payload: payload);
      _showSnack(
        product == null
            ? 'Produk berhasil ditambahkan'
            : 'Produk berhasil diperbarui',
      );
    } catch (error) {
      _showSnack('Gagal menyimpan produk: $error', isError: true);
    }
  }

  Future<void> _confirmDelete(ProductModel product) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus produk?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Text(
          'Produk "${product.name}" akan dihapus dari Mola Store.',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(
                color: AppTheme.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await _viewModel.deleteProduct(product);
      _showSnack('Produk dihapus');
    } catch (error) {
      _showSnack('Gagal menghapus produk: $error', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leadingWidth: 56,
            leading: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _openPage('/profile'),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _viewModel.userName.isEmpty
                          ? '?'
                          : _viewModel.userName[0].toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            title: const Text('Mola Store'),
            actions: [
              IconButton(
                tooltip: 'Muat Ulang',
                onPressed: _viewModel.init,
                icon: const Icon(Icons.refresh_rounded),
              ),
              IconButton(
                tooltip: 'Profil',
                onPressed: () => _openPage('/profile'),
                icon: const Icon(Icons.person_outline_rounded),
              ),
            ],
          ),
          floatingActionButton: _viewModel.isAdmin
              ? FloatingActionButton.extended(
                  onPressed: () => _openProductForm(),
                  backgroundColor: AppTheme.navy,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text(
                    'Tambah Produk',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                )
              : null,
          body: SafeArea(
            child: _viewModel.loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.navy),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: RefreshIndicator(
                        onRefresh: _viewModel.init,
                        color: AppTheme.navy,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                          children: [
                            _buildHeaderCard(),
                            const SizedBox(height: 12),
                            _buildSearchBar(),
                            const SizedBox(height: 12),
                            if (_viewModel.categories.isNotEmpty) ...[
                              _buildCategoryChips(),
                              const SizedBox(height: 14),
                            ],
                            if (_viewModel.errorMessage != null)
                              _buildErrorBox(_viewModel.errorMessage!),
                            Row(
                              children: [
                                const Text(
                                  'Katalog Produk',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${_viewModel.totalProducts} produk',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (_viewModel.products.isEmpty)
                              _buildEmpty()
                            else
                              ..._viewModel.products.map(_buildProductCard),
                            if (_viewModel.hasMore) ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 44,
                                child: OutlinedButton(
                                  onPressed: _viewModel.loadingMore
                                      ? null
                                      : _viewModel.loadMore,
                                  child: _viewModel.loadingMore
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text('Muat Lebih Banyak'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.softSurface,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              _viewModel.userName.isEmpty
                  ? '?'
                  : _viewModel.userName[0].toUpperCase(),
              style: const TextStyle(
                color: AppTheme.navy,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting(),
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
                Text(
                  _viewModel.userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _viewModel.isAdmin ? AppTheme.navy : AppTheme.tealSlate,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _viewModel.isAdmin ? 'ADMIN' : 'CUSTOMER',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      onChanged: _viewModel.search,
      decoration: AppTheme.inputDecoration(
        hint: 'Cari nama atau SKU produk (min. 2 huruf)...',
        icon: Icons.search_rounded,
        suffixIcon: _viewModel.searchQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _searchController.clear();
                  _viewModel.search('');
                },
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppTheme.textSecondary,
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildCategoryChips() {
    Widget chip(String label, int? categoryId) {
      final selected = _viewModel.selectedCategoryId == categoryId;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _viewModel.selectCategory(categoryId),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? AppTheme.navy : AppTheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? AppTheme.navy : AppTheme.border,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppTheme.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip('Semua', null),
          ..._viewModel.categories.map((c) => chip(c.name, c.id)),
        ],
      ),
    );
  }

  Widget _buildErrorBox(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppTheme.danger, fontSize: 12.5),
      ),
    );
  }

  Widget _buildEmpty() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTheme.softSurface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.storefront_outlined,
              size: 30,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Produk tidak ditemukan',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(ProductModel product) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: AppTheme.cardDecoration,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProductDetailView(
                product: product,
                isAdmin: _viewModel.isAdmin,
                onEdit: () => _openProductForm(product: product),
                onDelete: () => _confirmDelete(product),
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppTheme.softSurface,
                  borderRadius: BorderRadius.circular(8),
                ),
                clipBehavior: Clip.antiAlias,
                child: product.imageUrl.isEmpty
                    ? const Icon(
                        Icons.inventory_2_outlined,
                        color: AppTheme.navy,
                        size: 26,
                      )
                    : Image.network(
                        product.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.inventory_2_outlined,
                          color: AppTheme.navy,
                          size: 26,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.categoryName,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          _formatRupiah(product.price),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.navy,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Stok: ${product.stock}',
                          style: TextStyle(
                            fontSize: 12,
                            color: product.stock > 0
                                ? AppTheme.textSecondary
                                : AppTheme.danger,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_viewModel.isAdmin) ...[
                IconButton(
                  tooltip: 'Edit',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 19,
                    color: AppTheme.navy,
                  ),
                  onPressed: () => _openProductForm(product: product),
                ),
                IconButton(
                  tooltip: 'Hapus',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 19,
                    color: AppTheme.danger,
                  ),
                  onPressed: () => _confirmDelete(product),
                ),
              ] else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
