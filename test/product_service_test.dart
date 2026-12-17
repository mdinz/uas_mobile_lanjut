import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:dashboard_mobile/services/product_service.dart';

void main() {
  test(
    'fetchProfileSummary reads role and name from profile user payload',
    () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/profile');
        expect(request.headers['Authorization'], 'Bearer admin-token');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'user': {
                'id': 1,
                'name': 'Admin Mola',
                'email': 'admin@tokodemo.test',
                'role': 'admin',
                'is_active': true,
              },
              'profile': {'full_name': 'Admin Mola', 'avatar': null},
            },
          }),
          200,
        );
      });

      final profile = await ProductService.fetchProfileSummary(
        'admin-token',
        client: mockClient,
      );

      expect(profile?['name'], 'Admin Mola');
      expect(profile?['role'], 'admin');
    },
  );

  test('fetchCategories sends api-key header and parses categories', () async {
    final mockClient = MockClient((request) async {
      expect(request.headers['api-key'], ProductService.apiKey);
      expect(request.url.path, '/api/categories');
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {'id': 4, 'name': 'Aksesoris', 'slug': 'aksesoris', 'is_active': true},
          ],
        }),
        200,
      );
    });

    final categories = await ProductService.fetchCategories(client: mockClient);
    expect(categories, hasLength(1));
    expect(categories.single.id, 4);
    expect(categories.single.name, 'Aksesoris');
  });

  test('fetchProducts supports search, category, and pagination', () async {
    final mockClient = MockClient((request) async {
      expect(request.headers['api-key'], ProductService.apiKey);
      expect(request.url.path, '/api/products/search');
      expect(request.url.queryParameters['keyword'], 'headphone');
      return http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 49,
              'name': 'Headphone Wireless',
              'sku': 'EM-001',
              'price': '349000.00',
              'stock': 25,
              'category': {'id': 4, 'name': 'Aksesoris', 'slug': 'aksesoris'},
            },
          ],
          'pagination': {'current_page': 1, 'last_page': 2, 'total': 15},
        }),
        200,
      );
    });

    final result = await ProductService.fetchProducts(
      keyword: 'headphone',
      client: mockClient,
    );
    expect(result.products, hasLength(1));
    expect(result.products.single.price, 349000);
    expect(result.hasMore, isTrue);
  });

  test('createProduct and updateProduct send Bearer token and api-key', () async {
    final mockClient = MockClient((request) async {
      expect(request.headers['api-key'], ProductService.apiKey);
      expect(request.headers['Authorization'], 'Bearer admin-token');
      if (request.method == 'POST') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 100,
              'name': 'Produk Baru',
              'sku': 'SKU-100',
              'price': '50000.00',
              'stock': 5,
            },
          }),
          201,
        );
      }
      if (request.method == 'PUT') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 100,
              'name': 'Produk Update',
              'sku': 'SKU-100',
              'price': '60000.00',
              'stock': 8,
            },
          }),
          200,
        );
      }
      return http.Response('Unexpected', 500);
    });

    final created = await ProductService.createProduct(
      payload: {'name': 'Produk Baru', 'sku': 'SKU-100', 'price': 50000, 'stock': 5},
      accessToken: 'admin-token',
      client: mockClient,
    );
    expect(created.id, 100);

    final updated = await ProductService.updateProduct(
      id: 100,
      payload: {'name': 'Produk Update', 'sku': 'SKU-100', 'price': 60000, 'stock': 8},
      accessToken: 'admin-token',
      client: mockClient,
    );
    expect(updated.name, 'Produk Update');
    expect(updated.stock, 8);
  });
}
