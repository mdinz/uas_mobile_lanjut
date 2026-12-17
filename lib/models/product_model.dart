/// Model kategori produk dari Mola Store API (`/categories`).
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.slug = '',
    this.description = '',
    this.isActive = true,
  });

  final int id;
  final String name;
  final String slug;
  final String description;
  final bool isActive;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? '',
      slug: (json['slug'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }
}

/// Model produk dari Mola Store API (`/products`).
class ProductModel {
  const ProductModel({
    required this.id,
    required this.name,
    required this.sku,
    required this.price,
    required this.stock,
    this.slug = '',
    this.description = '',
    this.weight = 0,
    this.imageUrl = '',
    this.isActive = true,
    this.category,
  });

  final int id;
  final String name;
  final String sku;
  final double price;
  final int stock;
  final String slug;
  final String description;
  final double weight;
  final String imageUrl;
  final bool isActive;
  final CategoryModel? category;

  int? get categoryId => category?.id;
  String get categoryName => category?.name ?? 'Umum';

  static double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final rawCategory = json['category'];
    return ProductModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? '',
      sku: (json['sku'] as String?) ?? '',
      price: _parseDouble(json['price']),
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      slug: (json['slug'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      weight: _parseDouble(json['weight']),
      imageUrl: (json['image_url'] as String?) ?? '',
      isActive: (json['is_active'] as bool?) ?? true,
      category: rawCategory is Map<String, dynamic>
          ? CategoryModel.fromJson(rawCategory)
          : null,
    );
  }

  Map<String, dynamic> toPayload({int? overrideCategoryId}) => {
        if (overrideCategoryId != null || category?.id != null)
          'category_id': overrideCategoryId ?? category?.id,
        'name': name,
        'sku': sku,
        'description': description,
        'price': price,
        'stock': stock,
        if (weight > 0) 'weight': weight,
        'is_active': isActive,
      };
}
