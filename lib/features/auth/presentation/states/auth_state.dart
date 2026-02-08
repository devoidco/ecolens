// lib/features/auth/presentation/states/auth_state.dart
import '../../data/models/user_data.dart'; // Adjust path if necessary
import 'package:firebase_auth/firebase_auth.dart'; // For User type

class AuthState {
  final String? uid; // Keep UID accessible even when user data is being fetched
  final String? name;
  final double totalCarbonFootprint;
  final int pcfPoints;

  AuthState({
    this.uid,
    this.name,
    this.totalCarbonFootprint = 0.0,
    this.pcfPoints = 0,
  });

  AuthState copyWith({
    String? uid,
    String? name,
    double? totalCarbonFootprint,
    int? pcfPoints,
  }) {
    return AuthState(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      totalCarbonFootprint: totalCarbonFootprint ?? this.totalCarbonFootprint,
      pcfPoints: pcfPoints ?? this.pcfPoints,
    );
  }

  // Factory to create from UserData model
  factory AuthState.fromUserData(UserData userData) {
    return AuthState(
      uid: userData.uid,
      name: userData.name,
      totalCarbonFootprint: userData.totalCarbonFootprint,
      pcfPoints: userData.pcfPoints,
    );
  }

  // Factory for initial/guest state (before fetching details)
  factory AuthState.fromFirebaseUser(User firebaseUser) {
    return AuthState(
      uid: firebaseUser.uid,
      name: 'Guest User ${firebaseUser.uid.substring(0, 8)}', // Default name
      // Other fields will be updated later when fetching from Firestore
    );
  }
}
