import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/app_side_drawer.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dailydiaryfirebase/ownerdb.dart';
import 'package:intl/intl.dart';

class JudgmentDatabase extends StatefulWidget {
  const JudgmentDatabase({super.key});

  @override
  State<JudgmentDatabase> createState() => _JudgmentDatabaseState();
}

class _JudgmentDatabaseState extends State<JudgmentDatabase> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _finaljudgmentController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  // --- UPDATED: Reference points to current Owner's sub-collection ---
  CollectionReference get _judgmentCollection => FirebaseFirestore.instance
      .collection('owners')
      .doc(OwnerDB.currentOwner!['docId'])
      .collection('judgment');

  String? _editingDocId;
  String _searchQuery = '';

  @override
  void dispose() {
    _titleController.dispose();
    _finaljudgmentController.dispose();
    _dateController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _clearFields() {
    _titleController.clear();
    _finaljudgmentController.clear();
    _dateController.clear();
    _editingDocId = null;
  }

  Future<void> _showAddEditDialog({DocumentSnapshot? doc}) async {
    if (doc != null) {
      _titleController.text = doc['title'];
      _finaljudgmentController.text = doc['finaljudgment'];
      _dateController.text = doc['date'];
      _editingDocId = doc.id;
    } else {
      _clearFields();
    }

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: EdgeInsets.zero,
        title: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.green.shade800,
            borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20), topRight: Radius.circular(20)),
          ),
          child: Text(
            doc != null ? 'Edit Legal Record' : 'New Legal Record',
            style: GoogleFonts.poppins(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDialogField("Case Title", _titleController, Icons.gavel),
              const SizedBox(height: 15),
              _buildDialogField("Judgment Detail", _finaljudgmentController, Icons.description, maxLines: 5),
              const SizedBox(height: 15),
              TextField(
                controller: _dateController,
                readOnly: true,
                decoration: InputDecoration(
                  labelText: "Date",
                  prefixIcon: const Icon(Icons.calendar_today, color: Colors.green),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onTap: () async {
                  DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null)
                    _dateController.text = DateFormat('yyyy-MM-dd').format(picked);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel", style: TextStyle(color: Colors.grey.shade600))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade800,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: _saveJudgment,
            child: Text(doc != null ? "Update" : "Save",
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _saveJudgment() async {
    final title = _titleController.text.trim();
    final judgment = _finaljudgmentController.text.trim();
    final date = _dateController.text.trim();

    if (title.isEmpty || judgment.isEmpty || date.isEmpty) return;

    final data = {
      'title': title,
      'case_title_lower': title.toLowerCase(),
      'finaljudgment': judgment,
      'date': date,
      'ownerId': OwnerDB.currentOwner!['docId'], // Reference for filtering if needed
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      if (_editingDocId != null) {
        await _judgmentCollection.doc(_editingDocId).update(data);
      } else {
        data['createdAt'] = FieldValue.serverTimestamp();
        await _judgmentCollection.add(data);
      }
      Navigator.pop(context);
      _clearFields();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  Widget _buildDialogField(String label, TextEditingController controller, IconData icon, {int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.green),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.green.shade800,
        foregroundColor: Colors.white,
        title: Text('Judgment Vault', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      drawer: AppSideDrawer(
        role: OwnerDB.getLoggedInRole(), // Uses the new helper
        currentPage: "Judgment",
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.green.shade800,
        onPressed: () => _showAddEditDialog(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Add Record", style: TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          _buildSearchHeader(),
          Expanded(child: _buildJudgmentList()),
        ],
      ),
    );
  }

  Widget _buildSearchHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
      decoration: BoxDecoration(
        color: Colors.green.shade800,
        borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
        decoration: InputDecoration(
          hintText: "Search legal records...",
          hintStyle: TextStyle(color: Colors.grey.shade400),
          prefixIcon: const Icon(Icons.search, color: Colors.green),
          fillColor: Colors.white,
          filled: true,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
        ),
      ),
    );
  }

  Widget _buildJudgmentList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _judgmentCollection.orderBy('date', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.green));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
              child: Text("No records found.",
                  style: TextStyle(color: Colors.grey.shade600)));
        }

        final docs = snapshot.data!.docs.where((doc) {
          final title = doc['title'].toString().toLowerCase();
          final detail = doc['finaljudgment'].toString().toLowerCase();
          return title.contains(_searchQuery) || detail.contains(_searchQuery);
        }).toList();

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                      color: Colors.grey.shade100, blurRadius: 10, offset: const Offset(0, 5))
                ],
                border: Border(
                    left: BorderSide(color: Colors.green.shade800, width: 5)),
              ),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                title: Text(doc['title'],
                    style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold, color: Colors.black87)),
                subtitle: Text("Dated: ${doc['date']}",
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(),
                        Text(doc['finaljudgment'],
                            style: GoogleFonts.poppins(color: Colors.black54, height: 1.5)),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                                icon: const Icon(Icons.edit, color: Colors.blue),
                                onPressed: () => _showAddEditDialog(doc: doc)),
                            IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _confirmDelete(doc.id)),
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

  void _confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Confirm Deletion"),
        content: const Text("Do you want to remove this record permanently?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await _judgmentCollection.doc(id).delete();
              Navigator.pop(context);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}