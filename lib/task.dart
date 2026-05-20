import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'bulletpointer.dart';
import 'adminhome.dart';
import 'app_side_drawer.dart';
import 'notification_service.dart';
import 'ownerdb.dart';

class TaskScreen extends StatefulWidget {
  const TaskScreen({super.key});

  @override
  State<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends State<TaskScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _entryDateController = TextEditingController();
  final TextEditingController _dueDateController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _reminderDateController = TextEditingController();
  Map<String, TextEditingController> _controllers = {};
  String? _selectedEmployee;
  String? _editingDocId;
  String _searchQuery = '';
  String? _selectedFrequency = "1"; // Default 1 time a day
  TimeOfDay? _selectedTime;
  bool canUpdate = true;
  bool _isSaving = false;
  String? _currentlyEditingId;

  CollectionReference get _taskCollection => FirebaseFirestore.instance
      .collection('owners')
      .doc(OwnerDB.currentOwner!['docId'])
      .collection('employeetask');

  CollectionReference get _employeeCollection => FirebaseFirestore.instance
      .collection('owners')
      .doc(OwnerDB.currentOwner!['docId'])
      .collection('employees');

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(seconds: 2), () {
      _runAutoCleanup();
    });
    _descriptionController.addListener(() {
      if (_descriptionController.text.isNotEmpty && !_descriptionController.text.startsWith('• ')) {
        _descriptionController.text = '• ' + _descriptionController.text;
        _descriptionController.selection = TextSelection.fromPosition(
            TextPosition(offset: _descriptionController.text.length));
      }
    });
  }
  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _entryDateController.dispose();
    _dueDateController.dispose();
    _searchController.dispose();
    super.dispose();
  }
  void _clearFields() {
    _titleController.clear();
    _descriptionController.clear();
    _dueDateController.clear();
    _entryDateController.text = DateFormat('yyyy-MM-dd').format(DateTime.now());
    _selectedEmployee = null;
    _editingDocId = null;
  }
  @override
  Widget build(BuildContext context) {
    final String? targetTaskId = ModalRoute.of(context)?.settings.arguments as String?;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.green.shade800,
        foregroundColor: Colors.white,
        title: Text('Task Manager', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      drawer: AppSideDrawer(role: OwnerDB.getLoggedInRole(), currentPage: "Task"),
      body: StreamBuilder<QuerySnapshot>(
        stream: _taskCollection.orderBy('updatedAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text("Error: ${snapshot.error}"));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.green));

          final allDocs = snapshot.data!.docs;

          // --- 1. FILTERING LOGIC ---
          final filteredDocs = allDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final title = (data['title'] ?? "").toString().toLowerCase();
            final emp = (data['assignedTo'] ?? "").toString().toLowerCase();
            return title.contains(_searchQuery.toLowerCase()) || emp.contains(_searchQuery.toLowerCase());
          }).toList();

          // Separate Simple Tasks (Quick Notes) from Professional Tasks
          final simpleTasks = filteredDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return data['isSimpleTask'] == true;
          }).toList();

          final activeTasks = filteredDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            // Safety check: if progress is null, default to 0.0
            final double progress = (data['progress'] ?? 0.0) is String
                ? (double.tryParse(data['progress'].toString()) ?? 0.0)
                : (data['progress'] ?? 0.0).toDouble();

            return progress < 1.0 && data['isSimpleTask'] != true;
          }).toList();

          final completedTasks = filteredDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            double progress = (data['progress'] ?? 0.0).toDouble();
            return progress >= 1.0 && data['isSimpleTask'] != true;
          }).toList();

          // --- 2. UI LAYOUT ---
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              _buildSearchHeader(), // Search bar

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatusGraph(allDocs),
                    const SizedBox(height: 20),

                    // --- NEW: SIMPLE TASKS GRID (3 per row) ---
                    if (simpleTasks.isNotEmpty) ...[
                      _buildSectionHeader("QUICK NOTES", Colors.orange.shade800),
                      const SizedBox(height: 10),
                      // Replace your GridView logic with this responsive version
                      LayoutBuilder(
                        builder: (context, constraints) {
                          // Determine number of columns based on width
                          int crossAxisCount = constraints.maxWidth < 600 ? 2 : (constraints.maxWidth < 900 ? 3 : 5);

                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 0.85, // Giving it a bit more vertical breathing room
                            ),
                            itemCount: simpleTasks.length,
                            itemBuilder: (context, index) {
                              final doc = simpleTasks[index];
                              final data = doc.data() as Map<String, dynamic>;
                              return _buildKeepNoteCard(doc, data);
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 25),
                    ],

                    // --- PROFESSIONAL TASKS ---
                    if (activeTasks.isNotEmpty) ...[
                      _buildSectionHeader("CONTINUE TASKS", Colors.blue.shade800),
                      ...activeTasks.map((doc) => _buildTaskCard(doc)).toList(),
                    ],

                    if (completedTasks.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _buildSectionHeader("COMPLETED (Archive)", Colors.green.shade800),
                      ...completedTasks.map((doc) => Opacity(
                          opacity: 0.7,
                          child: _buildTaskCard(doc)
                      )).toList(),
                    ],
                    const SizedBox(height: 120),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.green.shade800,
        onPressed: () => _showTaskTypeSelection(),
        label: const Text("Add Task", style: TextStyle(color: Colors.white)),
        icon: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
    );
  }
  Future<void> _saveTask({DocumentSnapshot? doc}) async {
    // Use the ID from the doc if editing, otherwise generate a new one
    final String docId = doc?.id ?? _editingDocId ?? _taskCollection.doc().id;

    if (_titleController.text.isEmpty || _selectedEmployee == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Title and Assignment are required")),
      );
      return;
    }

    final bool isUpdating = doc != null || _editingDocId != null;

    // 1. Calculate the NEW alarm time from the controllers
    DateTime? alarmTime;
    if (_reminderDateController.text.isNotEmpty && _selectedTime != null) {
      try {
        DateTime date = DateFormat('yyyy-MM-dd').parse(_reminderDateController.text);
        alarmTime = DateTime(
            date.year,
            date.month,
            date.day,
            _selectedTime!.hour,
            _selectedTime!.minute
        );
      } catch (e) {
        debugPrint("Reminder Date Parsing Error: $e");
      }
    }

    final data = {
      'title': _titleController.text.trim(),
      'description': _descriptionController.text.trim(),
      'entryDate': _entryDateController.text.trim(),
      'dueDate': _dueDateController.text.trim(),
      'assignedTo': _selectedEmployee,
      'reminderDate': _reminderDateController.text.trim(),
      'reminderTime': _selectedTime != null ? "${_selectedTime!.hour}:${_selectedTime!.minute}" : null,
      'reminderAt': alarmTime != null ? Timestamp.fromDate(alarmTime) : null,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      // 2. IMPORTANT: Cancel the previous notification before scheduling the new one
      // Using .abs() ensures a positive integer ID
      int notificationId = docId.hashCode.abs();
      await NotificationService.cancelNotification(notificationId);

      if (isUpdating) {
        await _taskCollection.doc(docId).update(data);
      } else {
        data['createdAt'] = FieldValue.serverTimestamp();
        data['status'] = 'Pending';
        await _taskCollection.doc(docId).set(data);
      }

      // 3. Schedule the NEW notification (replaces the 3am with 4am)
      if (alarmTime != null && alarmTime.isAfter(DateTime.now())) {
        await NotificationService.scheduleNotification(
          id: notificationId,
          title: "📌 Task Reminder",
          body: "Task: ${_titleController.text.trim()}",
          scheduledTime: alarmTime,
          taskId: docId,
        );
        debugPrint("Notification set for: $alarmTime");
      }

      // 4. UI Cleanup
      if (mounted) {
        setState(() => _editingDocId = null);
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isUpdating ? "Task Updated" : "Task Created"),
            backgroundColor: Colors.green.shade800,
          ),
        );
      }
    } catch (e) {
      debugPrint("Firestore Save Error: $e");
    }
  }
  void _showTaskTypeSelection() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Select Task Type",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.green.shade900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // OPTION 1: Professional Task
            ListTile(
              leading: Icon(Icons.gavel, color: Colors.green.shade800),
              title: const Text("Professional Task"),
              subtitle: const Text("Full case details, court info, etc."),
              onTap: () {
                Navigator.pop(context); // Close selection dialog
                _showAddEditDialog();   // Call your existing full dialog
              },
            ),
            const Divider(),
            // OPTION 2: Simple Task
            ListTile(
              leading: Icon(Icons.assignment, color: Colors.blue.shade700),
              title: const Text("Simple Task"),
              subtitle: const Text("Quick title, details, and assignment."),
              onTap: () {
                Navigator.pop(context); // Close selection dialog
                _showSimpleTaskDialog(); // Call the new simple dialog
              },
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildKeepNoteCard(DocumentSnapshot doc, Map<String, dynamic> data) {
    final bool isEditing = _currentlyEditingId == doc.id;
    final int colorIndex = data['noteColor'] ?? 0;
    final List<Color> cardColors = [
      Colors.blue.shade50, Colors.red.shade50, Colors.green.shade50,
      Colors.orange.shade50, Colors.purple.shade50, Colors.teal.shade50,
    ];

    final List<Color> headerColors = [
      Colors.blue.shade700, Colors.red.shade700, Colors.green.shade700,
      Colors.orange.shade700, Colors.purple.shade700, Colors.teal.shade700,
    ];

    final TextEditingController titleCont = TextEditingController(text: data['title'] ?? "");
   // final TextEditingController descCont = TextEditingController(text: data['description'] ?? "• ");
    // Instead of creating a new controller every time:
    final TextEditingController descCont = _controllers.putIfAbsent(
        doc.id,
            () => TextEditingController(text: data['description'] ?? "• ")
    );
    return GestureDetector(
      onTap: () => setState(() => _currentlyEditingId = isEditing ? null : doc.id),
      child: Container(
        decoration: BoxDecoration(
          color: cardColors[colorIndex],
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: headerColors[colorIndex].withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- HEADER ---
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: headerColors[colorIndex]),
                child: Text(
                  (data['title'] ?? "NEW TASK").toUpperCase(),
                  style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(left: 10, top: 8),
                child: Text("DESCRIPTION", style: TextStyle(fontWeight: FontWeight.bold, color: headerColors[colorIndex])),
              ),

              // --- THE INTERACTIVE DESCRIPTION SECTION ---
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: isEditing
                      ? Stack(
                    children: [
                      // 1. YOUR ORIGINAL TEXTFIELD (No changes to your UI)
                      TextField(
                        controller: descCont,
                        maxLines: null,
                        style: GoogleFonts.poppins(fontSize: 12, height: 2.2),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.only(right: 40),
                        ),
                        onChanged: (val) {
                          // Keep the data map in sync with what you type
                          data['description'] = val;
                          if (val.isEmpty) descCont.text = "• ";
                          else if (val.endsWith('\n')) descCont.text = val + "• ";

                          descCont.selection = TextSelection.fromPosition(
                              TextPosition(offset: descCont.text.length));
                        },
                      ),

                      // 2. THE DELETE OVERLAY
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Column(
                          children: descCont.text.split('\n').asMap().entries.map((entry) {
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque, // Ensures the click is caught
                              onTap: () {
                                // 1. Get the current text directly from the controller
                                List<String> lines = descCont.text.split('\n');

                                if (lines.length > entry.key) {
                                  lines.removeAt(entry.key); // Remove the line
                                }

                                // 2. Prepare the updated string
                                String updatedText = lines.isNotEmpty ? lines.join('\n') : "• ";

                                setState(() {
                                  // 3. Update the data source FIRST so the rebuild sees the change
                                  data['description'] = updatedText;

                                  // 4. Force the controller to match the new text
                                  descCont.text = updatedText;

                                  // 5. Keep the cursor at the end so it doesn't jump to the start
                                  descCont.selection = TextSelection.fromPosition(
                                      TextPosition(offset: descCont.text.length));
                                });
                              },
                              child: Container(
                                height: 26.4, // Matches your 12 * 2.2 height perfectly
                                width: 35,
                                alignment: Alignment.centerRight,
                                child: const Icon(Icons.remove_circle, color: Colors.red, size: 16),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  )
                      : Text(
                    data['description'] ?? "",
                    style: GoogleFonts.poppins(fontSize: 15, height: 1.5, color: Colors.black87),
                  ),
                ),
              ),

              // --- FOOTER ---
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(data['assignedTo'] ?? "Admin", style: GoogleFonts.poppins(fontSize: 9)),
                    if (isEditing)
                      InkWell(
                        onTap: () {
                          _saveSimpleTask(titleCont.text, descCont.text, data['assignedTo'], docId: doc.id, colorIndex: colorIndex);
                          setState(() => _currentlyEditingId = null);
                        },
                        child: const Icon(Icons.check_circle, color: Colors.green, size: 24),
                      )
                    else
                      Row(
                        children: [
                          InkWell(onTap: () => _generateSimpleTaskPDF(data), child: Icon(Icons.picture_as_pdf, color: headerColors[colorIndex], size: 18)),
                          const SizedBox(width: 12),
                          InkWell(onTap: () => _confirmDelete(doc.id), child: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent, size: 18)),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  void _showSimpleTaskDialog({DocumentSnapshot? doc}) {
    final data = doc?.data() as Map<String, dynamic>?;

    final TextEditingController titleController =
    TextEditingController(text: data?['title'] ?? "");

    // Initialize details. If empty, start with a bullet.
    String initialText = data?['description'] ?? "• ";
    final TextEditingController detailsController =
    TextEditingController(text: initialText);

    // Logic to handle automatic bullets on new lines
    detailsController.addListener(() {
      String text = detailsController.text;

      // If the user clears the box, put the first bullet back
      if (text.isEmpty) {
        detailsController.text = "• ";
        detailsController.selection = TextSelection.fromPosition(
            TextPosition(offset: detailsController.text.length));
        return;
      }

      // If the last character is a newline, append a bullet automatically
      if (text.endsWith('\n')) {
        detailsController.text = text + "• ";
        detailsController.selection = TextSelection.fromPosition(
            TextPosition(offset: detailsController.text.length));
      }
    });

    String? selectedEmployee = data?['assignedTo'] ??
        (OwnerDB.currentEmployee?['name'] ?? OwnerDB.currentOwner?['name']);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Text(doc == null ? "New Simple Task" : "Edit Simple Task"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: "Task Title"),
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: detailsController,
                  maxLines: 5, // Increased height for better list visibility
                  keyboardType: TextInputType.multiline,
                  decoration: const InputDecoration(
                      labelText: "Details (Bulleted List)",
                      border: OutlineInputBorder(),
                      hintText: "Enter task steps..."
                  ),
                ),
                const SizedBox(height: 15),

                FutureBuilder<QuerySnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('owners')
                      .doc(OwnerDB.currentOwner?['docId'] ?? OwnerDB.currentEmployee?['ownerId'])
                      .collection('employees')
                      .get(),
                  builder: (context, snapshot) {
                    List<String> employees = ["Admin"];
                    if (snapshot.hasData) {
                      for (var d in snapshot.data!.docs) {
                        employees.add(d['name']);
                      }
                    }

                    return DropdownButtonFormField<String>(
                      value: employees.contains(selectedEmployee) ? selectedEmployee : employees.first,
                      decoration: const InputDecoration(labelText: "Assign To"),
                      items: employees.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                      onChanged: (val) => setModalState(() => selectedEmployee = val),
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade800),
              onPressed: () {
                if (titleController.text.isNotEmpty) {
                  _saveSimpleTask(
                      titleController.text,
                      detailsController.text,
                      selectedEmployee!,
                      docId: doc?.id
                  );
                  Navigator.pop(context);
                }
              },
              child: Text(doc == null ? "Save Task" : "Update Task",
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
  void _saveSimpleTask(String title, String details, String assigned, {String? docId, int colorIndex = 0}) async {
    final String? ownerId = OwnerDB.currentOwner?['docId'] ?? OwnerDB.currentEmployee?['ownerId'];

    if (ownerId == null) return;

    final Map<String, dynamic> taskData = {
      'title': title.trim(),
      'description': details.trim(),
      'assignedTo': assigned,
      'noteColor': colorIndex,
      'isSimpleTask': true, // Keep this to distinguish from Professional tasks
      'progress': 0.0,      // Required for your active/completed filter
      'status': 'Pending',
      'updatedAt': FieldValue.serverTimestamp(),
      'date': DateTime.now().toIso8601String().split('T')[0],
    };

    try {
      // UPDATED: Points to 'employeetask'
      final collectionRef = FirebaseFirestore.instance
          .collection('owners')
          .doc(ownerId)
          .collection('employeetask');

      if (docId != null) {
        await collectionRef.doc(docId).update(taskData);
      } else {
        await collectionRef.add(taskData);
      }
      debugPrint("✅ Saved to employeetask successfully!");
    } catch (e) {
      debugPrint("❌ Firestore Error: $e");
    }
  }
  Future<void> _showAddEditDialog({DocumentSnapshot? doc}) async {
    String ownerName = OwnerDB.currentOwner?['name'] ?? "Owner (Me)";
    setState(() {
      _editingDocId = doc?.id; // Store the ID (will be null if creating new)
    });
    // 1. PRE-LOAD DATA (Before showing the dialog)
    if (doc != null) {
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      _titleController.text = data['title'] ?? "";
      _descriptionController.text = data['description'] ?? "";
      _entryDateController.text = data['entryDate'] ?? "";
      _dueDateController.text = data['dueDate'] ?? "";
      _selectedEmployee = data['assignedTo'];
      _selectedTime = data['reminderTime'] != null
          ? TimeOfDay(
          hour: int.parse(data['reminderTime'].split(":")[0]),
          minute: int.parse(data['reminderTime'].split(":")[1]))
          : null;
    } else {
      _clearFields();
      _selectedEmployee = ownerName;
      _entryDateController.text = DateFormat('yyyy-MM-dd').format(DateTime.now());
    }

    // 2. SHOW STYLISH GENERAL DIALOG (Blur + Slide Up)
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, anim1, anim2) => const SizedBox(),
      transitionBuilder: (context, a1, a2, child) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5 * a1.value, sigmaY: 5 * a1.value),
          child: FadeTransition(
            opacity: a1,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(a1),
              child: _buildTaskDialogContent(doc, ownerName),
            ),
          ),
        );
      },
    );
  }
  Future<void> _generateSimpleTaskPDF(Map<String, dynamic> data) async {
    String displayFirmName = "LEGAL ASSOCIATES";

    // 1. Fetch Firm Name (Same logic as your professional task)
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        var ownerDoc = await FirebaseFirestore.instance.collection('owners').doc(user.uid).get();
        if (!ownerDoc.exists) {
          ownerDoc = await FirebaseFirestore.instance.collection('owners').doc(user.email).get();
        }
        if (ownerDoc.exists && ownerDoc.data() != null) {
          displayFirmName = ownerDoc.data()!['firmName'] ?? "LEGAL ASSOCIATES";
        }
      }
    } catch (e) {
      debugPrint("PDF Fetch Error: $e");
    }

    final pdf = pw.Document();

    // 2. Load Unicode Font to handle "•" bullets
    final font = await PdfGoogleFonts.poppinsRegular();
    final boldFont = await PdfGoogleFonts.poppinsBold();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) => [
          // --- FIRM LETTERHEAD ---
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(displayFirmName.toUpperCase(),
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 22,
                          color: PdfColors.blue900, // Different color to distinguish "Simple" vs "Pro"
                        )),
                    pw.SizedBox(height: 2),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text("DATE: ${DateFormat('dd-MM-yyyy').format(DateTime.now())}",
                        style: pw.TextStyle(font: font, fontSize: 10)),
                    pw.Text("STATUS: INTERNAL",
                        style: pw.TextStyle(font: boldFont, fontSize: 8, color: PdfColors.grey500)),
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 20),

          // --- SIMPLE TASK DATA TABLE ---
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(120),
              1: const pw.FlexColumnWidth(),
            },
            children: [
              // Title Row
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("TASK TITLE", style: pw.TextStyle(font: boldFont, fontSize: 10))),
                pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(data['title']?.toString().toUpperCase() ?? "N/A", style: pw.TextStyle(font: font))),
              ]),
              // Assigned To Row
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("ASSIGNED TO", style: pw.TextStyle(font: boldFont, fontSize: 10))),
                pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(data['assignedTo'] ?? "Admin", style: pw.TextStyle(font: font))),
              ]),
              // Description Row (Handles the multi-line bullets)
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text("DETAILS / LIST", style: pw.TextStyle(font: boldFont, fontSize: 10))),
                pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                        data['description'] ?? "No details provided.",
                        style: pw.TextStyle(font: font, fontSize: 11, lineSpacing: 3)
                    )
                ),
              ]),
            ],
          ),

          pw.SizedBox(height: 40),

          // --- FOOTER SIGNATURE LINE ---
          pw.Divider(color: PdfColors.grey300),

        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: "SimpleTask_${data['title'] ?? 'Export'}",
    );
  }
  void _confirmMarkAsDone(String docId, String title) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Complete Task?"),
        content: Text("Are you sure you want to mark '$title' as 100% complete?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("No")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () {
              _updateTaskProgress(docId, 1.0);

              // DYNAMIC COMMENT: Use the actual user's name instead of hardcoded "Owner"
              String userName = OwnerDB.currentOwner?['name'] ?? "User";
              _addComment(docId, "✅ Task marked as completed by $userName.");

              Navigator.pop(context);
            },
            child: const Text("Yes, Done", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  void _updateTaskProgress(String docId, double newProgress) async {
    try {
      // 1. Validate Owner Data exists
      if (OwnerDB.currentOwner == null || OwnerDB.currentOwner!['docId'] == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Error: Owner session expired. Please log in again."))
        );
        return;
      }
      String autoStatus = (newProgress >= 1.0) ? "Complete" : "In Progress";

      Map<String, dynamic> updateData = {
        'progress': newProgress,
        'status': autoStatus,
        'lastUpdated': DateTime.now().toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (newProgress >= 1.0) {
        updateData['completedAt'] = FieldValue.serverTimestamp();
      } else {
        updateData['completedAt'] = FieldValue.delete();
      }

      await _taskCollection.doc(docId).update(updateData);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Progress updated successfully"))
      );

    } catch (e) {
      print("Firestore Update Error: $e"); // Helpful for debugging in console
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to update: $e"))
      );
    }
  }
  Widget _buildDateChip(String label, String value, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min, // Keep this small
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            // Wrap text in Flexible to prevent it from pushing the dialog boundaries
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  Text(value, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildSectionHeader(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 5),
      child: Text(title, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: color, letterSpacing: 1.1)),
    );
  }
  Widget _buildTaskCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final bool isSimple = data['isSimpleTask'] == true;
    double progressValue = (data['progress'] ?? 0.0).toDouble();

    // If it's a Simple Task, show the Google Keep style Note
    if (isSimple) {
      return _buildKeepNoteCard(doc, data);
    }

    // Otherwise, return your existing Professional ExpansionTile (Your original code)
    return _buildProfessionalTaskCard(doc, data, progressValue);
  }
  Widget _buildProfessionalTaskCard(DocumentSnapshot doc, Map<String, dynamic> data, double progressValue) {
    final data = doc.data() as Map<String, dynamic>;
    double progressValue = (data['progress'] ?? 0.0).toDouble();

    // Date Formatting
    String formattedTime = "No updates";
    if (data['lastUpdated'] != null && data['lastUpdated'] is String) {
      try {
        formattedTime = DateFormat('dd MMM, hh:mm a').format(DateTime.parse(data['lastUpdated']));
      } catch (e) { formattedTime = "Update pending"; }
    }

    // Deletion Countdown Logic
    String deletionLabel = "";
    if (data['completedAt'] != null && progressValue == 1.0) {
      DateTime compDate = (data['completedAt'] as Timestamp).toDate();
      int daysLeft = 7 - DateTime.now().difference(compDate).inDays;
      deletionLabel = daysLeft > 0 ? "🗑 Deleting in $daysLeft days" : "🗑 Deleting soon";
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.grey.shade100, blurRadius: 10, offset: const Offset(0, 5))],
        border: Border(
          right: BorderSide(color: progressValue == 1.0 ? Colors.green.shade800 : Colors.blue.shade800, width: 5),
          left: BorderSide(color: progressValue == 1.0 ? Colors.green.shade800 : Colors.blue.shade800, width: 5),
        ),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
        title: Text(
          (data['title']?.toString() ?? "Untitled").toUpperCase(),
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Created: ${data['entryDate']} | Due: ${data['dueDate'] ?? 'None'}", style: const TextStyle(fontSize: 11)),
            if (deletionLabel.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(deletionLabel, style: const TextStyle(fontSize: 10, color: Colors.redAccent, fontWeight: FontWeight.bold)),
              ),
            const SizedBox(height: 8),
            _buildSmoothProgressBar(progressValue, formattedTime),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(Icons.person, size: 14, color: Colors.green.shade800),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        "Assigned To: ${data['assignedTo'] ?? 'Unassigned'}",
                        // Setting maxLines to 2 allows the name to wrap if it's too long
                        maxLines: 2,
                        // overflow: TextOverflow.ellipsis adds '...' if it exceeds 2 lines
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                          color: Colors.green.shade800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                          color: progressValue == 1.0 ? Colors.green.shade50 : Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text(progressValue == 1.0 ? "COMPLETED" : "IN PROGRESS",
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: progressValue == 1.0 ? Colors.green : Colors.blue)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(data['description'] ?? "No description provided.", style: GoogleFonts.poppins(color: Colors.black54, fontSize: 13)),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _generatePdf(data, doc.id),
                        icon: const Icon(Icons.picture_as_pdf, size: 18),
                        label: const Text("PDF", style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade800,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    if (progressValue < 1.0)
                      IconButton(icon: const Icon(Icons.check_circle_outline, color: Colors.green),
                          onPressed: () => _confirmMarkAsDone(doc.id, data['title'])),
                    IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showAddEditDialog(doc: doc)),
                    IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _confirmDelete(doc.id)),
                  ],
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
  Future<void> _generatePdf(Map<String, dynamic> data, String docId) async {
    String displayFirmName = "LEGAL ASSOCIATES"; // Fallback name

    try {
      // 1. Get current user
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        // 2. Try fetching by UID first (Standard practice)
        var ownerDoc = await FirebaseFirestore.instance
            .collection('owners')
            .doc(user.uid)
            .get();

        // 3. If UID doesn't work, try fetching by Email (Back-up)
        if (!ownerDoc.exists) {
          ownerDoc = await FirebaseFirestore.instance
              .collection('owners')
              .doc(user.email)
              .get();
        }

        if (ownerDoc.exists && ownerDoc.data() != null) {
          // Use the exact key from your database
          displayFirmName = ownerDoc.data()!['firmName'] ?? "LEGAL ASSOCIATES";
          debugPrint("SUCCESS: Found Firm Name: $displayFirmName");
        } else {
          debugPrint("DEBUG: No owner document found for UID or Email");
        }
      }
    } catch (e) {
      debugPrint("PDF Fetch Error: $e");
    }



    final pdf = pw.Document();

    pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) => [
          // --- FIRM LETTERHEAD ---
          pw.Header(
          level: 0,
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Center(
                child:
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(displayFirmName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green900,
                      )),
                  pw.SizedBox(height: 2),
                  pw.Text("Task Status Report",
                      style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700,)),
                ],
              ),),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text("DATE: ${DateFormat('dd-MM-yyyy').format(DateTime.now())}"),
                     // pw.Text("REF: ${docId.substring(0, 5).toUpperCase()}", style: const pw.TextStyle(fontSize: 9)),
                    ],
                  ),
                ],
          ),
          ),
          // Task Info Table
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            children: [
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text("Task Name:")),
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(data['title'] ?? "N/A", style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
              ]),
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text("Current Progress:")),
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text("${((data['progress'] ?? 0.0) * 100).toInt()}%")),
              ]),
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text("Task Details:")),
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(data['description'].toString() ?? "N/A", style: pw.TextStyle(fontWeight: pw.FontWeight.normal))),
              ]),
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text("Due Date:")),
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(data['dueDate'] ?? "N/A", style: pw.TextStyle(fontWeight: pw.FontWeight.normal))),
              ]),
            ],
          ),

          pw.SizedBox(height: 25),

          // Progress Bar Visual
          pw.Text("PROGRESS VISUALIZATION", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 10),
          pw.Stack(
            children: [
              pw.Container(height: 15, width: double.infinity, color: PdfColors.grey200),
              pw.Container(
                height: 15,
                width: (data['progress'] ?? 0.0) * 480, // Fills bar
                color: PdfColors.green700,
              ),
            ],
          ),
          pw.SizedBox(height: 20),

          // Comments Section
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }
  Widget _buildSmoothProgressBar(double progress, String lastUpdate) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text("PROGRESS", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
            Text("${(progress * 100).toInt()}%",
                style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: progress == 1.0 ? Colors.green : Colors.blue)),
          ],
        ),
        const SizedBox(height: 5),
        Stack(
          children: [
            // The background track
            Container(
              height: 8,
              width: double.infinity,
              decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(10)),
            ),
            // The animated fill
            AnimatedContainer(
              duration: const Duration(milliseconds: 800), // Makes it smooth
              curve: Curves.easeInOut,
              height: 8,
              // This calculates the width of the green/blue bar based on progress
              width: (MediaQuery.of(context).size.width - 60) * progress,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: LinearGradient(
                  colors: progress == 1.0
                      ? [Colors.green.shade400, Colors.green.shade700]
                      : [Colors.blue.shade400, Colors.indigo.shade600],
                ),
                boxShadow: [
                  BoxShadow(
                    color: (progress == 1.0 ? Colors.green : Colors.blue).withOpacity(0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerRight,
          child: Text("Last active: $lastUpdate",
              style: const TextStyle(fontSize: 9, fontStyle: FontStyle.italic, color: Colors.grey)),
        ),
      ],
    );
  }
  Widget _buildSearchHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
      decoration: BoxDecoration(
        color: Colors.green.shade800,
        borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _searchQuery = v.toLowerCase()),
        decoration: InputDecoration(
          hintText: "Search tasks...",
          prefixIcon: const Icon(Icons.search, color: Colors.green),
          fillColor: Colors.white,
          filled: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
        ),
      ),
    );
  }
  void _confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete Task?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              try {
                // 1️⃣ Cancel the scheduled notification
                await NotificationService.cancelNotification(id.hashCode);

                // 2️⃣ Delete the Firestore document
                await _taskCollection.doc(id).delete();

                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Task deleted!")),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Error deleting task: $e")),
                );
              }
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  void _runAutoCleanup() async {
    try {
      final DateTime sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));

      // Using 'status' is often more reliable than double precision matching
      final expiredTasks = await _taskCollection
          .where('status', isEqualTo: 'Complete')
          .where('completedAt', isLessThan: Timestamp.fromDate(sevenDaysAgo))
          .get();

      if (expiredTasks.docs.isEmpty) {
        debugPrint("Cleanup: No expired tasks found.");
        return;
      }

      // Use a WriteBatch for better performance if deleting many tasks
      WriteBatch batch = FirebaseFirestore.instance.batch();

      for (var doc in expiredTasks.docs) {
        batch.delete(doc.reference);
        debugPrint("Cleanup: Queued ${doc.id} for deletion");
      }

      await batch.commit();
      debugPrint("Cleanup: Successfully deleted ${expiredTasks.docs.length} tasks.");

    } catch (e) {
      debugPrint("Cleanup Error: $e");
      // If you see an error about "Query requires an index", follow the link in the console!
    }
  }
  Widget _buildDialogField(String label, TextEditingController controller, IconData icon) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
  Widget _buildTaskDialogContent(DocumentSnapshot? doc, String ownerName) {
    return StatefulBuilder(
      builder: (context, setDialogState) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
          title: Row(
            children: [
              Icon(Icons.assignment_turned_in, color: Colors.green.shade800),
              const SizedBox(width: 10),
              Text(doc == null ? "New Task" : "Edit Task",
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
            ],
          ),
          content: Stack(
            alignment: Alignment.center,
            children: [
              IgnorePointer(
                ignoring: _isSaving,
                child: Opacity(
                  opacity: _isSaving ? 0.5 : 1.0,
                  child: SizedBox(
                    // Fixed width for Web/Mobile consistency to prevent layout crashes
                    width: MediaQuery.of(context).size.width > 600 ? 450 : MediaQuery.of(context).size.width * 0.9,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildDialogField("Task Title", _titleController, Icons.title),
                          const SizedBox(height: 15),

                          // Row 1: Entry & Due Date
                          Row(
                            children: [
                              Expanded(
                                child: _buildDateChip("Entry", _entryDateController.text, Icons.calendar_today, Colors.blue, () async {
                                  DateTime? picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2030));
                                  if (picked != null) setDialogState(() => _entryDateController.text = DateFormat('yyyy-MM-dd').format(picked));
                                }),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildDateChip("Due Date", _dueDateController.text, Icons.event_busy, Colors.red, () async {
                                  DateTime? picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2030));
                                  if (picked != null) setDialogState(() => _dueDateController.text = DateFormat('yyyy-MM-dd').format(picked));
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 15),

                          // Row 2:  (Employee)
                          StreamBuilder<QuerySnapshot>(
                            stream: _employeeCollection.snapshots(),
                            builder: (context, snapshot) {
                              List<String> items = [ownerName];
                              if (snapshot.hasData) items.addAll(snapshot.data!.docs.map((e) => e['name'].toString()));
                              return DropdownButtonFormField<String>(
                                isExpanded: true,
                                value: items.contains(_selectedEmployee) ? _selectedEmployee : ownerName,
                                decoration: InputDecoration(
                                  labelText: "Assigned To",
                                  prefixIcon: const Icon(Icons.person, color: Colors.green),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                                ),
                                items: items.map((e) => DropdownMenuItem(value: e, child: Text(e == ownerName ? "Assign to Me" : e))).toList(),
                                onChanged: (val) => setDialogState(() => _selectedEmployee = val),
                              );
                            },
                          ),
                          const SizedBox(height: 15),

                          // Row 3: Reminder Date & Reminder Time
                          Row(
                            children: [
                              // Corrected: Using Expanded so it fits inside the Row
                              Expanded(
                                child: _buildDateChip(
                                    "Alert Date",
                                    _reminderDateController.text.isEmpty ? "Select Date" : _reminderDateController.text,
                                    Icons.notification_important,
                                    Colors.orange,
                                        () async {
                                      DateTime? picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2030));
                                      if (picked != null) {
                                        setDialogState(() => _reminderDateController.text = DateFormat('yyyy-MM-dd').format(picked));
                                      }
                                    }
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildDateChip(
                                    "Alert Time",
                                    _selectedTime == null ? "Set Time" : _selectedTime!.format(context),
                                    Icons.alarm,
                                    Colors.orange,
                                        () async {
                                      TimeOfDay? picked = await showTimePicker(context: context, initialTime: _selectedTime ?? TimeOfDay.now());
                                      if (picked != null) setDialogState(() => _selectedTime = picked);
                                    }
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 15),

                          // Description
                          TextField(
                            controller: _descriptionController,
                            maxLines: 5, // Reduced from 10 to fit better on screens
                            inputFormatters: [BulletPointFormatter()],
                            decoration: InputDecoration(
                              hintText: "Enter task details...",
                              fillColor: Colors.grey.shade100,
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_isSaving)
                const Center(child: CircularProgressIndicator(color: Colors.green)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade800,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
              ),
              onPressed: _isSaving ? null : () async {
                setDialogState(() => _isSaving = true);
                await _saveTask(doc: doc);
                if (mounted) {
                  setDialogState(() => _isSaving = false);
                }
              },
              child: _isSaving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(doc == null ? "Create Task" : "Update Task", style: const TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
  Widget _buildStatusGraph(List<QueryDocumentSnapshot> allDocs) {
    int total = allDocs.length;
    int completed = allDocs.where((d) => ((d.data() as Map<String, dynamic>)['progress'] ?? 0.0) >= 1.0).length;
    int ongoing = total - completed;
    double successRate = total == 0 ? 0 : completed / total;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.green.shade800),
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [BoxShadow(color: Colors.green.shade800.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: successRate),
            duration: const Duration(milliseconds: 1500),
            builder: (context, value, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(size: const Size(80, 80), painter: MyDonutPainter(percentage: value, activeColor: Colors.green.shade700, backgroundColor: Colors.green.shade50)),
                  Text("${(value * 100).toInt()}%", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              );
            },
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text("Ongoing: $ongoing", style: GoogleFonts.poppins(color: Colors.orange, fontWeight: FontWeight.bold)),
              Text("Completed: $completed", style: GoogleFonts.poppins(color: Colors.green, fontWeight: FontWeight.bold)),
              Text("Total: $total", style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }
  void _addComment(String taskId, String text) async {
    if (text.trim().isEmpty) return;

    // Use the specific owner name or "Owner" as the sender
    String senderName = OwnerDB.currentOwner?['name'] ?? "Owner";

    await _taskCollection.doc(taskId).collection('comments').add({
      'text': text,
      'sender': senderName,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }
}