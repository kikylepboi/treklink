import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/socket_service.dart';
import 'services/tracking_service.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TrekLinkApp());
}

class TrekLinkApp extends StatelessWidget {
  const TrekLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>(create: (_) => ApiClient()),
        ChangeNotifierProvider<SocketService>(create: (_) => SocketService()),
        ChangeNotifierProvider<TrackingService>(create: (_) => TrackingService()),
        ChangeNotifierProxyProvider2<ApiClient, SocketService, AuthService>(
          create: (ctx) => AuthService(ctx.read<ApiClient>(), ctx.read<SocketService>())..restore(),
          update: (_, __, ___, auth) => auth!,
        ),
      ],
      child: MaterialApp(
        title: 'TrekLink',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const _Root(),
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();

    // Selama token lama diperiksa, tampilkan layar netral agar layar masuk
    // tidak berkedip sesaat untuk pengguna yang sebenarnya sudah login.
    if (auth.isRestoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return auth.isLoggedIn ? const HomeShell() : const AuthScreen();
  }
}
