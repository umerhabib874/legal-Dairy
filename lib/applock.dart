import 'dart:ui'; // CRITICAL: This allows the ImageFilter for blurring
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class AppLockWrapper extends StatefulWidget {
  final Widget child;
  const AppLockWrapper({super.key, required this.child});

  @override
  State<AppLockWrapper> createState() => _AppLockWrapperState();
}

class _AppLockWrapperState extends State<AppLockWrapper> with WidgetsBindingObserver {
  final LocalAuthentication auth = LocalAuthentication();
  bool _isAuthenticating = false;
  late bool _isAuthenticated = kIsWeb;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _authenticate();
      });
    }

  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 3. Skip all lifecycle lock logic if on Web
    if (kIsWeb) return;

    if (state == AppLifecycleState.resumed) {
      if (!_isAuthenticated && !_isAuthenticating) {
        _authenticate();
      }
    } else if (state == AppLifecycleState.paused) {
      if (!_isAuthenticating) {
        setState(() => _isAuthenticated = false);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _authenticate() async {

    if (_isAuthenticating) return;



    setState(() => _isAuthenticating = true);



    try {

      final bool didAuthenticate = await auth.authenticate(

        localizedReason: 'Please authenticate to access cases',

        authMessages: const [

          AndroidAuthMessages(

            signInTitle: 'Security Required',

            cancelButton: 'Cancel',

          ),

        ],

      );



      if (mounted) {

        setState(() {

          _isAuthenticated = didAuthenticate;

          _isAuthenticating = false;

        });



        // ADD THIS: If it failed, vibrate the phone

        if (!didAuthenticate) {

          HapticFeedback.vibrate(); // Standard vibration

          // Or use HapticFeedback.heavyImpact(); for a sharper feel

        }

      }

    } catch (e) {

      debugPrint("Auth Error: $e");

      // Vibrate on error too

      HapticFeedback.vibrate();



      if (mounted) {

        setState(() {

          _isAuthenticating = false;

          _isAuthenticated = false;

        });

      }

    }

  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. THE CONTENT: This renders your actual app screen behind everything
          widget.child,

          // 2. THE BLUR LAYER: Only shows if user is not authenticated
          if (!_isAuthenticated)
            Positioned.fill(
              child: BackdropFilter(
                // This creates the actual blur effect
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  // Darken or lighten the background slightly to make text readable
                  color: Colors.white.withOpacity(0.3),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Replace your Image.asset with this:
                        TweenAnimationBuilder(
                          tween: Tween<double>(begin: 0.95, end: 1.05),
                          duration: const Duration(seconds: 2),
                          curve: Curves.easeInOut,
                          onEnd: () {}, // Optional: logic for when animation ends
                          builder: (context, double scale, child) {
                            return Transform.scale(
                              scale: scale,
                              child: child,
                            );
                          },
                          // This is the static part that gets clipped
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(90), // Half of width for a perfect circle
                            child: Image.asset(
                              'assets/logo.png',
                              width: 180,
                              height: 180, // Set height to ensure it's a square/circle
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        Text(
                          "App Locked",
                          style: GoogleFonts.poppins(
                              color: Colors.green.shade900,
                              fontSize: 26,
                              fontWeight: FontWeight.bold
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          "Authentication required to proceed",
                          style: GoogleFonts.poppins(
                              color: Colors.black87,
                              fontWeight: FontWeight.w500
                          ),
                        ),
                        const SizedBox(height: 60),

                        _isAuthenticating
                            ? const CircularProgressIndicator(color: Colors.green)
                            : ElevatedButton.icon(
                          onPressed: _authenticate,
                          icon: const Icon(Icons.lock_open),
                          label: const Text("Unlock Now"),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade900,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}