// lib/features/auth/data/models/pcf_history.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gryn/features/scanner/domain/entities/receipt_item.dart';

class PCFHistory {
  final String id;
  final String userId;
  final double totalPcfKg;
  final double totalTreesNeeded;
  final double totalDeforestationM2;
  final String fearFactor;
  final List<ReceiptItem> items;
  final Timestamp? timestamp; // Make it nullable

  // Constructor accepts a nullable Timestamp
  PCFHistory({
    required this.id,
    required this.userId,
    required this.totalPcfKg,
    required this.totalTreesNeeded,
    required this.totalDeforestationM2,
    required this.fearFactor,
    required this.items,
    this.timestamp, // Accepts Timestamp? (or null)
  });

  // Factory to create from Firestore DocumentSnapshot (when reading)
  factory PCFHistory.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data()!;
    final itemMaps = List<Map<String, dynamic>>.from(data['items'] ?? []);
    final items = itemMaps
        .map(
          (map) => ReceiptItem(
            name: map['name'] as String,
            price: (map['price'] as num).toDouble(),
            quantity: map['quantity']?.toInt() ?? 1,
            category: map['category'] as String?,
          ),
        )
        .toList();

    return PCFHistory(
      id: snapshot.id,
      userId: data['userId'] as String,
      totalPcfKg: (data['totalPcfKg'] as num).toDouble(),
      totalTreesNeeded: (data['totalTreesNeeded'] as num).toDouble(),
      totalDeforestationM2: (data['totalDeforestationM2'] as num).toDouble(),
      fearFactor: data['fearFactor'] as String,
      items: items,
      timestamp:
          data['timestamp'] as Timestamp?, // Read as Timestamp? from Firestore
    );
  }

  // Method to convert to Firestore Map (when writing)
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'totalPcfKg': totalPcfKg,
      'totalTreesNeeded': totalTreesNeeded,
      'totalDeforestationM2': totalDeforestationM2,
      'fearFactor': fearFactor,
      'items': items
          .map(
            (item) => {
              'name': item.name,
              'price': item.price,
              'quantity': item.quantity,
              'category': item.category,
            },
          )
          .toList(),
      // If the instance's timestamp is null (new record), use server timestamp.
      // If it has a value (loaded from Firestore), use that value (though unlikely to update it).
      'timestamp': timestamp ?? FieldValue.serverTimestamp(),
    };
  }
}
