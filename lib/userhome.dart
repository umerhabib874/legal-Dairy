import 'dart:io';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/usercases.dart';
import 'package:dailydiaryfirebase/userhome.dart';
import 'package:dailydiaryfirebase/usertask.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert' as convert; // ADD THIS
import 'dart:typed_data';

import 'app_side_drawer.dart';
import 'app_state_handler.dart';
import 'ownerdb.dart';

class Userhome extends StatefulWidget {
  const Userhome({super.key});

  @override
  State<Userhome> createState() => _UserhomeState();


}

class _UserhomeState extends State<Userhome> {
  String? ownerId;
  String? currentUserName;
  bool isInitialized = false;

  String? _profileImagePath;

  String? _ownerLogoUrl;
  // Helper to handle the Base64 data safely
  Uint8List _getImageBytes(String base64String) {
    try {
      String cleanedString = base64String.contains(',')
          ? base64String.split(',').last
          : base64String;
      return convert.base64Decode(cleanedString.trim());
    } catch (e) {
      return Uint8List(0);
    }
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
                _getImageBytes(base64String), // Must use Image.memory for Base64
                fit: BoxFit.contain,
                errorBuilder: (context, e, s) => const Center(
                  child: Text("Error loading image", style: TextStyle(color: Colors.white)),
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
  Future<void> _loadOwnerLogo() async {
    try {
      // Priority 1: Get from OwnerDB memory
      String? oId = OwnerDB.currentOwner?['docId'];

      // Priority 2: Fallback to FirebaseAuth + Firestore (Sub-collection logic)
      if (oId == null) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          // If employee is in owners -> {id} -> employees -> {uid}
          // You might need to fetch the employee doc first to find the parent ID
          // For now, let's assume we use the provided oId logic.
        }
      }

      if (oId != null && oId.isNotEmpty) {
        final ownerDoc = await FirebaseFirestore.instance
            .collection('owners')
            .doc(oId)
            .get();

        if (ownerDoc.exists && mounted) {
          setState(() {
            _ownerLogoUrl = ownerDoc.data()?['logoUrl'];
            ownerId = oId;
          });
        }
      }
    } catch (e) {
      debugPrint("Error loading owner logo: $e");
    }
  }





  @override
  void initState() {
    super.initState();
    _initializeSession(); // Set IDs first
    _loadOwnerLogo();
    _saveCurrentLocation();
  }
  void _saveCurrentLocation() async {
    await AppMemory.saveLastPage("Userhome"); // Change string per screen
    debugPrint("STICKY SAVE: Userhome");
  }
  void _initializeSession() async {
    // Try to get from memory first
    String? oId = OwnerDB.currentOwner?['docId'] ?? OwnerDB.currentEmployee?['ownerId'];

    // BACKUP: If memory is gone, get current user UID and fetch
    if (oId == null) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // You may want to call your SplashScreen logic here to re-populate OwnerDB
        debugPrint("DEBUG: Session lost, need to re-fetch from Firestore");
      }
    }

    setState(() {
      ownerId = oId;
      currentUserName = (OwnerDB.currentEmployee?['name'] ?? OwnerDB.currentOwner?['name'] ?? "User").toString().trim();
      isInitialized = true;
    });
  }
  // void _initializeSession() {
  //   // Mirroring your logic: Pull IDs and Names from OwnerDB
  //   final String? oId = OwnerDB.currentOwner?['docId'];
  //   final String? empName = OwnerDB.currentEmployee?['name'];
  //   final String? ownerName = OwnerDB.currentOwner?['name'];
  //
  //   setState(() {
  //     ownerId = oId;
  //     currentUserName = (empName ?? ownerName ?? "User").toString().trim();
  //     isInitialized = true;
  //   });
  // }
  @override
  Widget build(BuildContext context) {
    if (!isInitialized || ownerId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FD),
      drawer: AppSideDrawer(
        role: OwnerDB.currentEmployee != null ? "Associate" : "Owner",
        currentPage: "Home",
      ),
      appBar: AppBar(
        title: Text("MY WORKSPACE", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Colors.green.shade900,
      ),
      body: Stack(
        children: [
          _buildBackgroundDecor(),
          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildTopBar(),
                _buildHeaderInfo(),
                _buildCaseSummarySection(),
                _buildTaskSummarySection(),
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
          ),

        ],
      ),
    );

  }
  Widget _buildBackgroundDecor() {
    return Positioned(
      top: -80,
      right: -50,
      child: Container(
        width: 350,
        height: 350,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [Colors.green.shade800.withOpacity(0.15), Colors.transparent],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return SliverPadding(
      padding: const EdgeInsets.all(24),
      sliver: SliverToBoxAdapter(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center, // Keeps image aligned with text
          children: [
            // --- WRAP TEXT IN EXPANDED ---
            Expanded(
              child: FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance.collection('owners').doc(ownerId).get(),
                builder: (context, snapshot) {
                  String firmName = snapshot.data?.get('firmName') ?? 'Workspace';
                  return Text(
                    firmName.toUpperCase(),
                    // maxLines set to 2 allows wrapping
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis, // Adds "..." if it exceeds 2 lines
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade900,
                    ),
                  );
                },
              ),
            ),

            const SizedBox(width: 16), // Gives a little gap so text doesn't touch the logo

            // --- CLICKABLE AVATAR (Position stays fixed) ---
            GestureDetector(
              onTap: () {
                if (_ownerLogoUrl != null && _ownerLogoUrl!.isNotEmpty) {
                  _showFullImage(context, _ownerLogoUrl!);
                }
              },
              child: CircleAvatar(
                radius: 30,
                backgroundColor: Colors.white,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: (_ownerLogoUrl != null && _ownerLogoUrl!.length > 50)
                      ? Image.memory(
                    _getImageBytes(_ownerLogoUrl!),
                    fit: BoxFit.cover,
                    width: 60,
                    height: 60,
                    errorBuilder: (context, error, stackTrace) =>
                        Image.asset('assets/logo.png', fit: BoxFit.cover),
                  )
                      : Image.asset('assets/logo.png', fit: BoxFit.cover),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      setState(() {
        _profileImagePath = image.path;
      });
      // TODO: Upload image.path to your Database/Firebase here
    }
  }
  Widget _buildHeaderInfo() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Welcome back,", style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[600])),
            Text(currentUserName!.toUpperCase(), style: GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }



  Widget _buildTaskSummarySection() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('owners')
          .doc(ownerId)
          .collection('employeetask')
          .where('assignedTo', isEqualTo: currentUserName)
      // 1. Sort by date (Change 'dueDate' to your actual field name if different)
          .orderBy('dueDate', descending: true)
      // 2. Limit to only 4 documents
          .limit(4)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          // If you see an error about an "Index", check your console for the link
          print("Firestore Error: ${snapshot.error}");
          return const SliverToBoxAdapter(child: SizedBox());
        }

        if (!snapshot.hasData) return const SliverToBoxAdapter(child: SizedBox());

        final tasks = snapshot.data!.docs;

        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 30, 24, 15),
                child: Text("Recent Tasks",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              tasks.isEmpty
                  ? _buildNoTasksPlaceholder()
                  : SizedBox(
                height: 180,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: 24),
                  itemCount: tasks.length,
                  itemBuilder: (context, index) {
                    var doc = tasks[index];
                    var data = doc.data() as Map<String, dynamic>;

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const UserTaskScreen(),
                          ),
                        );
                      },
                      child: Hero(
                        tag: doc.id, // Good for smooth transitions!
                        child: _buildSummaryCard(data, index),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
  Widget _buildNoTasksPlaceholder() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: const Text("All clear! No tasks assigned to you right now."),
      ),
    );
  }
  Widget _buildSummaryCard(Map<String, dynamic> data, int index) {
    double prog = (data['progress'] ?? 0.0).toDouble();

    // DIFFERENT PALETTE: Using Lime/Sage greens to distinguish from Case cards
    List<Color> taskColors = [
      const Color(0xFFF7FEE7), // Lime Tint
      const Color(0xFFECFCCB), // Soft Sage
      const Color(0xFFF5F5F5), // Neutral Off-white (to break it up)
    ];

    // Using a slightly different accent green for Tasks (Olive/Lime based)
    const Color taskAccent = Color(0xFF3F6212);

    return Container(
      width: 280,
      margin: const EdgeInsets.only(right: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: taskColors[index % taskColors.length],
        borderRadius: BorderRadius.circular(24),
        // Adding a dashed-style border effect or a solid thin line
        border: Border.all(color: taskAccent.withOpacity(0.15), width: 1.5),
        boxShadow: [
          BoxShadow(
              color: taskAccent.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 4)
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                  data['dueDate'] ?? "No Date",
                  style: TextStyle(color: taskAccent.withOpacity(0.6), fontSize: 10, fontWeight: FontWeight.bold)
              ),
              const Icon(Icons.assignment_outlined, size: 14, color: Color(0xFF65A30D)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
              data['title'] ?? "Task",
              style: const TextStyle(color: taskAccent, fontSize: 17, fontWeight: FontWeight.bold),
              maxLines: 2,
              overflow: TextOverflow.ellipsis
          ),
          const Spacer(),
          Text(
              "${(prog * 100).toInt()}% Complete",
              style: const TextStyle(color: taskAccent, fontSize: 11, fontWeight: FontWeight.w600)
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: prog,
              backgroundColor: taskAccent.withOpacity(0.1),
              // Using a "Lime Green" for the bar to separate it from the "Emerald" case bar
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF84CC16)),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildCaseSummarySection() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('owners')
          .doc(ownerId)
          .collection('tasks')
          .where('assignedEmployeeNames', arrayContains: currentUserName)
          .where('status', isNotEqualTo: 'Complete')
          .orderBy('status') // ⭐ REQUIRED
          .orderBy('entryDate', descending: true)
          .limit(4)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          // If you get an error here, check the console for a link to create a Firestore Index
          print("Firestore Error: ${snapshot.error}");
          return const SliverToBoxAdapter(child: SizedBox());
        }

        if (!snapshot.hasData) return const SliverToBoxAdapter(child: LinearProgressIndicator());

        final cases = snapshot.data!.docs;

        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 15),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Recent Cases",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),

                  ],
                ),
              ),
              cases.isEmpty
                  ? _buildNoCasesPlaceholder()
                  : SizedBox(
                height: 190,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: 24),
                  itemCount: cases.length,
                  itemBuilder: (context, index) {
                    var doc = cases[index];
                    var data = doc.data() as Map<String, dynamic>;

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const UserCaseScreen()),
                        );
                      },
                      child: Hero(
                        tag: doc.id,
                        child: _buildCaseCard(data, index),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCaseCard(Map<String, dynamic> data, int index) {
    // Light, professional greens: Mint, Sage, Honeydew, and Pale Tea
    List<Color> cardColors = [
      const Color(0xFFDCFCE7), // Light Mint
      const Color(0xFFF0FDF4), // Soft Honeydew
      const Color(0xFFECFCCB), // Pale Lime-Sage
      const Color(0xFFD1FAE5), // Light Emerald
    ];

    // Darker shades for text to maintain contrast
    Color primaryText = const Color(0xFF166534);

    return Container(
      width: 280,
      margin: const EdgeInsets.only(right: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColors[index % cardColors.length],
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: primaryText.withOpacity(0.1), width: 1), // Subtle border
        boxShadow: [
          BoxShadow(
              color: Colors.green.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 8)
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                  "NO: ${data['caseNo'] ?? 'N/A'}",
                  style: TextStyle(color: primaryText.withOpacity(0.6), fontSize: 11, fontWeight: FontWeight.bold)
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: primaryText.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8)
                ),
                child: Text(
                    data['caseType'] ?? 'Case',
                    style: TextStyle(color: primaryText, fontSize: 10, fontWeight: FontWeight.bold)
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            data['title']?.toString().toUpperCase() ?? "UNTITLED CASE",
            style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            "Court: ${data['courtName'] ?? 'Not Specified'}",
            style: TextStyle(color: primaryText.withOpacity(0.7), fontSize: 12),
          ),
          const Spacer(),
          Row(
            children: [
              Icon(Icons.calendar_today_outlined, color: primaryText, size: 14),
              const SizedBox(width: 8),
              Text(
                "Next: ${data['nextDate'] ?? 'TBD'}",
                style: TextStyle(color: primaryText, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNoCasesPlaceholder() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text("No active legal cases assigned.", style: TextStyle(color: Colors.grey.shade500)),
    );
  }


}