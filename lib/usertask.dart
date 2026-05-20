import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:confetti/confetti.dart';
import 'package:dailydiaryfirebase/app_side_drawer.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'app_state_handler.dart';
import 'ownerdb.dart';
import 'package:pdf/pdf.dart'; // <--- This provides PdfColors directly
import 'package:pdf/widgets.dart' as pw; // <--- This provides pw.Document, pw.Text, etc.
import 'package:printing/printing.dart';

class UserTaskScreen extends StatefulWidget {
  const UserTaskScreen({super.key});

  @override
  State<UserTaskScreen> createState() => _UserTaskScreenState();
}

class _UserTaskScreenState extends State<UserTaskScreen> {
  CollectionReference? tasksCollection;
  bool isInitialized = false;
  String currentUserName = "";
  DateTime selectedDay = DateTime.now();
  DateTime focusedDay = DateTime.now();
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _setupDatabasePath();
    _confettiController = ConfettiController(duration: const Duration(seconds: 2));
    _saveCurrentLocation();
  }
  void _saveCurrentLocation() async {
    await AppMemory.saveLastPage("UserTask"); // Change string per screen
    debugPrint("STICKY SAVE: UserTask");
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  void _setupDatabasePath() {
    final String? ownerId = OwnerDB.currentOwner?['docId'];
    final String? empName = OwnerDB.currentEmployee?['name'];
    final String? ownerName = OwnerDB.currentOwner?['name'];

    if (ownerId != null) {
      setState(() {
        tasksCollection = FirebaseFirestore.instance
            .collection('owners')
            .doc(ownerId)
            .collection('employeetask');

        currentUserName = (empName ?? ownerName ?? "User").toString().trim();
        isInitialized = true;
      });
    }
  }

  // Helper for Status Colors
  Color _getStatusColor(double progress) {
    if (progress >= 1.0) return Colors.green.shade600;
    if (progress > 0.0) return Colors.blue.shade600;
    return Colors.orange.shade600;
  }

  @override
  Widget build(BuildContext context) {
    if (!isInitialized || tasksCollection == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Scaffold(
          backgroundColor: const Color(0xFFF8F9FA), // Soft professional grey
          drawer: AppSideDrawer(
            role: OwnerDB.currentEmployee != null ? "Associate" : "Owner",
            currentPage: "Task",
          ),
          appBar: AppBar(
            title: Text("Tasks Files", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            backgroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            foregroundColor: Colors.green.shade900,
            actions: [
              IconButton(icon: const Icon(Icons.analytics_outlined), onPressed: () => _showPerformanceReport()),
            ],
          ),
          body: StreamBuilder<QuerySnapshot>(
            stream: tasksCollection!.snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

              final allDocs = snapshot.data!.docs;
              final markers = _getCalendarMarkers(allDocs);
              final dayTasks = allDocs.where((doc) => _shouldShowTask(doc.data() as Map<String, dynamic>, selectedDay)).toList();

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // 1. STATS DASHBOARD
                  SliverToBoxAdapter(child: _buildQuickStats(allDocs)),

                  // 2. CALENDAR CARD
                  SliverToBoxAdapter(
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
                      ),
                      child: TableCalendar(
                        firstDay: DateTime(2024),
                        lastDay: DateTime(2030),
                        focusedDay: focusedDay,
                        rowHeight: 42,
                        selectedDayPredicate: (day) => isSameDay(selectedDay, day),
                        eventLoader: (day) => markers[DateTime(day.year, day.month, day.day)] ?? [],
                        onDaySelected: (sel, foc) => setState(() { selectedDay = sel; focusedDay = foc; }),
                        calendarStyle: CalendarStyle(
                          todayDecoration: BoxDecoration(color: Colors.green.shade100, shape: BoxShape.circle),
                          selectedDecoration: BoxDecoration(color: Colors.green.shade800, shape: BoxShape.circle),
                          markerDecoration: BoxDecoration(color: Colors.orange.shade700, shape: BoxShape.circle),
                          outsideDaysVisible: false,
                        ),
                        headerStyle: HeaderStyle(
                          formatButtonVisible: false,
                          titleCentered: true,
                          titleTextStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),

                  // 3. TASK LIST HEADER
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      child: Text("Agenda: ${DateFormat('MMMM d').format(selectedDay)}",
                          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                  ),

                  // 4. ANIMATED TASK ITEMS
                  dayTasks.isEmpty
                      ? SliverToBoxAdapter(child: _buildEmptyView())
                      : SliverList(
                    delegate: SliverChildBuilderDelegate((context, i) {
                      final data = dayTasks[i].data() as Map<String, dynamic>;
                      double prog = 0.0;
                      var rawProgress = data['progress'];

                      if (rawProgress != null) {
                        if (rawProgress is num) {
                          prog = rawProgress.toDouble();
                        } else {
                          prog = double.tryParse(rawProgress.toString()) ?? 0.0;
                        }
                      }

// Final clamp to ensure it's not like 1.5 or -0.1
                      prog = prog.clamp(0.0, 1.0);

                      return TweenAnimationBuilder(
                        duration: Duration(milliseconds: 300 + (i * 100)),
                        tween: Tween<double>(begin: 0, end: 1),
                        builder: (context, double value, child) {
                          return Opacity(
                            opacity: value,
                            child: Transform.translate(
                              offset: Offset(0, 30 * (1 - value)),
                              child: _buildTaskCard(data, dayTasks[i].id, prog),
                            ),
                          );
                        },
                      );
                    }, childCount: dayTasks.length),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              );
            },
          ),
        ),
        ConfettiWidget(
          confettiController: _confettiController,
          blastDirectionality: BlastDirectionality.explosive,
          shouldLoop: false,
          colors: const [Colors.green, Colors.blue, Colors.orange, Colors.yellow],
        ),
      ],
    );
  }

  // NEW: Professional Stats Header
  Widget _buildQuickStats(List<QueryDocumentSnapshot> allDocs) {
    int total = allDocs.where((d) => _shouldShowTask(d.data() as Map<String, dynamic>, null, filterByDate: false)).length;
    int done = allDocs.where((d) {
      final data = d.data() as Map<String, dynamic>;
      // This check prevents the "field does not exist" crash
      final progress = data.containsKey('progress') ? data['progress'] : 0;

      return _shouldShowTask(data, null, filterByDate: false) && (progress >= 1.0);
    }).length;
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          _statItem("Total", total.toString(), Colors.blue),
          _statItem("In Progress", (total - done).toString(), Colors.orange),
          _statItem("Completed", done.toString(), Colors.green),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: color.withOpacity(0.2))),
        child: Column(
          children: [
            Text(value, style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            Text(label, style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  // NEW: Professional Task Card
  Widget _buildTaskCard(Map<String, dynamic> data, String docId, double prog) {
    return GestureDetector(
      onTap: () => _showFullDetails(context, data, docId),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(backgroundColor: _getStatusColor(prog).withOpacity(0.1), child: Icon(prog >= 1.0 ? Icons.done_all : Icons.bolt, color: _getStatusColor(prog), size: 18)),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(data['title']?.toString().toUpperCase() ?? "TASK", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text("Due: ${data['dueDate'] ?? '---'}", style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                    ],
                  ),
                ),
                Text("${(prog * 100).toInt()}%", style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: _getStatusColor(prog))),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(value: prog, minHeight: 4, backgroundColor: Colors.grey.shade100, valueColor: AlwaysStoppedAnimation<Color>(_getStatusColor(prog))),
            ),
          ],
        ),
      ),
    );
  }

  // Detailed Modal with Comments Integration
  void _showFullDetails(BuildContext context, Map<String, dynamic> task, String docId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          double currentProgress = (task['progress'] ?? 0.0).toDouble();

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
            child: Column(
              children: [
                Container(margin: const EdgeInsets.only(top: 12), width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(25),
                    children: [
                      Text(task['title'] ?? "TASK", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 20),

                      _buildDetailItem(Icons.calendar_month, "Entry Date", task['entryDate']),
                      _buildDetailItem(Icons.timer_outlined, "Deadline", task['dueDate']),

                      const SizedBox(height: 25),
                      Text("TASK DESCRIPTION", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
                      const SizedBox(height: 10),
                      Text(task['description'] ?? "No description provided.", style: const TextStyle(height: 1.5, color: Colors.black87)),

                      const SizedBox(height: 30),
                      Text("WORK PROGRESS", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
                      Slider(
                        value: currentProgress,
                        divisions: 10,
                        activeColor: _getStatusColor(currentProgress),
                        onChanged: (val) {
                          setSheetState(() => currentProgress = val);
                          _updateProgress(docId, val);
                        },
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _generatePdf(task, docId),
                        icon: const Icon(Icons.picture_as_pdf),
                        label: const Text("Export as PDF"),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade800, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
                      ),
                      const Divider(height: 40),


                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }


  void _updateProgress(String docId, double newValue) async {
    await tasksCollection!.doc(docId).update({
      'progress': newValue,
      'lastUpdated': DateTime.now().toIso8601String(),
      'status': newValue >= 1.0 ? "Complete" : "In Progress",
    });
    if (newValue >= 1.0) _confettiController.play();
  }

  bool _shouldShowTask(Map<String, dynamic> task, DateTime? dateToMatch, {bool filterByDate = true}) {
    // 1. Safety check
    if (task.isEmpty) return false;

    // 2. Identify the date field (Supports 'entryDate' for Pro and 'date' for Simple)
    String? taskDateStr = task['entryDate']?.toString() ?? task['date']?.toString();

    // 3. Filter by Date logic
    if (filterByDate) {
      // If no date field exists at all, hide the task
      if (taskDateStr == null || taskDateStr.isEmpty) return false;

      try {
        DateTime taskDate = DateTime.parse(taskDateStr);
        // Only show if it matches the calendar's selected day
        if (dateToMatch == null || !isSameDay(taskDate, dateToMatch)) return false;
      } catch (e) {
        debugPrint("Date Parsing Error: $e");
        return false;
      }
    }

    // 4. Employee filtering logic (Crucial for Associate role)
    if (OwnerDB.currentEmployee != null) {
      String assigned = (task['assignedTo'] ?? "").toString().trim().toLowerCase();
      String me = currentUserName.trim().toLowerCase();

      // Task is ONLY shown if assigned name matches logged-in name
      return assigned == me;
    }

    return true;
  }
  Map<DateTime, List<QueryDocumentSnapshot>> _getCalendarMarkers(List<QueryDocumentSnapshot> docs) {
    Map<DateTime, List<QueryDocumentSnapshot>> map = {};
    for (var doc in docs) {
      try {
        final data = doc.data() as Map<String, dynamic>?; // Safety cast
        if (data == null) continue;

        // Ensure task belongs to user before adding to calendar
        if (_shouldShowTask(data, null, filterByDate: false)) {
          if (data['entryDate'] != null && data['entryDate'].toString().isNotEmpty) {
            DateTime date = DateTime.parse(data['entryDate'].toString());
            DateTime dayOnly = DateTime(date.year, date.month, date.day);
            map.putIfAbsent(dayOnly, () => []).add(doc);
          }
        }
      } catch (e) {
        debugPrint("Marker Error: $e");
      }
    }
    return map;
  }
  Widget _buildDetailItem(IconData icon, String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(children: [Icon(icon, color: Colors.green, size: 20), const SizedBox(width: 15), Text("$label: ", style: const TextStyle(fontWeight: FontWeight.bold)), Text(value ?? "N/A")]),
    );
  }

  Widget _buildEmptyView() {
    return Center(child: Padding(padding: const EdgeInsets.only(top: 50), child: Column(children: [Icon(Icons.assignment_turned_in_outlined, size: 80, color: Colors.grey.shade200), const SizedBox(height: 10), Text("Relax! No tasks for today.", style: GoogleFonts.poppins(color: Colors.grey))])));
  }

  void _showPerformanceReport() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Performance Analytics Coming Soon!")));
  }

  Future<void> _generatePdf(Map<String, dynamic> data, String docId) async {
    String displayFirmName = "LEGAL ASSOCIATES";
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // 1. Get all owners
        final ownersSnapshot = await FirebaseFirestore.instance.collection('owners').get();

        // 2. Loop through owners to find which one has YOU as an employee
        for (var ownerDoc in ownersSnapshot.docs) {
          final employeeDoc = await ownerDoc.reference
              .collection('employees') // Ensure this matches your sub-collection name
              .doc(user.uid)
              .get();

          if (employeeDoc.exists) {
            // 3. We found you! Now take the firmName from the parent ownerDoc
            displayFirmName = ownerDoc.data()['firmName'] ?? "LEGAL ASSOCIATES";
            debugPrint("MATCH FOUND: Firm Name is $displayFirmName");
            break; // Stop searching once found
          }
        }
      }
    } catch (e) {
      debugPrint("PDF Fetch Error: $e");
    }
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4, // No 'pw.' here
        build: (pw.Context context) => [
          // Header
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: const pw.BoxDecoration(color: PdfColors.green800), // Use PdfColors
            child: pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(displayFirmName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      )),
                  pw.SizedBox(height: 2),

                  pw.Text("TASK REPORT",
                  style: pw.TextStyle(color: PdfColors.white, fontSize: 22, fontWeight: pw.FontWeight.bold)),
                ])),
          ),

          pw.SizedBox(height: 20),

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
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(data['description'] ?? "N/A", style: pw.TextStyle(fontWeight: pw.FontWeight.normal))),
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
}