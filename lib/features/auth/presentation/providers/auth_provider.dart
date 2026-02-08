// lib/features/auth/presentation/providers/auth_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Ensure this import is present
import 'package:gryn/core/services/auth_service.dart'; // Adjust path if necessary
import 'package:gryn/features/auth/data/models/user_data.dart'; // Adjust path if necessary (assuming models are in core)
import 'package:cloud_firestore/cloud_firestore.dart'; // For Firestore types like Timestamp
import 'package:gryn/features/auth/presentation/states/auth_state.dart';
import '../notifiers/auth_notifier.dart';

// Define the provider using AsyncNotifierProvider
// Now the factory function is simple, just calling AuthStateNotifier.new
// The dependencies will be read via ref inside the notifier's methods
final authStateProvider = AsyncNotifierProvider<AuthStateNotifier, AuthState?>(
  AuthStateNotifier.new,
);

// Define AuthService as a Provider so it can be injected/read by AuthStateNotifier
// Using Provider is suitable if AuthService is stateless or manages its own state internally
// If AuthService holds mutable state you want to share, consider StateProvider or AsyncNotifierProvider
final authServiceProvider = Provider<AuthService>((ref) {
  // Create and return the AuthService instance here
  // If AuthService has dependencies, read them from 'ref'
  return AuthService(); // Assuming AuthService() constructor works without arguments
});

// Provider to watch current user data (simplified version using the main provider)
final currentUserProvider = Provider<UserData?>((ref) {
  final authState = ref
      .watch(authStateProvider)
      .value; // Watch the data part of AsyncValue
  // Convert AuthState back to UserData if needed, or just use AuthState directly
  if (authState != null && authState.uid != null) {
    return UserData(
      uid: authState.uid!,
      name: authState.name ?? 'Guest',
      totalCarbonFootprint: authState.totalCarbonFootprint,
      pcfPoints: authState.pcfPoints,
    );
  }
  return null;
});

// Optional: A separate StreamProvider for real-time Firestore updates
// This would listen specifically to the user's Firestore document
final userStreamProvider = StreamProvider.family<UserData?, String>((
  ref,
  uid,
) async* {
  if (uid.isNotEmpty) {
    yield* FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.exists ? UserData.fromFirestore(snapshot) : null,
        );
  } else {
    yield null;
  }
});

// A provider to get the uid for the userStreamProvider
final currentUserIdProvider = Provider<String>((ref) {
  final authState = ref.watch(authStateProvider).value;
  return authState?.uid ?? '';
});
