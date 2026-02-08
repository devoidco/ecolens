// lib/features/auth/presentation/pages/auth_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import 'package:go_router/go_router.dart'; // Import GoRouter for navigation

class AuthPage extends ConsumerWidget {
  const AuthPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    // Listen for changes to the authStateProvider
    // This will trigger the callback whenever the AsyncValue changes
    ref.listen(authStateProvider, (previous, next) async {
      // Add async keyword
      // Check if the state transitioned to a data state where AuthState is not null
      // This indicates successful sign-in
      if (next.hasValue && next.value != null) {
        // Delay navigation slightly to allow any pending platform messages to be processed
        // ignore: use_build_context_synchronously
        await Future.microtask(() => context.go('/'));
        // Alternative: WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/'));
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Welcome to EcoLens')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.eco, size: 100, color: Colors.green),
              const SizedBox(height: 24),
              const Text(
                'Track Your Environmental Impact',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),
              ElevatedButton(
                onPressed: authState.isLoading
                    ? null // Disable button while loading
                    : () => ref
                          .read(authStateProvider.notifier)
                          .signInAsGuest(), // Trigger sign-in
                child: authState.isLoading
                    ? const CircularProgressIndicator()
                    : const Text('Continue as Guest'),
              ),
              if (authState.hasError) ...[
                // Use hasError for clarity
                const SizedBox(height: 16),
                Text(
                  'Error: ${authState.error}',
                  style: const TextStyle(color: Colors.red),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
