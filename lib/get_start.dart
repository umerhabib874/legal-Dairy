import 'package:dailydiaryfirebase/login.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class GetStartedPage extends StatefulWidget {
  const GetStartedPage({super.key});

  @override
  State<GetStartedPage> createState() => _GetStartedPageState();
}

class _GetStartedPageState extends State<GetStartedPage>
    with TickerProviderStateMixin {

  // Controllers are initialized in initState
  late AnimationController _introController;
  late AnimationController _floatingController;

  // Animations are nullable to avoid Late Initialization Errors
  Animation<double>? _fadeAnimation;
  Animation<Offset>? _slideAnimation;
  Animation<double>? _floatAnimation;

  @override
  void initState() {
    super.initState();

    // 1. Initialize Controllers
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _floatingController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    // 2. Map Animations to Controllers
    _fadeAnimation = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.4, 1.0, curve: Curves.easeOutCubic),
    ));

    _floatAnimation = Tween<double>(begin: 0.0, end: -20.0).animate(
      CurvedAnimation(parent: _floatingController, curve: Curves.easeInOut),
    );

    // 3. Start Animations
    _introController.forward();
    _floatingController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _introController.dispose();
    _floatingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Stack(
        children: [
          // Background Styling
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Colors.green.shade50],
              ),
            ),
          ),

          // Decorative Elements
          Positioned(
            top: -50,
            right: -50,
            child: _buildCircle(200, Colors.green.withOpacity(0.05)),
          ),
          Positioned(
            bottom: -30,
            left: -30,
            child: _buildCircle(150, Colors.green.withOpacity(0.08)),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: size.width * 0.08),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [

                          // --- LOGO SECTION WITH NULL-SAFE ANIMATION ---
                          if (_fadeAnimation != null)
                            FadeTransition(
                              opacity: _fadeAnimation!,
                              child: AnimatedBuilder(
                                animation: _floatingController,
                                builder: (context, child) {
                                  // Fallback to 0.0 if animation isn't fully ready
                                  final offset = _floatAnimation?.value ?? 0.0;
                                  return Transform.translate(
                                    offset: Offset(0, offset),
                                    child: child,
                                  );
                                },
                                child:Container(
                                  height: constraints.maxHeight * 0.30,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.green.shade800),
                                    shape: BoxShape.circle,
                                    // Ensure no 'color' property is set here if you want it see-through
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.green.withOpacity(0.5),
                                        blurRadius: 100,
                                        spreadRadius: 10,
                                      )
                                    ],
                                  ),
                                  child: ClipOval(
                                    child: Transform.scale(
                                      scale: 1.1, // 1.0 is normal size, 1.5 is 50% zoomed in
                                      child: Image.asset(
                                        'assets/blogo.jpeg',
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                )
                              ),
                            ),

                          // --- TEXT SECTION ---
                          if (_slideAnimation != null)
                            SlideTransition(
                              position: _slideAnimation!,
                              child: Column(
                                children: [
                                  Text(
                                    "WELCOME",
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: constraints.maxWidth * 0.12,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.green.shade900,
                                      letterSpacing: 4.0,
                                    ),
                                  ),
                                  const SizedBox(height: 15),
                                  Text(
                                    "Justice within Reach\nLaw Agency Management",
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      color: Colors.green.shade700,
                                      fontSize: constraints.maxWidth * 0.045,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // --- BUTTON SECTION ---
                          _buildAnimatedButton(),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }

  Widget _buildAnimatedButton() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.elasticOut,
      builder: (context, value, child) {
        return Transform.scale(
          scale: value,
          child: Container(
            width: double.infinity,
            height: 60,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.green.shade900.withOpacity(0.2),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  PageRouteBuilder(
                    transitionDuration: const Duration(milliseconds: 800),
                    pageBuilder: (context, animation, secondaryAnimation) => const LoginPage(),
                    transitionsBuilder: (context, animation, secondaryAnimation, child) {
                      return FadeTransition(opacity: animation, child: child);
                    },
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade800,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "GET STARTED",
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 18),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}