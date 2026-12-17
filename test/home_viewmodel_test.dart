import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dashboard_mobile/models/product_model.dart';
import 'package:dashboard_mobile/viewmodels/home_viewmodel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('HomeViewModel defaults to customer role and parses ProductModel', () {
    final vm = HomeViewModel();
    expect(vm.isAdmin, isFalse);
    expect(vm.hasMore, isFalse);

    final product = ProductModel.fromJson({
      'id': 1,
      'name': 'Kue Coklat',
      'sku': 'CAKE-01',
      'price': '75000.00',
      'stock': 12,
      'category': {'id': 7, 'name': 'Cakes', 'slug': 'cakes'},
    });

    expect(product.categoryName, 'Cakes');
    expect(product.price, 75000);
    expect(product.stock, 12);
  });
}
