import 'package:flutter/foundation.dart';

import '../models/product_model.dart';
import '../services/preference_service.dart';
import '../services/product_service.dart';

/// ViewModel untuk HomeView (Mola Store): mengelola daftar produk, kategori,
/// pencarian, pagination, serta hak akses Admin vs Customer.
class HomeViewModel extends ChangeNotifier {
  List<ProductModel> _products = [];
  List<CategoryModel> _categories = [];
  String _userName = 'Pengguna';
  String _userRole = 'customer';
  String? _accessToken;
  int? _selectedCategoryId;
  String _searchQuery = '';
  int _currentPage = 1;
  int _lastPage = 1;
  int _totalProducts = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _errorMessage;

  List<ProductModel> get products => _products;
  List<CategoryModel> get categories => _categories;
  String get userName => _userName;
  String get userRole => _userRole;
  int? get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;
  int get currentPage => _currentPage;
  int get totalProducts => _totalProducts;
  bool get hasMore => _currentPage < _lastPage;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  String? get errorMessage => _errorMessage;

  bool get isAdmin => _userRole.toLowerCase() == 'admin';
  int get outOfStockCount => _products.where((p) => p.stock <= 0).length;

  Future<void> init() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _accessToken = await PreferenceService.getAccessToken();
      if (_accessToken != null && _accessToken!.isNotEmpty) {
        final profile = await ProductService.fetchProfileSummary(_accessToken!);
        if (profile != null) {
          _userName = profile['name'] ?? 'Pengguna';
          _userRole = profile['role'] ?? 'customer';
        }
      }

      final catsFuture = ProductService.fetchCategories();
      final prodsFuture = ProductService.fetchProducts(
        page: 1,
        categoryId: _selectedCategoryId,
        keyword: _searchQuery,
      );

      final cats = await catsFuture;
      final pageResult = await prodsFuture;

      _categories = cats;
      _products = pageResult.products;
      _currentPage = pageResult.currentPage;
      _lastPage = pageResult.lastPage;
      _totalProducts = pageResult.total;
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> refreshProducts() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final pageResult = await ProductService.fetchProducts(
        page: 1,
        categoryId: _selectedCategoryId,
        keyword: _searchQuery,
      );
      _products = pageResult.products;
      _currentPage = pageResult.currentPage;
      _lastPage = pageResult.lastPage;
      _totalProducts = pageResult.total;
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_loadingMore || !hasMore) return;
    _loadingMore = true;
    notifyListeners();

    try {
      final pageResult = await ProductService.fetchProducts(
        page: _currentPage + 1,
        categoryId: _selectedCategoryId,
        keyword: _searchQuery,
      );
      _products = [..._products, ...pageResult.products];
      _currentPage = pageResult.currentPage;
      _lastPage = pageResult.lastPage;
      _totalProducts = pageResult.total;
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectCategory(int? categoryId) async {
    _selectedCategoryId = categoryId;
    await refreshProducts();
  }

  Future<void> search(String keyword) async {
    _searchQuery = keyword;
    if (keyword.trim().length == 1) {
      notifyListeners();
      return;
    }
    await refreshProducts();
  }

  Future<void> saveProduct({
    ProductModel? existing,
    required Map<String, dynamic> payload,
  }) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      throw const ProductException('Token tidak ditemukan. Silakan login ulang.');
    }

    if (existing == null) {
      final created = await ProductService.createProduct(
        payload: payload,
        accessToken: token,
      );
      _products = [created, ..._products];
      _totalProducts += 1;
    } else {
      final updated = await ProductService.updateProduct(
        id: existing.id,
        payload: payload,
        accessToken: token,
      );
      final idx = _products.indexWhere((p) => p.id == existing.id);
      if (idx >= 0) {
        _products[idx] = updated;
      }
    }
    notifyListeners();
  }

  Future<void> deleteProduct(ProductModel product) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      throw const ProductException('Token tidak ditemukan. Silakan login ulang.');
    }

    await ProductService.deleteProduct(id: product.id, accessToken: token);
    _products.removeWhere((p) => p.id == product.id);
    if (_totalProducts > 0) _totalProducts -= 1;
    notifyListeners();
  }
}
