import '../entities/product_entity.dart';

abstract class ProductRepository {
  Future<ProductEntity> getProductByBarcode(String barcode);
}
