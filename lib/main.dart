import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

// --- YOUR IMPORTS (Check these paths!) ---
import 'services/auth_service.dart';
import 'features/auth/login_screen.dart';          // Ensure this path is correct
import 'features/dashboard/dashboard_screen.dart'; // Ensure this path is correct

void main() {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Your exact Color Palette
    const lightBg = Color(0xFFF6F4F0);
    const darkBg = Color(0xFF272727);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'University App',
      themeMode: ThemeMode.system,

      // Light Theme
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: lightBg,
        cardColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4b68ff)),
        textTheme: const TextTheme(bodyMedium: TextStyle(color: Color(0xFF272727))),
        useMaterial3: true,
      ),

      // Dark Theme
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: darkBg,
        cardColor: const Color(0xFF333333),
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF4b68ff),
            brightness: Brightness.dark
        ),
        textTheme: const TextTheme(bodyMedium: TextStyle(color: Color(0xFFF6F4F0))),
        useMaterial3: true,
      ),

      home: const AuthCheck(),
    );
  }
}

// --- Navigation Logic ---
class AuthCheck extends StatefulWidget {
  const AuthCheck({super.key});
  @override
  State<AuthCheck> createState() => _AuthCheckState();
}

class _AuthCheckState extends State<AuthCheck> {
  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  void _checkStatus() async {
    final auth = AuthService();

    // Check if user has cookies
    String? cookies = await auth.getCookies();

    // Remove the native splash screen now that we are ready
    FlutterNativeSplash.remove();

    if (mounted) {
      if (cookies != null && cookies.isNotEmpty) {
        // Logged in -> Go to Dashboard
        Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const DashboardScreen())
        );
      } else {
        // Not logged in -> Go to Login
        // Fixed the typo here (removed the 'S')
        Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen())
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show a loading spinner while we check the login status
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}