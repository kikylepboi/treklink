import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/socket_service.dart';
import 'admin_screen.dart';
import 'chat_list_screen.dart';
import 'feed_screen.dart';
import 'profile_screen.dart';
import 'tracking_screen.dart';

/// Kerangka navigasi utama. Admin mendapat tab Kelola menggantikan Lacak,
/// karena akun admin tidak dimaksudkan untuk merekam aktivitas.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  int _unread = 0;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = context.read<SocketService>().notifications.listen((_) {
      if (mounted) setState(() => _unread++);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  List<String> _keysFor(bool isAdmin) =>
      ['feed', isAdmin ? 'admin' : 'track', 'chat', 'profile'];

  void _goTo(int i) => setState(() {
        _index = i;
        // Membuka tab chat menandai semua notifikasi sudah dilihat.
        if (_keysFor(context.read<AuthService>().user!.isAdmin)[i] == 'chat') {
          _unread = 0;
        }
      });

  List<(String, Widget, NavigationDestination)> _pagesFor(bool isAdmin) => [
        (
          'feed',
          FeedScreen(onStartTracking: () => _goTo(1)),
          const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda'),
        ),
        if (isAdmin)
          (
            'admin',
            const AdminScreen(),
            const NavigationDestination(
                icon: Icon(Icons.shield_outlined),
                selectedIcon: Icon(Icons.shield),
                label: 'Kelola'),
          )
        else
          (
            'track',
            const TrackingScreen(),
            const NavigationDestination(
                icon: Icon(Icons.my_location_outlined),
                selectedIcon: Icon(Icons.my_location),
                label: 'Lacak'),
          ),
        (
          'chat',
          const ChatListScreen(),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _unread > 0,
              label: Text('$_unread'),
              child: const Icon(Icons.chat_bubble_outline),
            ),
            selectedIcon: const Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
        ),
        (
          'profile',
          const ProfileScreen(),
          const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil'),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthService>().user!.isAdmin;
    final pages = _pagesFor(isAdmin);
    final safeIndex = _index.clamp(0, pages.length - 1);

    return Scaffold(
      body: IndexedStack(
        index: safeIndex,
        children: [for (final p in pages) p.$2],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: _goTo,
        destinations: [for (final p in pages) p.$3],
      ),
    );
  }
}
