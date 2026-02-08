// lib/features/auth/presentation/notifiers/auth_notifier.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:gryn/features/auth/presentation/states/auth_state.dart';
import '../../data/models/user_data.dart';
import '../providers/auth_provider.dart';
import 'package:flutter/foundation.dart' show debugPrint;

// Remove AuthService from the constructor
class AuthStateNotifier extends AsyncNotifier<AuthState?> {
  // No longer hold _authService as an instance variable here
  // We will get it via ref inside the build method

  @override
  Future<AuthState?> build() async {
    // Use Future<T> instead of FutureOr<T> for clarity in this context
    // Get the AuthService instance from the provider reference
    final authService = ref.read(
      authServiceProvider,
    ); // Use the provider name you defined

    // Check if user is already signed in on app start
    final firebaseUser = authService.getCurrentUser();
    if (firebaseUser != null) {
      // Fetch user data from Firestore
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(firebaseUser.uid)
            .get();
        if (doc.exists) {
          final userData = UserData.fromFirestore(doc);
          return AuthState.fromUserData(userData);
        } else {
          // User exists in Auth but not in Firestore (shouldn't happen with our guest sign-in)
          // Return a minimal state or handle this case
          return AuthState(uid: firebaseUser.uid, name: 'Guest User');
        }
      } catch (e) {
        debugPrint("Error fetching user data on startup: $e");
        rethrow; // Rethrow to be caught by the provider's AsyncValue state
      }
    }
    return null; // Not signed in initially
  }

  // For methods like signInAsGuest, we also need the authService instance.
  // We can pass it as a parameter or read it again from ref.
  // Reading from ref is the standard way within a Notifier method.
  Future<void> signInAsGuest() async {
    // Get the AuthService instance from the provider reference within this method
    final authService = ref.read(
      authServiceProvider,
    ); // Use the provider name you defined

    state = const AsyncValue.loading(); // Set loading state explicitly

    try {
      await authService.signInAsGuest();
      final firebaseUser = authService.getCurrentUser();

      if (firebaseUser != null) {
        // Fetch user data from Firestore after sign-in
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(firebaseUser.uid)
            .get();
        final userData = UserData.fromFirestore(doc);
        final authState = AuthState.fromUserData(userData);
        state = AsyncValue.data(authState); // Set successful data
      } else {
        // This shouldn't happen if sign-in was successful
        state = const AsyncValue.error('Sign-in failed', StackTrace.empty);
      }
    } catch (e, stack) {
      state = AsyncValue.error(e, stack); // Set error state
    }
  }

  // Method to update user data in state after recording PCF or other updates
  // This method updates the *data* part of the current AsyncValue
  void updateUserWithPCF(double newTotalFootprint, int newPcfPoints) {
    final currentState = state.value; // Get the current data part (AuthState?)
    if (currentState != null) {
      final updatedState = currentState.copyWith(
        totalCarbonFootprint: newTotalFootprint,
        pcfPoints: newPcfPoints,
      );
      // To update the data part while preserving the AsyncValue wrapper type (data, error, loading),
      // we simply call AsyncValue.data with the new data.
      // This overwrites the previous AsyncValue with a new one containing the updated data.
      state = AsyncValue.data(updatedState);
    }
  }

  Future<void> signOut() async {
    // Get the AuthService instance from the provider reference within this method
    final authService = ref.read(
      authServiceProvider,
    ); // Use the provider name you defined

    try {
      await authService.signOut();
      state = const AsyncValue.data(null); // Reset state to not signed in
      // ignore: unused_catch_stack
    } catch (e, stack) {
      // Handle sign-out error if necessary, maybe show a snackbar
      debugPrint("Sign out error: $e");
      // We might want to keep the user logged in if sign-out fails
      // For now, just print the error. The state remains as it was.
      // Or, explicitly set an error state if desired:
      // state = AsyncValue.error(e, stack);
    }
  }
}
