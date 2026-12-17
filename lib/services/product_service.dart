import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/product_model.dart';

class ProductException implements Exception {
  const ProductException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ProductPageResult {
  const ProductPageResult({
    required this.products,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<ProductModel> products;
  final int currentPage;
  final int lastPage;
  final int total;

  bool get hasMore => currentPage < lastPage;
}

/// Service untuk berkomunikasi dengan Mola Store API (`https://mola.forloop.my.id/api`).
class ProductService {
  static const String baseUrl = 'https://mola.forloop.my.id/api';
  static const String apiKey = 'moL@-2026';
  static const Duration _timeout = Duration(seconds: 15);

  static Map<String, String> _headers({
    String? accessToken,
    bool includeJsonContentType = true,
  }) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'api-key': apiKey,
    };
    if (includeJsonContentType) {
      headers['Content-Type'] = 'application/json';
    }
    if (accessToken != null && accessToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $accessToken';
    }
    return headers;
  }

  static Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(_timeout);
    } on http.ClientException catch (error) {
      throw ProductException('Gagal terhubung ke server: ${error.message}');
    } on TimeoutException {
      throw const ProductException('Koneksi ke server melewati batas waktu.');
    }
  }

  static Map<String, dynamic> _decodeJson(http.Response response) {
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw ProductException(
        'Respons server tidak valid.',
        statusCode: response.statusCode,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw ProductException(
        'Format respons server tidak sesuai.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final msg = decoded['message'];
      throw ProductException(
        msg is String && msg.isNotEmpty
            ? msg
            : 'Permintaan gagal (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    return decoded;
  }

  /// Ambil profil ringkas (`name`, `role`) dari `/profile` Mola Store API.
  static Future<Map<String, String>?> fetchProfileSummary(
    String accessToken, {
    http.Client? client,
  }) async {
    final uri = Uri.parse('$baseUrl/profile');
    final headers = _headers(accessToken: accessToken);
    final response = await _send(
      client != null
          ? client.get(uri, headers: headers)
          : http.get(uri, headers: headers),
    );

    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    final data = decoded['data'];
    if (data is! Map<String, dynamic>) return null;

    final user = data['user'] is Map<String, dynamic>
        ? data['user'] as Map<String, dynamic>
        : (data['profile'] is Map<String, dynamic>
              ? data['profile'] as Map<String, dynamic>
              : data);

    return {
      'name': (user['name'] as String?) ?? 'Pengguna',
      'role': (user['role'] as String?) ?? 'customer',
      'email': (user['email'] as String?) ?? '',
    };
  }

  /// GET `/categories`
  static Future<List<CategoryModel>> fetchCategories({
    http.Client? client,
  }) async {
    final uri = Uri.parse('$baseUrl/categories?per_page=50');
    final headers = _headers(includeJsonContentType: false);
    final response = await _send(
      client != null
          ? client.get(uri, headers: headers)
          : http.get(uri, headers: headers),
    );

    final decoded = _decodeJson(response);
    final rawList = (decoded['data'] as List<dynamic>? ?? []);
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(CategoryModel.fromJson)
        .toList();
  }

  /// GET `/products`, `/products/category/{id}`, atau `/products/search?keyword=...`
  static Future<ProductPageResult> fetchProducts({
    int page = 1,
    int? categoryId,
    String? keyword,
    http.Client? client,
  }) async {
    final trimmed = keyword?.trim() ?? '';
    final Uri uri;
    if (trimmed.length >= 2) {
      uri = Uri.parse('$baseUrl/products/search').replace(
        queryParameters: {'keyword': trimmed, 'page': '$page'},
      );
    } else if (categoryId != null) {
      uri = Uri.parse('$baseUrl/products/category/$categoryId?page=$page');
    } else {
      uri = Uri.parse('$baseUrl/products?page=$page');
    }

    final headers = _headers(includeJsonContentType: false);
    final response = await _send(
      client != null
          ? client.get(uri, headers: headers)
          : http.get(uri, headers: headers),
    );

    final decoded = _decodeJson(response);
    final rawList = (decoded['data'] as List<dynamic>? ?? []);
    final products = rawList
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .toList();

    final pagination = decoded['pagination'] as Map<String, dynamic>? ?? {};
    return ProductPageResult(
      products: products,
      currentPage: (pagination['current_page'] as num?)?.toInt() ?? page,
      lastPage: (pagination['last_page'] as num?)?.toInt() ?? page,
      total: (pagination['total'] as num?)?.toInt() ?? products.length,
    );
  }

  /// POST `/products` (khusus Admin)
  static Future<ProductModel> createProduct({
    required Map<String, dynamic> payload,
    required String accessToken,
    http.Client? client,
  }) async {
    final uri = Uri.parse('$baseUrl/products');
    final headers = _headers(accessToken: accessToken);
    final body = jsonEncode(payload);
    final response = await _send(
      client != null
          ? client.post(uri, headers: headers, body: body)
          : http.post(uri, headers: headers, body: body),
    );

    final decoded = _decodeJson(response);
    final data = decoded['data'] as Map<String, dynamic>? ?? {};
    return ProductModel.fromJson(data);
  }

  /// PUT `/products/{id}` (khusus Admin)
  static Future<ProductModel> updateProduct({
    required int id,
    required Map<String, dynamic> payload,
    required String accessToken,
    http.Client? client,
  }) async {
    final uri = Uri.parse('$baseUrl/products/$id');
    final headers = _headers(accessToken: accessToken);
    final body = jsonEncode(payload);
    final response = await _send(
      client != null
          ? client.put(uri, headers: headers, body: body)
          : http.put(uri, headers: headers, body: body),
    );

    final decoded = _decodeJson(response);
    final data = decoded['data'] as Map<String, dynamic>? ?? {};
    return ProductModel.fromJson(data);
  }

  /// DELETE `/products/{id}` (khusus Admin)
  static Future<void> deleteProduct({
    required int id,
    required String accessToken,
    http.Client? client,
  }) async {
    final uri = Uri.parse('$baseUrl/products/$id');
    final headers = _headers(accessToken: accessToken);
    final response = await _send(
      client != null
          ? client.delete(uri, headers: headers)
          : http.delete(uri, headers: headers),
    );

    _decodeJson(response);
  }
}
