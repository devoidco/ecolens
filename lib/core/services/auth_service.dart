import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Guest login function
  Future<User?> signInAsGuest() async {
    try {
      // Firebase Auth doesn't have a direct "guest" login, so we'll create an anonymous user
      UserCredential result = await _auth.signInAnonymously();
      User? user = result.user;

      if (user != null) {
        // Create a user document in Firestore if it doesn't exist
        await _firestore.collection('users').doc(user.uid).set(
          {
            'uid': user.uid,
            'name':
                'Guest User ${user.uid.substring(0, 8)}', // Generate a default name
            'createdAt': FieldValue.serverTimestamp(),
            'totalCarbonFootprint': 0.0,
            'pcfPoints': 0, // Initialize PCF points
          },
          SetOptions(merge: true),
        ); // Use merge to avoid overwriting if doc already exists
      }

      return user;
    } catch (e) {
      debugPrint("Error signing in as guest: $e");
      rethrow; // Re-throw to handle in UI
    }
  }

  User? getCurrentUser() {
    return _auth.currentUser;
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
