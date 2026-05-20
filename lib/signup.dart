import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dailydiaryfirebase/login.dart';
import 'package:image_picker/image_picker.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();

  final idController = TextEditingController();
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();
  final firmNameController = TextEditingController();

  bool hidePassword = true;
  bool isLoading = false;
  File? _logoImage;
  Uint8List? _webImage;
  final _picker = ImagePicker();
  bool isUploading = false;
  @override
  void dispose() {
    idController.dispose();
    firmNameController.dispose(); // ADD THIS
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.dispose();
  }
  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 40,
    );

    if (pickedFile != null) {
      if (kIsWeb) {
        final bytes = await pickedFile.readAsBytes();
        setState(() {
          _webImage = bytes;
        });
      } else {
        setState(() {
          _logoImage = File(pickedFile.path);
        });
      }
    }
  }
  void _showPreviewImage(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: kIsWeb
                    ? Image.memory(_webImage!)
                    : Image.file(_logoImage!),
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
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Decorative background element matching Login
          Positioned(
            top: -h * 0.05,
            left: -w * 0.1,
            child: CircleAvatar(radius: w * 0.2, backgroundColor: Colors.green.withOpacity(0.05)),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: w * 0.08),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),

                      // --- Header Section ---
                      TweenAnimationBuilder(
                        duration: const Duration(milliseconds: 800),
                        tween: Tween<double>(begin: 0, end: 1),
                        builder: (context, double value, child) {
                          return Opacity(
                            opacity: value,
                            child: Transform.translate(
                              offset: Offset(0, 20 * (1 - value)),
                              child: child,
                            ),
                          );
                        },
                        child: Column(
                          children: [
                            Container(
                              height: h* 0.25,
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.greenAccent),
                                shape: BoxShape.circle,
                                // Ensure no 'color' property is set here if you want it see-through
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.green.withOpacity(0.4),
                                    blurRadius: 100,
                                    spreadRadius: 7,
                                  )
                                ],
                              ),
                              child:  ClipOval(
                                child: Transform.scale(
                                  scale: 1.1, // 1.0 is normal size, 1.5 is 50% zoomed in
                                  child: Image.asset(
                                    'assets/blogo.jpeg',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              "OWNER REGISTRATION",
                              style: GoogleFonts.cinzel(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 2,
                                color: Colors.green.shade900,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text("Establish your digital legal firm",
                                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
                            Container(
                              height: 2,
                              width: 40,
                              color: Colors.green.shade800,
                              margin: const EdgeInsets.only(top: 10, bottom: 30),
                            ),
                          ],
                        ),
                      ),
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          GestureDetector(
                            onTap: isUploading ? null : () => _pickImage(),
                            onLongPress: () {
                              if (kIsWeb && _webImage != null || _logoImage != null) {
                                _showPreviewImage(context);
                              }
                            },
                            child: Column(
                              children: [
                                Container(
                                  height: 90,
                                  width: 90,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _logoImage != null ? Colors.green.shade800 : Colors.grey.shade300,
                                      width: 2,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        // 1. Show the picked file if it exists
                                        (kIsWeb && _webImage != null)
                                            ? Image.memory(_webImage!, fit: BoxFit.cover)
                                            : (_logoImage != null)
                                            ? Image.file(_logoImage!, fit: BoxFit.cover)
                                            : Icon(Icons.add_a_photo_outlined, color: Colors.green, size: 35),
                                        // 2. Show the "Converting..." overlay
                                        if (isUploading)
                                          Container(
                                            color: Colors.black45,
                                            child: const Center(
                                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isUploading ? "Processing..." : (_logoImage == null ? "Upload Firm Logo" : "Change Logo"),
                                  style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.green.shade900),
                                ),
                              ],
                            ),
                          ),

                          if (_logoImage != null && !isUploading)
                            Positioned(
                              right: 0,
                              top: 0,
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _logoImage = null;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                  child: const Icon(Icons.close, color: Colors.white, size: 16),
                                ),
                              ),
                            ),
                        ],
                      ),
                      // --- Registration Fields ---
                      _buildInputField("Firm/Owner ID", Icons.numbers_outlined, idController, isNumber: true),
                      const SizedBox(height: 15),
                      _buildInputField("Legal Firm Name", Icons.gavel_outlined, firmNameController),
                      const SizedBox(height: 15),
                      _buildInputField("Full Name", Icons.person_outline, nameController),
                      const SizedBox(height: 15),
                      _buildInputField("Email Address", Icons.alternate_email, emailController, isEmail: true),
                      const SizedBox(height: 15),
                      _buildInputField("Phone Number", Icons.phone_outlined, phoneController, isNumber: true),
                      const SizedBox(height: 15),

                      // Designation (Read Only)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: Colors.green.withOpacity(0.1)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.badge_outlined, color: Colors.green.shade800),
                            const SizedBox(width: 12),
                            Text("Account Type: Owner",
                                style: TextStyle(color: Colors.green.shade900, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 15),
                      _buildInputField("Password", Icons.lock_outline, passwordController, isPassword: true),
                      const SizedBox(height: 15),
                      _buildInputField("Confirm Password", Icons.lock_reset, confirmController, isPassword: true, isConfirm: true),

                      const SizedBox(height: 30),

                      // --- Signup Button ---
                      isLoading
                          ? const CircularProgressIndicator(color: Colors.green)
                          : SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _signup,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade800,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                            elevation: 5,
                            shadowColor: Colors.green.withOpacity(0.3),
                          ),
                          child: const Text("CREATE FIRM",
                              style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                        ),
                      ),

                      const SizedBox(height: 20),

                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text("Already have a firm? Log In",
                            style: TextStyle(color: Colors.green.shade900, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(height: 20),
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

  // Reuse the styled Input Field logic from Login for consistency
  Widget _buildInputField(String label, IconData icon, TextEditingController controller,
      {bool isPassword = false, bool isEmail = false, bool isNumber = false, bool isConfirm = false}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: TextFormField(
        controller: controller,
        obscureText: isPassword ? hidePassword : false,
        keyboardType: isNumber ? TextInputType.number : (isEmail ? TextInputType.emailAddress : TextInputType.text),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          prefixIcon: Icon(icon, color: Colors.green.shade800),
          suffixIcon: isPassword
              ? IconButton(
            icon: Icon(hidePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey, size: 20),
            onPressed: () => setState(() => hidePassword = !hidePassword),
          )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
        validator: (v) {
          if (v == null || v.isEmpty) return "Required";
          if (isPassword && v.length < 6) return "Min 6 characters";
          if (isConfirm && v != passwordController.text) return "Passwords mismatch";
          return null;
        },
      ),
    );
  }

  // --- Keeps your existing Logic ---
  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;

    if (_logoImage == null && _webImage == null) {
      _error("Please select a firm logo");
      return;
    }

    setState(() => isLoading = true);

    try {
      // 1. Create Auth User
      final UserCredential userCred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      final String? uid = userCred.user?.uid;
      if (uid == null) throw Exception("UID is null");

      // 2. Convert Image to Base64 String (NO STORAGE NEEDED)
      setState(() => isUploading = true);

      // Read image file as bytes
      List<int> imageBytes;

      if (kIsWeb) {
        imageBytes = _webImage!;
      } else {
        imageBytes = await _logoImage!.readAsBytes();
      }
      // Encode bytes to Base64 text
      String base64Image = base64Encode(imageBytes);

      setState(() => isUploading = false);

      // 3. Save to Firestore
      final Map<String, dynamic> ownerData = {
        'uid': uid,
        'ownerManualId': idController.text.trim(),
        'name': nameController.text.trim(),
        'firmName': firmNameController.text.trim(),
        'email': emailController.text.trim(),
        'phone': phoneController.text.trim(),
        'designation': 'owner',
        'logoUrl': base64Image, // This is now a long text string, not a link
        'createdAt': FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance
          .collection('owners')
          .doc(uid)
          .set(ownerData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Firm Registered Successfully!"), backgroundColor: Colors.green),
        );
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
      }

    } catch (e) {
  debugPrint("Signup Error: $e");
  _error(e); // <--- Pass the error object itself

    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
          isUploading = false;
        });
      }
    }
  }

  void _error(dynamic e) {
    String errorMessage = "An error occurred";

    if (e is FirebaseException) {
      // This tells us the EXACT error code (e.g., 'permission-denied', 'unauthenticated')
      errorMessage = "[${e.code}]: ${e.message}";
    } else if (e is String) {
      errorMessage = e;
    }

    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red.shade800,
          duration: const Duration(seconds: 5),
        )
    );

    if (mounted) {
      setState(() {
        isLoading = false;
        isUploading = false;
      });
    }
  }
}