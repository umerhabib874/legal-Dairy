import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_side_drawer.dart';
import 'app_state_handler.dart';
import 'ownerdb.dart';

class EventScreen extends StatefulWidget {
  const EventScreen({super.key});

  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _datesController = TextEditingController();
  final TextEditingController _fromController = TextEditingController();
  final TextEditingController _placeController = TextEditingController();

  CollectionReference get _eventsCollection {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      // This provides a fallback or error if no one is logged in
      throw Exception("No authenticated user found!");
    }
    return FirebaseFirestore.instance
        .collection('owners')      // Top level collection
        .doc(user.uid)           // The specific User's Document
        .collection('events');   // The sub-collection for that user
  }

  CollectionReference get _suggestionsCollection {
    final user = FirebaseAuth.instance.currentUser;
    return FirebaseFirestore.instance
        .collection('owners')
        .doc(user!.uid)
        .collection('event_suggestions');
  }

  @override
  void initState() {
    super.initState();
    AppMemory.saveLastPage("events");
  }

  void _saveEvent() async {
    if (_nameController.text.isEmpty) return;

    String eventName = _nameController.text.trim();

    // 1. Save the main event
    await _eventsCollection.add({
      'Name': eventName,
      'Dates': _datesController.text,
      'From': _fromController.text,
      'Place': _placeController.text,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 2. Check if suggestion already exists, if not, add it
    final existing = await _suggestionsCollection
        .where('name', isEqualTo: eventName)
        .get();

    if (existing.docs.isEmpty) {
      await _suggestionsCollection.add({'name': eventName});
    }

    // Clear controllers
    _nameController.clear();
    _datesController.clear();
    _fromController.clear();
    _placeController.clear();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Event Saved!')),
      );
    }
  }

  void _deleteEvent(String docId) async {
    await _eventsCollection.doc(docId).delete();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.green,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _datesController.text = "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      });
    }
  }

  void _showAddEventDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text(
            "Add New Event",
            style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Replace the Name _buildCardedTextField with this:
                StreamBuilder<QuerySnapshot>(
                  stream: _suggestionsCollection.snapshots(),
                  builder: (context, suggestionSnapshot) {
                    List<String> suggestions = suggestionSnapshot.hasData
                        ? suggestionSnapshot.data!.docs.map((d) => d['name'] as String).toList()
                        : [];

                    return RawAutocomplete<String>(
                      optionsBuilder: (TextEditingValue textEditingValue) {
                        if (textEditingValue.text.isEmpty) return const Iterable<String>.empty();
                        return suggestions.where((option) => option.toLowerCase().contains(textEditingValue.text.toLowerCase()));
                      },
                      onSelected: (String selection) => _nameController.text = selection,
                      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                        // Sync the internal autocomplete controller with your _nameController
                        controller.text = _nameController.text;
                        controller.addListener(() => _nameController.text = controller.text);

                        return _buildCardedTextField(
                            controller,
                            "Name",
                            focusNode: focusNode
                        );
                      },
                      optionsViewBuilder: (context, onSelected, options) {
                        return Align(
                          alignment: Alignment.topLeft,
                          child: Material(
                            elevation: 4.0,
                            child: SizedBox(
                              width: 250, // Match your dialog width
                              child: ListView.builder(
                                padding: EdgeInsets.zero,
                                shrinkWrap: true,
                                itemCount: options.length,
                                itemBuilder: (context, index) {
                                  final option = options.elementAt(index);
                                  return ListTile(
                                    title: Text(option),
                                    onTap: () => onSelected(option),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.close, size: 18, color: Colors.red),
                                      onPressed: () async {
                                        // Delete the suggestion from Firestore
                                        var doc = suggestionSnapshot.data!.docs.firstWhere((d) => d['name'] == option);
                                        await _suggestionsCollection.doc(doc.id).delete();
                                      },
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 6),
                _buildCardedTextField(
                  _datesController,
                  "Dates",
                  readOnly: true,
                  onTap: () => _selectDate(context),
                ),
                const SizedBox(height: 6),
                _buildCardedTextField(_fromController, "From"),
                const SizedBox(height: 6),
                _buildCardedTextField(_placeController, "Place"),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                _saveEvent();
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text("Save", style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
        primarySwatch: Colors.green,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
          primary: Colors.green,
        ),
        useMaterial3: true,
      ),
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.green.shade800,
          foregroundColor: Colors.white,
          title: Text('Events', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          centerTitle: true,
        ),
        drawer: AppSideDrawer(
          role: OwnerDB.getLoggedInRole(), // Uses the new helper
          currentPage: "events",
        ),
        body: StreamBuilder<QuerySnapshot>(
          stream: _eventsCollection.orderBy('createdAt', descending: true).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Text("Something went wrong"));
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

            final List<QueryDocumentSnapshot> docs = snapshot.data!.docs;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  const Text(
                    "Saved Events List",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
                  ),
                  const Divider(color: Colors.green),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final docId = docs[index].id;
                      final data = docs[index].data() as Map<String, dynamic>;
                      return Card(
                        elevation: 2,
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Colors.green, width: 1),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Stack(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Date: ${data['Dates']}", style: const TextStyle(color: Colors.grey, fontSize: 14)),
                                  const SizedBox(height: 4),
                                  Text(
                                    "Name: ${data['Name'] != null && data['Name'].toString().isNotEmpty
                                        ? data['Name'][0].toUpperCase() + data['Name'].substring(1)
                                        : 'No Name'}",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "From: ${data['From'] != null && data['From'].toString().isNotEmpty
                                        ? data['From'][0].toUpperCase() + data['From'].substring(1)
                                        : 'No Name'}",
                                    style: const TextStyle( fontSize: 14, color: Colors.grey),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "Place: ${data['Place'] != null && data['Place'].toString().isNotEmpty
                                        ? data['Place'][0].toUpperCase() + data['Place'].substring(1)
                                        : 'No Name'}",
                                    style: const TextStyle( fontSize: 14, color: Colors.grey),
                                  ),
                                ],
                              ),
                              Positioned(
                                right: 0,
                                top: 0,
                                child: IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                  onPressed: () => _deleteEvent(docId),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _showAddEventDialog,
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildCardedTextField(
      TextEditingController controller,
      String label, {
        TextCapitalization textCapitalization = TextCapitalization.none,
        bool readOnly = false,
        VoidCallback? onTap,
        FocusNode? focusNode, // Add this line
      }) {
    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.green, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
        child: TextField(
          controller: controller,
          focusNode: focusNode, // Add this line
          textCapitalization: textCapitalization,
          readOnly: readOnly,
          onTap: onTap,
          style: const TextStyle(color: Colors.black),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(color: Colors.green),
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }
}