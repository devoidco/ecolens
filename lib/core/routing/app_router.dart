// lib/core/routing/app_router.dart
import 'package:go_router/go_router.dart';
import '../../features/home/presentation/pages/home_page.dart'; // New home page
import '../../features/scanner/presentation/pages/receipt_scanner_page.dart'; // Updated
import '../../features/scanner/presentation/pages/manual_input_page.dart'; // Updated
import '../../features/scanner/presentation/pages/item_scanner_page.dart'; // New page
import '../../features/auth/presentation/pages/auth_page.dart'; // New auth page

final GoRouter appRouter = GoRouter(
  initialLocation: '/auth', // Start with auth page
  routes: [
    GoRoute(
      path: '/auth',
      builder: (context, state) => const AuthPage(), // New auth page
    ),
    GoRoute(
      path: '/',
      builder: (context, state) => const HomePage(), // New home page
    ),
    GoRoute(
      path: '/scanner/receipt',
      builder: (context, state) => const ReceiptScannerPage(), // Updated
    ),
    GoRoute(
      path: '/scanner/manual',
      builder: (context, state) => const ManualInputPage(), // Updated
    ),
    GoRoute(
      path: '/scanner/item',
      builder: (context, state) => const ItemScannerPage(), // New page
    ),
    // Add route for history details if needed later
  ],
);
