import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
// Update import paths based on your actual structure
import 'package:gryn/features/auth/presentation/providers/auth_provider.dart';
import 'package:gryn/features/auth/data/models/user_data.dart'; // Updated path
import 'package:gryn/features/auth/data/models/pcf_history.dart'; // Updated path

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the currentUserProvider which returns UserData?
    final currentUser = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              ref.read(authStateProvider.notifier).signOut();
              context.go('/auth'); // Ensure '/auth' route exists
            },
          ),
        ],
      ),
      // --- CORRECTED: Handle nullable UserData directly ---
      body: currentUser == null
          ? const Center(child: Text('Please sign in to continue.'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. User Card
                  _buildUserCard(
                    context,
                    currentUser,
                  ), // currentUser is now non-null here
                  const SizedBox(height: 24),

                  // 2. Carbon Footprint Histories
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recent Footprints',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          // Navigate to full history page (not implemented yet)
                          // context.push('/history');
                        },
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildHistoryList(
                    currentUser.uid,
                  ), // Pass uid from non-null currentUser
                ],
              ),
            ),
      // 3. Navbar (Bottom Navigation Bar)
      bottomNavigationBar: _buildBottomNavBar(context),
    );
  }

  Widget _buildUserCard(BuildContext context, UserData userData) {
    // userData is now guaranteed non-null here
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  userData.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Icon(Icons.account_circle, size: 40),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Carbon Footprint',
                        style: TextStyle(color: Colors.grey),
                      ),
                      Text(
                        '${userData.totalCarbonFootprint.toStringAsFixed(2)} kg CO₂e',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PCF Points',
                        style: TextStyle(color: Colors.grey),
                      ),
                      Text(
                        '${userData.pcfPoints}',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryList(String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('pcf_histories')
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .limit(3) // Limit to latest 3
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final histories = snapshot.data?.docs ?? [];

        if (histories.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: Text('No history yet. Start scanning!'),
            ),
          );
        }

        return Column(
          children: histories.map((doc) {
            // --- CORRECTED: Cast QueryDocumentSnapshot to DocumentSnapshot<Map<String, dynamic>> ---
            final DocumentSnapshot<Map<String, dynamic>> typedDoc =
                doc as DocumentSnapshot<Map<String, dynamic>>;
            final history = PCFHistory.fromFirestore(
              typedDoc,
            ); // Pass the correctly typed snapshot
            // --- END CORRECTION ---

            return Card(
              child: ListTile(
                title: Text(
                  'Total: ${history.totalPcfKg.toStringAsFixed(2)} kg CO₂e',
                ),
                subtitle: Text(
                  // --- CORRECTED: Handle potential null timestamp ---
                  '${history.items.length} items • ${history.timestamp?.toDate().toString().split(' ')[0] ?? 'Date Unknown'}',
                  // If history.timestamp is not null, call toDate(), then toString(), then split.
                  // If history.timestamp is null, use 'Date Unknown' as a fallback.
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  // Navigate to detail page for this history (not implemented)
                },
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildBottomNavBar(BuildContext context) {
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      items: [
        BottomNavigationBarItem(
          icon: const Icon(Icons.receipt),
          label: 'Scan Receipt',
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.camera_alt),
          label: 'Scan Item',
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.edit),
          label: 'Manual Input',
        ),
      ],
      onTap: (index) {
        String path;
        switch (index) {
          case 0:
            path = '/scanner/receipt';
            break;
          case 1:
            path = '/scanner/item';
            break;
          case 2:
            path = '/scanner/manual';
            break;
          default:
            path = '/'; // Fallback
        }
        context.go(path);
      },
    );
  }
}
