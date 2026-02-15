import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import '../../services/auth_service.dart';
import '../../utils/constants/sizes.dart';
import '../dashboard/dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool rememberMe = true;
  bool isPasswordVisible = false;
  bool isLoading = false;
  final AuthService _authService = AuthService();
  List<Map<String, String>> _savedAccounts = [];

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  void _loadAccounts() async {
    final accounts = await _authService.getSavedAccounts();
    setState(() {
      _savedAccounts = accounts;
      if (accounts.isNotEmpty) {
        emailController.text = accounts[0]['username']!;
        passwordController.text = accounts[0]['password']!;
      }
    });
  }

  void _quickLogin(String username, String password) {
    emailController.text = username;
    passwordController.text = password;
    _performLogin();
  }

  void _performLogin() async {
    setState(() => isLoading = true);

    String? error = await _authService.login(
      emailController.text.trim(),
      passwordController.text.trim(),
      rememberMe,
    );

    if (error == null) {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const DashboardScreen()),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: Colors.red),
        );
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = MediaQuery.of(context).platformBrightness == Brightness.dark;
    final Color bgColor = dark ? const Color(0xFF272727) : const Color(0xFFF6F4F0);
    final Color textColor = dark ? Colors.white : Colors.black;
    final Color primaryColor = const Color(0xFF4b68ff);

    return Scaffold(
      backgroundColor: bgColor,
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.only(
            top: TSizes.appBarHeight,
            left: TSizes.defaultSpace,
            right: TSizes.defaultSpace,
            bottom: TSizes.defaultSpace,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              /// -- Header
              Image.asset(
                dark ? "assets/logos/dark_splash.png" : "assets/logos/Light_splash.png",
                height: 80,
              ),
              const SizedBox(height: TSizes.spaceBtwSections),

              Text("Welcome back,", style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: textColor)),
              const SizedBox(height: 8.0),

              /// -- Quick Login Section --
              if (_savedAccounts.isNotEmpty) ...[
                const SizedBox(height: TSizes.spaceBtwItems),
                Text("Saved Accounts", style: TextStyle(color: textColor.withOpacity(0.5), fontSize: 12)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _savedAccounts.length,
                    itemBuilder: (context, index) {
                      final acc = _savedAccounts[index];
                      return GestureDetector(
                        onTap: () => _quickLogin(acc['username']!, acc['password']!),
                        onLongPress: () async {
                          await _authService.removeAccount(acc['username']!);
                          _loadAccounts();
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(right: 15),
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: primaryColor.withOpacity(0.1),
                                child: Text(acc['username']![0].toUpperCase(),
                                    style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(height: 4),
                              Text(acc['username']!.split('@')[0],
                                  style: TextStyle(color: textColor, fontSize: 10)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],

              const SizedBox(height: TSizes.spaceBtwSections),

              /// -- Form Fields
              Form(
                child: Column(
                  children: [
                    TextFormField(
                      controller: emailController,
                      style: TextStyle(color: textColor),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Iconsax.direct_right),
                        labelText: "Username",
                        labelStyle: TextStyle(color: textColor.withOpacity(0.6)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: TSizes.spaceBtwInputFields),
                    TextFormField(
                      controller: passwordController,
                      obscureText: !isPasswordVisible,
                      style: TextStyle(color: textColor),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Iconsax.password_check),
                        labelText: "Password",
                        labelStyle: TextStyle(color: textColor.withOpacity(0.6)),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => isPasswordVisible = !isPasswordVisible),
                          icon: Icon(isPasswordVisible ? Iconsax.eye : Iconsax.eye_slash),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: TSizes.spaceBtwInputFields / 2),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Checkbox(
                              value: rememberMe,
                              activeColor: primaryColor,
                              onChanged: (value) => setState(() => rememberMe = value!),
                            ),
                            Text("Remember Me", style: TextStyle(color: textColor)),
                          ],
                        ),
                        TextButton(onPressed: () {}, child: const Text("Forget Password?")),
                      ],
                    ),
                    const SizedBox(height: TSizes.spaceBtwSections),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isLoading ? null : _performLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: isLoading
                            ? const CircularProgressIndicator(color: Colors.white)
                            : const Text("Sign In", style: TextStyle(color: Colors.white, fontSize: 16)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}