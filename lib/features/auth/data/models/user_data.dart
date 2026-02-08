// lib/features/auth/data/models/user_data.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class UserData {
  final String uid;
  final String name;
  final double totalCarbonFootprint;
  final int pcfPoints;

  UserData({
    required this.uid,
    required this.name,
    required this.totalCarbonFootprint,
    required this.pcfPoints,
  });

  factory UserData.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data()!;
    return UserData(
      uid: snapshot.id,
      name: data['name'] ?? 'Guest User',
      totalCarbonFootprint:
          (data['totalCarbonFootprint'] as num?)?.toDouble() ?? 0.0,
      pcfPoints: data['pcfPoints']?.toInt() ?? 0,
    );
  }
}
