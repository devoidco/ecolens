// lib/features/scanner/domain/entities/receipt_item.dart

class ReceiptItem {
  String name; // Mutable for user edits (if needed in UI state)
  double price; // Mutable for user edits (if needed in UI state)
  int quantity; // Added for receipt items, default to 1
  String? category; // Optional category for better factor matching

  ReceiptItem({
    required this.name,
    required this.price,
    this.quantity = 1, // Default quantity is 1
    this.category,
  });

  // Optional: Add a copyWith method for easy updates in UI state
  ReceiptItem copyWith({
    String? name,
    double? price,
    int? quantity,
    String? category,
  }) {
    return ReceiptItem(
      name: name ?? this.name,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      category: category ?? this.category,
    );
  }
}
