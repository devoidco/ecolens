class ProductEntity {
  final String name;
  final String brand;
  final List<String> ingredients;
  final List<String> packagingMaterials;

  const ProductEntity({
    required this.name,
    required this.brand,
    required this.ingredients,
    required this.packagingMaterials,
  });
}
