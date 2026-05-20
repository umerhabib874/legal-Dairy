import 'package:flutter/material.dart';

class InfoCardWrapper extends StatelessWidget {
  final Widget child;

  const InfoCardWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;

    return Container(
      height: h * 0.15,
      decoration: BoxDecoration(
        color: Colors.white70,
        borderRadius: BorderRadius.circular(w * 0.04),
        boxShadow: const [
          BoxShadow(color: Colors.green, blurRadius: 10, offset: Offset(0, 4))
        ],
      ),
      child: child,
    );
  }
}
