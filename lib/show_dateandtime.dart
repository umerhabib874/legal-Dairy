import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class DateTimeContainer extends StatefulWidget {
  const DateTimeContainer({super.key});

  @override
  State<DateTimeContainer> createState() => _DateTimeContainerState();
}

class _DateTimeContainerState extends State<DateTimeContainer> with SingleTickerProviderStateMixin {
  late Timer _timer;
  DateTime _currentTime = DateTime.now();

  // Changed to nullable to prevent LateInitializationError during first frame
  AnimationController? _animationController;

  @override
  void initState() {
    super.initState();

    // Initialize the controller
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);

    // Update the time every second
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _currentTime = DateTime.now();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _animationController?.dispose(); // Use null-aware dispose
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
        builder: (context, constraints) {
          // We calculate a scale factor based on the available width
          // to ensure text never overflows even on tiny screens.
          double maxWidth = constraints.maxWidth;

          return Container(
            width: double.infinity,
            height: double.infinity,
            padding: const EdgeInsets.all(8), // Reduced padding for better fit
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.shade800),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: FittedBox( // Scales content to fit the container without overflowing
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_animationController != null)
                        FadeTransition(
                          opacity: _animationController!,
                          child: Container(
                            height: 6,
                            width: 6,
                            decoration: const BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      else
                        const SizedBox(width: 6, height: 6),

                      const SizedBox(width: 6),

                      Text(
                        DateFormat('hh:mm').format(_currentTime),
                        style: GoogleFonts.inter(
                          // Uses slightly dynamic sizing but FittedBox handles the heavy lifting
                            fontSize: maxWidth < 150 ? 20 : 25,
                            fontWeight: FontWeight.w900,
                            color: Colors.black87
                        ),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        DateFormat('a').format(_currentTime),
                        style: GoogleFonts.inter(
                            fontSize: maxWidth < 150 ? 12 : 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(4)
                    ),
                    child: Text(
                      DateFormat('EEE, d MMM').format(_currentTime),
                      style: GoogleFonts.inter(
                          fontSize: maxWidth < 150 ? 12 : 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.black54
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
    );
  }
}