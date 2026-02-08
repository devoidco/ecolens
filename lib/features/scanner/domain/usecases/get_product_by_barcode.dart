import '../entities/product_entity.dart';
import '../repositories/product_repository.dart';

class GetProductByBarcode {
  final ProductRepository repository;

  GetProductByBarcode(this.repository);

  Future<ProductEntity> call(String barcode) {
    return repository.getProductByBarcode(barcode);
  }
}
