import 'dart:convert' as convert;
import 'dart:io';
import 'dart:typed_data'; // Standard import for Uint8List
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/ownerdb.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class UserInfoSection extends StatefulWidget {
  const UserInfoSection({super.key});

  @override
  State<UserInfoSection> createState() => _UserInfoSectionState();
}

class _UserInfoSectionState extends State<UserInfoSection> {
  Map<String, dynamic>? currentOwner;
  bool isLoading = true;
  String? _logoUrl;

  // FIX: Use Uint8List as the return type, not Object
  Uint8List _getImageBytes(String base64String) {
    try {
      String cleanedString = base64String.contains(',')
          ? base64String.split(',').last
          : base64String;

      return convert.base64Decode(cleanedString.trim());
    } catch (e) {
      debugPrint("Decode Error: $e");
      return Uint8List(0); // Returns empty list which triggers errorBuilder
    }
  }

  @override
  void initState() {
    super.initState();
    loadCurrentOwner();
  }

  void _showFullImage(BuildContext context, String base64String) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: Image.memory(
                _getImageBytes(base64String),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Text("Invalid Image Data", style: TextStyle(color: Colors.white)),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> loadCurrentOwner() async {
    if (!mounted) return;
    final owner = await OwnerDB.fetchCurrentOwner();
    if (mounted) {
      setState(() {
        currentOwner = owner != null ? Map<String, dynamic>.from(owner) : null;
        _logoUrl = currentOwner?['logoUrl'];
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const Center(child: CircularProgressIndicator(strokeWidth: 2));

    return Container(
      width: double.infinity,
      // REMOVED: height: double.infinity (This causes most crashes in lists/columns)
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade800),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
      ),
      child: IntrinsicHeight( // This ensures the Row is only as tall as the largest child
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // --- RESPONSIVE LOGO ---
            GestureDetector(
              onTap: () {
                if (_logoUrl != null && _logoUrl!.isNotEmpty) {
                  _showFullImage(context, _logoUrl!);
                }
              },
              child: CircleAvatar(
                // Use a relative radius so it's not too big on small phones
                radius: MediaQuery.of(context).size.width * 0.08 > 45 ? 45 : MediaQuery.of(context).size.width * 0.08,
                backgroundColor: Colors.white,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(50), // Circular clip
                  child: (_logoUrl != null && _logoUrl!.isNotEmpty)
                      ? Image.memory(
                    _getImageBytes(_logoUrl!),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        Image.asset('assets/logo.png', fit: BoxFit.cover),
                  )
                      : Image.asset('assets/logo.png', fit: BoxFit.cover),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // --- DYNAMIC TEXT SECTION ---
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min, // Hug the content vertically
                children: [
                  Text(
                    (currentOwner?['designation'] ?? 'Agency').toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: (MediaQuery.of(context).size.width * 0.025).clamp(10.0, 14.0),
                      fontWeight: FontWeight.w700,
                      color: Colors.green.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // THE AUTO-SCALING SECTION
                  Flexible( // Use Flexible instead of a fixed-height SizedBox
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child:Text(
                        // Capitalizes the first letter and handles null/empty strings
                        (currentOwner?['name'] != null && currentOwner!['name'].isNotEmpty)
                            ? currentOwner!['name'][0].toUpperCase() + currentOwner!['name'].substring(1)
                            : 'User',
                        maxLines: 2,
                        textAlign: TextAlign.left,
                        style: GoogleFonts.inter(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: Colors.black87,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}