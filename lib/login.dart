import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/task.dart';
import 'package:dailydiaryfirebase/usercases.dart';
import 'package:dailydiaryfirebase/userhome.dart';
import 'package:dailydiaryfirebase/usertask.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dailydiaryfirebase/adminhome.dart';
import 'package:dailydiaryfirebase/signup.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'addcasescreen.dart';
import 'app_state_handler.dart';
import 'case.dart';
import 'employeecrud.dart';
import 'judgment_database.dart';
import 'main.dart';
import 'ownerdb.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final ownerEmailController = TextEditingController();
  final resetEmailController = TextEditingController();

  bool hidePassword = true;
  bool isLoading = false;
  String selectedRole = "Owner";

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Decorative background circles for a modern professional look
          Positioned(
            top: -h * 0.1,
            right: -w * 0.2,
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
                      // --- Logo Section ---
                      TweenAnimationBuilder(
                        duration: const Duration(milliseconds: 800),
                        tween: Tween<double>(begin: 0, end: 1),
                        builder: (context, double value, child) {
                          return Opacity(
                            opacity: value,
                            child: Transform.translate(
                              offset: Offset(0, 30 * (1 - value)),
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
                                    spreadRadius: 8,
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
                              "LEGAL DIARY",
                              style: GoogleFonts.cinzel(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 3,
                                color: Colors.green.shade900,
                              ),
                            ),
                            Container(
                              height: 2,
                              width: 60,
                              color: Colors.green.shade800,
                              margin: const EdgeInsets.only(top: 5, bottom: 20),
                            ),
                          ],
                        ),
                      ),

                      // --- Role Selector Card ---
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Row(
                          children: ["Owner", "Associate", "Assistant"].map((role) {
                            bool isSelected = selectedRole == role;
                            return Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => selectedRole = role),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                    color: isSelected ? Colors.green.shade800 : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: isSelected
                                        ? [BoxShadow(color: Colors.green.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))]
                                        : [],
                                  ),
                                  child: Center(
                                    child: Text(
                                      role,
                                      style: TextStyle(
                                        color: isSelected ? Colors.white : Colors.grey.shade600,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                      SizedBox(height: h * 0.04),

                      // --- Input Fields ---
                      if (selectedRole != "Owner")
                        _buildInputField("Firm Owner's Email", Icons.account_balance, ownerEmailController),

                      const SizedBox(height: 15),
                      _buildInputField("Email Address", Icons.alternate_email, emailController),

                      const SizedBox(height: 15),
                      _buildInputField("Password", Icons.lock_outline, passwordController, isPassword: true),

                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _showForgetPasswordSheet(context),
                          child: Text("Forgot Password?",
                              style: TextStyle(color: Colors.green.shade900, fontSize: 13)),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // --- Login Button ---
                      isLoading
                          ? const CircularProgressIndicator(color: Colors.green)
                          : Hero(
                        tag: 'login_btn',
                        child: SizedBox(
                          width: double.infinity,
                          height: 55,
                          child: ElevatedButton(
                            onPressed: _login,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade800,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                              elevation: 8,
                              shadowColor: Colors.green.withOpacity(0.4),
                            ),
                            child: const Text("LOGIN",
                                style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                          ),
                        ),
                      ),

                      const SizedBox(height: 30),

                      if (selectedRole == "Owner")
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text("New Firm? ", style: TextStyle(color: Colors.grey.shade600)),
                            GestureDetector(
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupPage())),
                              child: Text("Register Now",
                                  style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
                            ),
                          ],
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

  Widget _buildInputField(String label, IconData icon, TextEditingController controller, {bool isPassword = false}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5)),
        ],
      ),
      child: TextFormField(
        controller: controller,
        obscureText: isPassword ? hidePassword : false,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 14),
          prefixIcon: Icon(icon, color: Colors.green.shade800),
          suffixIcon: isPassword
              ? IconButton(
            icon: Icon(hidePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
            onPressed: () => setState(() => hidePassword = !hidePassword),
          )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 18),
        ),
        validator: (v) => v!.isEmpty ? "Field required" : null,
      ),
    );
  }



  void _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isLoading = true);

    try {
      // 1. Authenticate the User with Firebase Auth
      UserCredential cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      final String currentUserUid = cred.user!.uid;

      if (selectedRole == "Owner") {
        // -------- OWNER LOGIN --------
        final ownerDoc = await FirebaseFirestore.instance
            .collection('owners')
            .doc(currentUserUid)
            .get();

        if (!ownerDoc.exists) {
          await FirebaseAuth.instance.signOut();
          _error("This account is not registered as an Owner.");
          setState(() => isLoading = false);
          return;
        }

        OwnerDB.currentOwner = {...ownerDoc.data()!, 'docId': currentUserUid};
        OwnerDB.currentEmployee = null;

        // SUCCESS: Set the session flag and go home
      //  isSessionVerified = true;
        _goHome();

      } else {
        // -------- EMPLOYEE (CLERK/ASSISTANT) LOGIN --------
        final ownerSnap = await FirebaseFirestore.instance
            .collection('owners')
            .where('email', isEqualTo: ownerEmailController.text.trim())
            .limit(1)
            .get();

        if (ownerSnap.docs.isEmpty) {
          await FirebaseAuth.instance.signOut();
          _error("Firm Error: No Owner found with email ${ownerEmailController.text}");
          setState(() => isLoading = false);
          return;
        }

        final ownerDoc = ownerSnap.docs.first;
        final String ownerId = ownerDoc.id;

        final empDoc = await FirebaseFirestore.instance
            .collection('owners')
            .doc(ownerId)
            .collection('employees')
            .doc(currentUserUid)
            .get();

        if (!empDoc.exists) {
          await FirebaseAuth.instance.signOut();
          _error("Access Denied: You are not registered under this Owner.");
          setState(() => isLoading = false);
          return;
        }

        final empData = empDoc.data()!;
        String dbRole = (empData['designation'] ?? "").toString().toLowerCase();

        if (dbRole != selectedRole.toLowerCase()) {
          await FirebaseAuth.instance.signOut();
          _error("Role Mismatch: Your account is registered as $dbRole.");
          setState(() => isLoading = false);
          return;
        }

        OwnerDB.currentOwner = {...ownerDoc.data()!, 'docId': ownerId};
        OwnerDB.currentEmployee = {...empData, 'docId': currentUserUid};

        // SUCCESS: Set the session flag and go home
     //   isSessionVerified = true;
        _goHome();
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        _error("Network error. Please check your internet connection.");
      } else {
        _error(e.message ?? "Authentication failed.");
      }
    } catch (e) {
      print("LOGIN ERROR: $e");
      _error("System error: Could not verify account data.");
    }

    setState(() => isLoading = false);
  }

// Update the Navigation Helper as well
  // Inside login.dart _goHome function
  void _goHome() async {
    String? lastPage = await AppMemory.getLastPage();
    Widget nextPage;

    if (lastPage != null && lastPage != "Home") {
      // Re-use the switch logic from Step 2
      nextPage = _mapTitleToWidget(lastPage);
    } else {
      nextPage = (selectedRole == "Owner") ? const AdminhomePage() : const Userhome();
    }

    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => nextPage));
  }

  // ================= HELPERS =================
  Widget _mapTitleToWidget(String? title) {
    switch (title) {
      case "Task": return const TaskScreen();
      case "AddCase": return const AddCaseScreen();
      case "Employee": return const EmployeeCrudPage();
      case "Judgment": return const JudgmentDatabase();
      case "Case": return const CaseScreen();
      case "AdminHome": return const AdminhomePage();
      case "Userhome":
      case "userhome": return const Userhome();
      case "UserCase":
      case "usercase": return const UserCaseScreen();
      case "UserTask":
      case "usertask": return const UserTaskScreen();
      default:
        return OwnerDB.currentOwner != null ? const AdminhomePage() : const Userhome();
    }
  }
  void _error(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red.shade800, behavior: SnackBarBehavior.floating)
    );
  }

  Widget _buildField(String label, IconData icon, TextEditingController controller, {bool isEmail = false}) {
    return TextFormField(
      controller: controller,
      keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.green.shade800),
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Colors.green.shade800, width: 2)),
      ),
      validator: (v) => v!.isEmpty ? "Required field" : null,
    );
  }

  Widget _buildPasswordField(String label, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      obscureText: hidePassword,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(Icons.lock, color: Colors.green.shade800),
        filled: true,
        fillColor: Colors.grey.shade50,
        suffixIcon: IconButton(
          icon: Icon(hidePassword ? Icons.visibility_off : Icons.visibility, color: Colors.green.shade800),
          onPressed: () => setState(() => hidePassword = !hidePassword),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Colors.green.shade800, width: 2)),
      ),
      validator: (v) => v!.isEmpty ? "Password required" : null,
    );
  }

  void _showForgetPasswordSheet(BuildContext context) {
    showModalBottomSheet(
      isScrollControlled: true,
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 25, right: 25, top: 25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("Recover Account", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            const Text("Enter your email to receive a reset link", textAlign: TextAlign.center),
            const SizedBox(height: 20),
            TextField(controller: resetEmailController, decoration: const InputDecoration(labelText: "Email Address", border: OutlineInputBorder())),
            const SizedBox(height: 25),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade800),
                  onPressed: _resetPassword,
                  child: const Text("Send Link", style: TextStyle(color: Colors.white))
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  void _resetPassword() async {
    if (resetEmailController.text.isEmpty) return;
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: resetEmailController.text.trim());
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Reset email sent successfully!")));
    } catch (e) {
      _error("Could not send reset email.");
    }
  }
}