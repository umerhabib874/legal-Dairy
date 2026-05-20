import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/case.dart';
import 'package:dailydiaryfirebase/disposedoff.dart';
import 'package:dailydiaryfirebase/login.dart';
import 'package:dailydiaryfirebase/usercases.dart';
import 'package:dailydiaryfirebase/userhome.dart';
import 'package:dailydiaryfirebase/usertask.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Added for sign out
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dailydiaryfirebase/adminhome.dart';
import 'package:dailydiaryfirebase/task.dart';
import 'package:dailydiaryfirebase/employeecrud.dart';
import 'package:dailydiaryfirebase/judgment_database.dart';
import 'package:image_picker/image_picker.dart';
import 'app_state_handler.dart';
import 'events.dart';
import 'main.dart'; // Import to access isSessionVerified
import 'ownerdb.dart';

class AppSideDrawer extends StatefulWidget {
  final String role;
  final String currentPage;

  const AppSideDrawer({
    super.key,
    this.role = "Assistant",
    this.currentPage = "Home",
  });

  @override
  State<AppSideDrawer> createState() => _AppSideDrawerState();
}

class _AppSideDrawerState extends State<AppSideDrawer> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  String? _tempBase64Image;
  bool _isSavingLocal = false;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(-1.0, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Helper to format names to Title Case
  String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text.split(' ').map((word) => word.isNotEmpty
        ? word[0].toUpperCase() + word.substring(1).toLowerCase()
        : '').join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;

    final Map<String, List<_DrawerItem>> roleMenus = {
      "Owner": [
        _DrawerItem(icon: Icons.dashboard, title: "Home", page: const AdminhomePage()),
        _DrawerItem(icon: Icons.cases_outlined, title: "Case", page: const CaseScreen()),
        _DrawerItem(icon: Icons.task, title: "Task", page: const TaskScreen()),
        _DrawerItem(icon: Icons.people, title: "Employee", page: const EmployeeCrudPage()),
        _DrawerItem(icon: Icons.event_available, title: "Events", page: const EventScreen()),
        _DrawerItem(icon: Icons.gavel, title: "Judgment", page: const JudgmentDatabase()),
        _DrawerItem(icon: Icons.archive, title: "Disposed", page: const DisposedOffScreen()),
      ],
      "Associate": [
        _DrawerItem(icon: Icons.assignment, title: "Home", page: const Userhome()),
        _DrawerItem(icon: Icons.cases_outlined, title: "Case", page: const UserCaseScreen()),
        _DrawerItem(icon: Icons.task, title: "Task", page: const UserTaskScreen()),
        _DrawerItem(icon: Icons.gavel, title: "Judgment", page: const JudgmentDatabase()),
      ],
      "Assistant": [
        _DrawerItem(icon: Icons.assignment, title: "Home", page: const Userhome()),
        _DrawerItem(icon: Icons.cases_outlined, title: "Case", page: const UserCaseScreen()),
        _DrawerItem(icon: Icons.task, title: "Task", page: const UserTaskScreen()),
        _DrawerItem(icon: Icons.gavel, title: "Judgment", page: const JudgmentDatabase()),
      ],
    };

    final String normalizedRole = widget.role;
    final menuItems = roleMenus[normalizedRole] ?? roleMenus["Assistant"]!;

    return SlideTransition(
      position: _slideAnimation,
      child: Drawer(
        width: w > 600 ? 300 : w * 0.75,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.green.shade900, Colors.green.shade600],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Column(
            children: [
              _buildUserHeader(w > 600 ? 400 : w),
              const SizedBox(height: 10),

              // Menu Items
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: menuItems.length,
                  itemBuilder: (context, index) {
                    final item = menuItems[index];
                    return _drawerIcon(context, item, w);
                  },
                ),
              ),

              const Divider(color: Colors.white24, indent: 20, endIndent: 20),

              // Logout Button
              _drawerIcon(
                context,
                _DrawerItem(icon: Icons.logout, title: "Log out", page: const LoginPage()),
                w,
                isLogout: true,
              ),
              SizedBox(height: MediaQuery.of(context).padding.bottom + 20),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildUserHeader(double w) {
    final Map<String, dynamic>? activeUser = OwnerDB.currentEmployee ?? OwnerDB.currentOwner;
    final String displayName = activeUser?['name'] ?? 'User';
    final String? profileImage = activeUser?['imageUrl'];
    final String displayRole = activeUser?['designation'] ?? widget.role;

    return Padding(
      padding: EdgeInsets.only(top: w * 0.15, left: 20, right: 20),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24, width: 2),
            ),
            // Inside _buildUserHeader
           child:  GestureDetector(
              onTap: () {
                Navigator.pop(context); // This shrinks/closes the sidebar
                _showEditProfileDialog(); // This opens the edit window
              },
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24, width: 2),
                ),
                child: // Inside _buildUserHeader
                CircleAvatar(
                  radius: 40,
                  backgroundColor: Colors.green.shade900,
                  backgroundImage: (profileImage != null && profileImage.isNotEmpty)
                      ? MemoryImage(base64Decode(profileImage)) // Decodes the text back to an image
                      : const AssetImage('assets/logo.png') as ImageProvider,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _toTitleCase(displayName), // Applied Title Case
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          Text(
            displayRole,
            style: GoogleFonts.poppins(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w300,
            ),
          ),
          const SizedBox(height: 10),
          const Divider(color: Colors.white24),
        ],
      ),
    );
  }
  void _showEditProfileDialog() {
    final Map<String, dynamic>? user = OwnerDB.currentEmployee ?? OwnerDB.currentOwner;
    final nameController = TextEditingController(text: user?['name']);
    final phoneController = TextEditingController(text: user?['phone'] ?? '');
    final emailController = TextEditingController(text: user?['email'] ?? '');
    final desController = TextEditingController(text: user?['designation'] ?? '');
    _tempBase64Image = user?['imageUrl'];

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.black.withOpacity(0.4),
      transitionDuration: const Duration(milliseconds: 500), // Slightly slower for elegance
      pageBuilder: (context, anim1, anim2) => const SizedBox(),
      transitionBuilder: (context, a1, a2, child) {
        // Create the Slide-Up effect using the animation value
        final curveValue = Curves.easeInOutBack.transform(a1.value);
        return Transform.translate(
          offset: Offset(0, (1 - curveValue) * 200), // Moves from 200px down to 0
          child: Opacity(
            opacity: a1.value,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5 * a1.value, sigmaY: 5 * a1.value),
              child: _buildProfessionalDialog(nameController, phoneController, emailController, desController),
            ),
          ),
        );
      },
    );
  }
  Widget _buildProfessionalDialog(nameController, phoneController, emailController, desController) {
    return StatefulBuilder(
      builder: (context, setDialogState) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // MAIN WHITE CARD
              Container(
                padding: const EdgeInsets.fromLTRB(20, 70, 20, 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(color: Colors.black26, blurRadius: 20, spreadRadius: 1),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text("Profile Settings",
                          style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.green.shade900)
                      ),
                      const SizedBox(height: 25),
                      _styledField(emailController, "Email", Icons.alternate_email, enabled: false),
                      const SizedBox(height: 15),
                      _styledField(nameController, "Name", Icons.person_outline),
                      const SizedBox(height: 15),
                      _styledField(desController, "Designation", Icons.work_outline),
                      const SizedBox(height: 15),
                      _styledField(phoneController, "Phone", Icons.phone_iphone_outlined),
                      const SizedBox(height: 30),
                      _buildActionButtons(context, nameController, phoneController, desController),
                    ],
                  ),
                ),
              ),
              // FLOATING IMAGE
              _buildFloatingAvatar(setDialogState),
            ],
          ),
        );
      },
    );
  }
  Widget _buildFloatingAvatar(Function setDialogState) {
    return Positioned(
      top: -50,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // THE MAIN PHOTO
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 5),
              boxShadow: [
                BoxShadow(color: Colors.black12, blurRadius: 10, spreadRadius: 2)
              ],
            ),
            child: CircleAvatar(
              radius: 50,
              backgroundColor: Colors.grey.shade200,
              backgroundImage: (_tempBase64Image != null && _tempBase64Image!.isNotEmpty)
                  ? MemoryImage(base64Decode(_tempBase64Image!)) as ImageProvider
                  : const AssetImage('assets/logo.png'),
            ),
          ),

          // CAMERA BUTTON (Right side)
          Positioned(
            bottom: 0,
            right: -5,
            child: GestureDetector(
              onTap: () async {
                final ImagePicker picker = ImagePicker();
                final XFile? image = await picker.pickImage(
                    source: ImageSource.gallery, maxWidth: 200, maxHeight: 200, imageQuality: 50
                );
                if (image != null) {
                  final bytes = await File(image.path).readAsBytes();
                  setDialogState(() => _tempBase64Image = base64Encode(bytes));
                }
              },
              child: CircleAvatar(
                radius: 16,
                backgroundColor: Colors.green.shade700,
                child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
              ),
            ),
          ),

          // REMOVE BUTTON (Left side - only shows if image exists)
          if (_tempBase64Image != null && _tempBase64Image!.isNotEmpty)
            Positioned(
              bottom: 0,
              left: -5,
              child: GestureDetector(
                onTap: () {
                  setDialogState(() => _tempBase64Image = ""); // Resets to default
                },
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: Colors.red.shade700,
                  child: const Icon(Icons.delete_forever, size: 16, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
  Widget _styledField(TextEditingController ctrl, String label, IconData icon, {bool enabled = true}) {
    return TextField(
      controller: ctrl,
      enabled: enabled,
      style: GoogleFonts.poppins(fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.green.shade700),
        filled: true,
        fillColor: enabled ? Colors.grey.shade50 : Colors.grey.shade200,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
        labelStyle: TextStyle(color: Colors.grey.shade600),
      ),
    );
  }
  Widget _buildActionButtons(BuildContext context, nameController, phoneController, desController) {
    return Row(
      children: [
        Expanded(
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel", style: GoogleFonts.poppins(color: Colors.grey)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              shape: StadiumBorder(),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () async {
              await _updateUserInFirestore(nameController.text, phoneController.text, _tempBase64Image, desController.text);
              Navigator.pop(context);
            },
            child: Text("Save All", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }
  Future<void> _updateUserInFirestore(String? name, String? phone, String? newBase64, String? designation) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      DocumentReference docRef;
      bool isEmployee = OwnerDB.currentEmployee != null;

      if (isEmployee) {
        String parentId = OwnerDB.currentOwner!['docId'];
        docRef = FirebaseFirestore.instance.collection('owners').doc(parentId).collection('employees').doc(user.uid);
      } else {
        docRef = FirebaseFirestore.instance.collection('owners').doc(user.uid);
      }

      Map<String, dynamic> data = {'updatedAt': FieldValue.serverTimestamp()};
      if (name != null) data['name'] = name;
      if (phone != null) data['phone'] = phone;
      if (newBase64 != null) data['imageUrl'] = newBase64;
      if (designation != null) data['designation'] = designation;

      await docRef.update(data);

      setState(() {
        if (isEmployee) {
          if (name != null) OwnerDB.currentEmployee!['name'] = name;
          if (newBase64 != null) OwnerDB.currentEmployee!['imageUrl'] = newBase64;
          if (designation != null) OwnerDB.currentEmployee!['designation'] = designation;
        } else {
          if (name != null) OwnerDB.currentOwner!['name'] = name;
          if (newBase64 != null) OwnerDB.currentOwner!['imageUrl'] = newBase64;
          if (designation != null) OwnerDB.currentOwner!['designation'] = designation;
        }
      });
    } catch (e) {
      debugPrint("Error: $e");
    }
  }
  Widget _drawerIcon(BuildContext context, _DrawerItem item, double w, {bool isLogout = false}) {
    final bool isSelected = item.title == widget.currentPage;

    return GestureDetector(
      onTap: () async {
        if (isLogout) {
          // 1. Clear the persistent memory (SharedPreferences)
          await AppMemory.clear();

          // 2. Clear the static variables in OwnerDB (Crucial!)
          // This ensures the AppDrawer doesn't think the old user is still active
          OwnerDB.currentOwner = null;
          OwnerDB.currentEmployee = null;

          // 3. Sign out from Firebase
          await FirebaseAuth.instance.signOut();

          // 4. Reset the "Last Page" to Home just in case
          await AppMemory.saveLastPage("Home");

          // 5. Navigate to Login and remove all previous screens
          if (context.mounted) {
            Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginPage()),
                    (r) => false
            );
          }
        } else if (!isSelected) {
          // ... rest of your existing navigation logic ...
          await AppMemory.saveLastPage(item.title);
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => item.page));
        }
      },
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              item.icon,
              size: 22,
              color: isSelected ? Colors.white : Colors.white70,
            ),
            const SizedBox(width: 15),
            Text(
              item.title,
              style: GoogleFonts.poppins(
                color: isSelected ? Colors.white : Colors.white70,
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem {
  final IconData icon;
  final String title;
  final Widget page;

  _DrawerItem({required this.icon, required this.title, required this.page});
}