import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'applock.dart';

class SplashScreen extends StatefulWidget {
  final Future<Widget> destinationFuture;

  const SplashScreen({super.key, required this.destinationFuture});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}
class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _mainController;
  late AnimationController _pulseController;

  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _titleSlideAnimation;
  late Animation<Offset> _subtitleSlideAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    _mainController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _scaleAnimation = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.0, 0.5, curve: Curves.elasticOut),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.3, 0.8, curve: Curves.easeIn),
    );

    // FIX: Changed 'outBack' to 'Curves.easeOutBack'
    _titleSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.5, 0.8, curve: Curves.easeOutBack),
      ),
    );

    // FIX: Changed 'outBack' to 'Curves.easeOutBack'
    _subtitleSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(0.7, 1.0, curve: Curves.easeOutBack),
      ),
    );

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _mainController.forward();
    _animateAndNavigate();
  }

  void _animateAndNavigate() async {
    Widget nextScreen = await widget.destinationFuture;
    await Future.delayed(const Duration(milliseconds: 4000));

    if (mounted) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 1000),
          pageBuilder: (context, anim, sec) => AppLockWrapper(child: nextScreen),
          transitionsBuilder: (context, anim, sec, child) {
            return FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 1.1, end: 1.0).animate(anim),
                child: child,
              ),
            );
          },
        ),
      );
    }
  }

  @override
  void dispose() {
    _mainController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned(
            top: -50,
            right: -50,
            child: _buildBackgroundCircle(200, Colors.green.withOpacity(0.05)),
          ),
          Positioned(
            bottom: -80,
            left: -30,
            child: _buildBackgroundCircle(250, Colors.green.withOpacity(0.03)),
          ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.green.shade50.withOpacity(0.5)],
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ScaleTransition(
                  scale: _scaleAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _pulseAnimation,
                      child: // Inside your build method, replace the logo Container with this:
                      Container(
                        padding: const EdgeInsets.all(8), // Space for the outer ring
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.amber.shade700.withOpacity(0.2), width: 1),
                        ),
                        child:Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            // Outer "Gold Ring"
                            border: Border.all(color: Colors.amber.shade700.withOpacity(0.4), width: 1.5),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(25),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              // Change from White to Deep Green for a professional look
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  const Color(0xFF1B5E20), // Deep Green
                                  const Color(0xFF0D3311), // Darker Green
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.3),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                                // Gold Glow
                                BoxShadow(
                                  color: Colors.amber.shade700.withOpacity(0.2),
                                  blurRadius: 40,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/aplogo.png',
                                width: 130,
                                height: 130,
                                fit: BoxFit.contain,
                                // Make the logo "Gold" if it has a transparent background
                                color: Colors.amber.shade200,
                                colorBlendMode: BlendMode.modulate,
                                errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.gavel_rounded, size: 70, color: Color(0xFFFFD700)), // Gold Gavel
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 60),
                SlideTransition(
                  position: _titleSlideAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Text(
                      "LEGAL DIARY",
                      style: GoogleFonts.poppins(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 6,
                        color: Colors.green.shade900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SlideTransition(
                  position: _subtitleSlideAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Column(
                      children: [
                        Container(
                          height: 3,
                          width: 40,
                          decoration: BoxDecoration(
                            color: Colors.green.shade300,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        const SizedBox(height: 15),
                        Text(
                          "LEGAL MANAGEMENT SYSTEM",
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w600,
                            color: Colors.black45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 80),
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: SizedBox(
                    width: 180,
                    child: LinearProgressIndicator(
                      backgroundColor: Colors.green.withOpacity(0.1),
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.green.shade600),
                      minHeight: 2,
                    ),
                  ),
                ),
              ],

            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}