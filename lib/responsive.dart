import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ResponsiveWebShell extends StatelessWidget {
  final Widget child;
  const ResponsiveWebShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // If on Phone, just show the page as it is (Normal)
        if (constraints.maxWidth < 800) {
          return child;
        }

        // If on Web, show the Shell with the Background Branding
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0A2E1A),
                  Color(0xFF1A1A1A),
                  Color(0xFF051C0F),
                ],
              ),
            ),
            child: Stack(
              children: [
                // 1. THE PERMANENT BACKGROUND BRANDING (WEB ONLY)
                // This stays fixed in the corner behind the app
                Positioned(
                  bottom: 30,
                  right: 40,
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            "LEGAL DAIRY",
                            style: GoogleFonts.poppins(
                              color: const Color(0xFFFFD700),
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            "Powered By CODESPARK",
                            style: GoogleFonts.poppins(
                              color: Colors.white38,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 15),
                      ClipOval(
                        child: Image.asset(
                          'assets/blogo.jpeg',
                          height: 50,
                          width: 50,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.gavel, color: Color(0xFFFFD700)),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. MAIN APP WINDOW
                Center(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.5),
                          blurRadius: 50,
                          offset: const Offset(0, 20),
                        )
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 850,
                        maxHeight: 850,
                      ),
                      // We wrap the child in a Theme to force transparency on Web
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          scaffoldBackgroundColor: Colors.white.withOpacity(0.95),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}