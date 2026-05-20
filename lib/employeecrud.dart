import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

// Your internal imports
import 'package:dailydiaryfirebase/app_side_drawer.dart';
import 'package:dailydiaryfirebase/ownerdb.dart';

class EmployeeCrudPage extends StatefulWidget {
  const EmployeeCrudPage({super.key});

  @override
  State<EmployeeCrudPage> createState() => _EmployeeCrudPageState();
}

class _EmployeeCrudPageState extends State<EmployeeCrudPage> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();

  String selectedDesignation = "Associate";
  String searchQuery = "";
  bool isSaving = false;
  String? editingDocId;

  // --- COMMUNICATION HELPER ---
  Future<void> _launchURL(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not launch $url')),
      );
    }
  }

  // --- AUTH HELPER (Prevents Admin Logout) ---
  Future<String?> _createEmployeeAuth(String email, String password) async {
    FirebaseApp tempApp = await Firebase.initializeApp(
      name: 'TempApp',
      options: Firebase.app().options,
    );
    try {
      UserCredential userCred = await FirebaseAuth.instanceFor(app: tempApp)
          .createUserWithEmailAndPassword(email: email, password: password);
      String? uid = userCred.user?.uid;
      await tempApp.delete();
      return uid;
    } catch (e) {
      await tempApp.delete();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.green.shade800,
        foregroundColor: Colors.white,
        title: Text('Staff Directory',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      drawer: AppSideDrawer(
        role: OwnerDB.currentEmployee != null
            ? OwnerDB.currentEmployee!['designation'] // Returns 'Clerk' or 'Assistant'
            : 'Owner',                                // Fallback to 'Owner'
        currentPage: "Record",
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.green.shade800,
        onPressed: () => _openEmployeeDialog(),
        icon: const Icon(Icons.person_add, color: Colors.white),
        label: const Text("Add Staff", style: TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          _buildSearchHeader(),
          Expanded(child: _buildEmployeeList()),
        ],
      ),
    );
  }

  // --- UI: SEARCH HEADER ---
  Widget _buildSearchHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
      decoration: BoxDecoration(
        color: Colors.green.shade800,
        borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))
          ],
        ),
        child: TextField(
          onChanged: (v) => setState(() => searchQuery = v.toLowerCase()),
          decoration: const InputDecoration(
            hintText: "Search staff members...",
            prefixIcon: Icon(Icons.search, color: Colors.green),
            border: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(vertical: 15),
          ),
        ),
      ),
    );
  }

  // --- UI: EMPLOYEE LIST WITH ALL DATA ---
  Widget _buildEmployeeList() {
    return StreamBuilder<QuerySnapshot>(
      stream: OwnerDB.employeesCollection.orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final docs = snapshot.data!.docs.where((doc) {
          final name = doc['name'].toString().toLowerCase();
          return name.contains(searchQuery);
        }).toList();

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            final isClerk = data['designation'] == "Associate";

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: ExpansionTile(
                leading: CircleAvatar(
                  backgroundColor: isClerk ? Colors.green.shade50 : Colors.blue.shade50,
                  child: Icon(isClerk ? Icons.assignment_ind : Icons.support_agent,
                      color: isClerk ? Colors.green.shade800 : Colors.blue.shade800),
                ),
                title: Text(data['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(data['designation']),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Divider(),
                        _buildClickableRow(Icons.email, "Email", data['email'], () => _launchURL("mailto:${data['email']}")),
                        const SizedBox(height: 10),
                        _buildClickableRow(Icons.phone, "Phone", data['phone'], () => _launchURL("tel:${data['phone']}")),
                        const SizedBox(height: 10),
                        _buildInfoRow(Icons.lock_outline, "Password", data['password'] ?? "N/A"),
                        const SizedBox(height: 10),
                        _buildInfoRow(Icons.badge, "Role", data['designation']),
                        const SizedBox(height: 15),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () => _openEmployeeDialog(docId: doc.id, data: data),
                              icon: const Icon(Icons.edit),
                              label: const Text("Edit"),
                            ),
                            TextButton.icon(
                              onPressed: () => _confirmDelete(doc.id),
                              icon: const Icon(Icons.delete, color: Colors.red),
                              label: const Text("Delete", style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        )
                      ],
                    ),
                  )
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- SAVE LOGIC (Saves Password to Firestore) ---
  Future<void> _saveEmployee() async {
    // 1. Check if Owner Data exists (The Safety Net)
    if (OwnerDB.currentOwner == null || OwnerDB.currentOwner!['docId'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Error: Owner session expired. Please restart the app.")),
      );
      return;
    }

    // 2. Validation
    if (nameController.text.trim().isEmpty ||
        emailController.text.trim().isEmpty ||
        phoneController.text.trim().isEmpty) {
      // ... (Your existing validation dialog code here)
      return;
    }

    // 3. Start Loading State
    setState(() => isSaving = true);

    // 4. Capture data before clearing controllers
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final phone = phoneController.text.trim();
    final password = "000000"; // Hardcoded default
    final designation = selectedDesignation;
    final isEditing = editingDocId != null;
    final docIdToEdit = editingDocId;

    try {
      final ownerId = OwnerDB.currentOwner!['docId'];

      if (!isEditing) {
        // Create Firebase Auth user using your helper
        String? empUid = await _createEmployeeAuth(email, password);

        if (empUid != null) {
          await OwnerDB.employeesCollection.doc(empUid).set({
            'name': name,
            'email': email,
            'phone': phone,
            'password': password,
            'designation': designation,
            'ownerId': ownerId,
            'uid': empUid,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      } else {
        // Update existing record
        await OwnerDB.employeesCollection.doc(docIdToEdit).update({
          'name': name,
          'phone': phone,
          'designation': designation,
        });
      }

      // 5. Success: Clear UI only after success
      _clearFields();
      Navigator.pop(context); // Close dialog
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Staff member saved successfully!")),
      );

    } catch (e) {
      debugPrint("Save Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to save: ${e.toString()}")),
      );
    } finally {
      setState(() => isSaving = false);
    }
  }

  // --- UI HELPERS ---
  Widget _buildClickableRow(IconData icon, String label, String value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.green.shade800),
          const SizedBox(width: 10),
          Text("$label: ", style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value, style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline))),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey[700]),
        const SizedBox(width: 10),
        Text("$label: ", style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(value),
      ],
    );
  }

  void _openEmployeeDialog({String? docId, Map<String, dynamic>? data}) {
    if (data != null) {
      editingDocId = docId;
      nameController.text = data['name'];
      emailController.text = data['email'];
      phoneController.text = data['phone'];
      selectedDesignation = data['designation'];
      passwordController.text = "000000";
    } else { _clearFields(); }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(editingDocId == null ? "Register Staff" : "Edit Staff"),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _buildField("Full Name", nameController, Icons.person),
            _buildField("Email Address", emailController, Icons.email, enabled: editingDocId == null),
            _buildField("Phone Number", phoneController, Icons.phone),
            if (editingDocId == null)
              _buildField("000000", passwordController, Icons.lock, enabled: false),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: selectedDesignation,
              decoration: const InputDecoration(labelText: "Staff Role", border: OutlineInputBorder()),
              items: ["Associate", "Assistant"].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (v) => setDialogState(() => selectedDesignation = v!),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade800),
              onPressed: _saveEmployee,
              child: Text(isSaving ? "Saving..." : "Save", style: const TextStyle(color: Colors.white))
          ),
        ],
      )),
    );
  }

  void _confirmDelete(String id) {
    showDialog(context: context, builder: (context) => AlertDialog(
      title: const Text("Remove Staff Member?"),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        TextButton(onPressed: () { OwnerDB.employeesCollection.doc(id).delete(); Navigator.pop(context); },
            child: const Text("Delete", style: TextStyle(color: Colors.red))),
      ],
    ));
  }

  void _clearFields() {
    editingDocId = null; nameController.clear(); emailController.clear();
    phoneController.clear(); passwordController.clear();
  }

  Widget _buildField(String l, TextEditingController c, IconData i, {bool enabled = true}) {
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(
      controller: c, enabled: enabled, obscureText: l.contains("Password"),
      decoration: InputDecoration(labelText: l, prefixIcon: Icon(i, color: Colors.green.shade800), border: const OutlineInputBorder()),
    ));
  }
}