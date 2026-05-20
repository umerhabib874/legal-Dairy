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
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class UserCaseScreen extends StatefulWidget {
  const UserCaseScreen({super.key});

  @override
  State<UserCaseScreen> createState() => _UserCaseScreenState();
}

class _UserCaseScreenState extends State<UserCaseScreen> {
  CollectionReference? casesCollection; // Points to 'tasks' sub-collection
  bool isInitialized = false;
  String currentUserName = "";
  DateTime selectedDay = DateTime.now();
  DateTime focusedDay = DateTime.now();
  late ConfettiController _confettiController;
  final TextEditingController _judgmentController = TextEditingController();
  final TextEditingController _nextDateController = TextEditingController();
  final TextEditingController _hearingNoteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _setupDatabasePath();
    _confettiController = ConfettiController(duration: const Duration(seconds: 2));
    _saveCurrentLocation();
  }
  void _saveCurrentLocation() async {
    await AppMemory.saveLastPage("UserCase"); // Change string per screen
    debugPrint("STICKY SAVE: UserCase");
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _updateCaseLifecycle({
    required String docId,
    required String status,
    required String nextDate,
    required String note,
    String? judgment,
  }) async {
    final batch = FirebaseFirestore.instance.batch();

    // Reference to the main Case document
    final taskRef = casesCollection!.doc(docId);

    // Reference to a NEW document inside the 'hearings' sub-collection
    final hearingRef = taskRef.collection('hearings').doc();

    // 1. Update the Main Case Document
    batch.update(taskRef, {
      'status': status,
      'nextDate': status == "Complete" ? "Completed" : nextDate,
      'lastNote': note,
      if (status == "Complete") 'finalJudgment': judgment,
    });

    // 2. Create the History Entry (The Audit Trail)
    batch.set(hearingRef, {
      'date': status == "Complete" ? "Completed" : nextDate,
      'note': note,
      'updatedBy': currentUserName,
      'timestamp': FieldValue.serverTimestamp(),
      'type': status == "Complete" ? "Final Judgment" : "Hearing",
    });

    await batch.commit();

    if (status == "Complete") {
      _confettiController.play();
    }
  }
  void _setupDatabasePath() {
    final String? ownerId = OwnerDB.currentOwner?['docId'];
    final String? empName = OwnerDB.currentEmployee?['name'];
    final String? ownerName = OwnerDB.currentOwner?['name'];

    if (ownerId != null) {
      setState(() {
        // As requested: Data is in 'tasks' sub-collection
        casesCollection = FirebaseFirestore.instance
            .collection('owners')
            .doc(ownerId)
            .collection('tasks');

        currentUserName = (empName ?? ownerName ?? "User").toString().trim();
        isInitialized = true;
      });
    }
  }

  Color _getStatusColor(double progress) {
    if (progress >= 1.0) return Colors.green.shade700;
    if (progress > 0.0) return Colors.teal.shade600;
    return Colors.amber.shade700;
  }

  @override
  Widget build(BuildContext context) {
    if (!isInitialized || casesCollection == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          drawer: AppSideDrawer(
            role: OwnerDB.currentEmployee != null ? "Associate" : "Owner",
            currentPage: "Cases",
          ),
          appBar: AppBar(
            title: Text("CASE FILES", style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            backgroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            foregroundColor: Colors.teal.shade900,
            actions: [
              IconButton(icon: const Icon(Icons.history_edu), onPressed: () {}),
            ],
          ),
          body: StreamBuilder<QuerySnapshot>(
            stream: casesCollection!.snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

              final allDocs = snapshot.data!.docs;
              final markers = _getCalendarMarkers(allDocs);
              // Filter cases for the selected date
              final dayCases = allDocs.where((doc) => _shouldShowCase(doc.data() as Map<String, dynamic>, selectedDay)).toList();

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _buildQuickStats(allDocs)),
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
                        eventLoader: (day) {
                          final events =
                              markers[DateTime(day.year, day.month, day.day)] ?? [];

                          return events.where((caseItem) {
                            String status =
                                caseItem['status']?.toString().toLowerCase() ?? "";
                            return status != "complete" && status != "completed";
                          }).toList();
                        },
                        onDaySelected: (sel, foc) => setState(() { selectedDay = sel; focusedDay = foc; }),
                        calendarStyle: CalendarStyle(
                          todayDecoration: BoxDecoration(color: Colors.teal.shade50, shape: BoxShape.circle),
                          selectedDecoration: BoxDecoration(color: Colors.teal.shade800, shape: BoxShape.circle),
                          markerDecoration: BoxDecoration(color: Colors.red.shade400, shape: BoxShape.circle),
                        ),
                        headerStyle: HeaderStyle(
                          formatButtonVisible: false,
                          titleCentered: true,
                          titleTextStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      child: Text("Schedule: ${DateFormat('MMMM d').format(selectedDay)}",
                          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  dayCases.isEmpty
                      ? SliverToBoxAdapter(child: _buildEmptyView())
                      : SliverList(
                    delegate: SliverChildBuilderDelegate((context, i) {
                      final data = dayCases[i].data() as Map<String, dynamic>;
                      double prog = (data['progress'] ?? 0.0).toDouble();
                      return _buildCaseCard(data, dayCases[i].id);
                    }, childCount: dayCases.length),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              );
            },
          ),
        ),
        ConfettiWidget(confettiController: _confettiController, blastDirectionality: BlastDirectionality.explosive),
      ],
    );
  }

  Widget _buildQuickStats(List<QueryDocumentSnapshot> allDocs) {
    int total = allDocs.where((d) {
      final data = d.data() as Map<String, dynamic>;
      return _shouldShowCase(data, null, filterByDate: false);
    }).length;

    int closed = allDocs.where((d) {
      final data = d.data() as Map<String, dynamic>;
      // Strictly checking the 'status' string from your database
      String currentStatus = data['status']?.toString() ?? "";
      return _shouldShowCase(data, null, filterByDate: false) &&
          (currentStatus == "Complete" || currentStatus == "Resolved");
    }).length;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          _statItem("Active", (total - closed).toString(), Colors.orange),
          _statItem("Total", total.toString(), Colors.blue),
          _statItem("Closed", closed.toString(), Colors.green),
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
            Text(label, style: GoogleFonts.poppins(fontSize: 9, color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
  Widget _buildCaseCard(Map<String, dynamic> data, String docId) {
    String currentStatus = data['status'] ?? "Pending";

    return GestureDetector(
      onTap: () => _showCaseDetails(context, data, docId),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            // Status Indicator Light
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: currentStatus == "Continue" ? Colors.blue : Colors.green,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(data['title']?.toString().toUpperCase() ?? "NO TITLE",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  Text("${data['caseNo']} | Court: ${data['courtName']}",
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                ],
              ),
            ),
            // Status Chip instead of Progress Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: currentStatus == "Continue" ? Colors.blue.withOpacity(0.1) : Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                currentStatus,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: currentStatus == "Continue" ? Colors.blue : Colors.green
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCaseDetails(BuildContext context, Map<String, dynamic> data, String docId) {
    String tempStatus = data['status'] == "Complete" ? "Complete" : "Continue";
    _nextDateController.text = data['nextDate'] ?? "";
    _hearingNoteController.clear();
    _judgmentController.clear();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.9,
          decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30))
          ),
          child: Column(
            children: [
              Container(margin: const EdgeInsets.only(top: 12), width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(25),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text(data['title'] ?? "CASE DETAIL", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold))),
                        // STATUS TOGGLE
                        DropdownButton<String>(
                          value: tempStatus,
                          items: ["Continue", "Complete"].map((s) => DropdownMenuItem(value: s, child: Text(s, style: TextStyle(color: s == "Complete" ? Colors.green : Colors.blue, fontWeight: FontWeight.bold)))).toList(),
                          onChanged: (val) => setModalState(() => tempStatus = val!),
                        ),
                      ],
                    ),
                    const Divider(),
                    Text("${data['caseType']} - ${data['caseNo']}/${data['caseYear']}", style: TextStyle(color: Colors.teal.shade800, fontWeight: FontWeight.w500)),
                                                      const Divider(height: 30),

                                     // Legal Parties Section
                                     _buildSectionTitle("PARTIES & REPRESENTATION"),
                                     _buildDetailRow(Icons.person, "On Behalf of", data['onBehalfOf']),
                                     _buildDetailRow(Icons.person_outline, "Respondent", data['respondentName']),
                                     _buildDetailRow(Icons.work, "Advocate", "${data['advocateName']} (${data['advocateNo']})"),

                                     const SizedBox(height: 20),

                                     // Court Details
                                     _buildSectionTitle("COURT INFORMATION"),
                                     _buildDetailRow(Icons.account_balance, "Court Name", data['courtName']),
                                     _buildDetailRow(Icons.event, "Next Date", data['nextDate']),
                                     _buildDetailRow(Icons.description, "Filed Under", data['filedUnder']),

                                     const SizedBox(height: 20),

                    // DYNAMIC FIELDS BASED ON STATUS
                    if (tempStatus == "Complete") ...[
                      _buildSectionTitle("FINAL JUDGMENT"),
                      TextField(
                        controller: _judgmentController,
                        maxLines: 3,
                        decoration: InputDecoration(hintText: "Enter final court decision...", fillColor: Colors.green.shade50, filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                      ),
                    ] else ...[
                      _buildSectionTitle("NEXT HEARING DATE"),
                      TextField(
                        controller: _nextDateController,
                        readOnly: true,
                        onTap: () async {
                          DateTime? picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2030));
                          if (picked != null) setModalState(() => _nextDateController.text = DateFormat('yyyy-MM-dd').format(picked));
                        },
                        decoration: const InputDecoration(suffixIcon: Icon(Icons.calendar_month), border: OutlineInputBorder()),
                      ),
                    ],

                    const SizedBox(height: 20),
                    _buildSectionTitle("TODAY'S HEARING NOTE"),
                    TextField(
                      controller: _hearingNoteController,
                      maxLines: 2,
                      decoration: const InputDecoration(hintText: "Briefly describe what happened...", border: OutlineInputBorder()),
                    ),

                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        await _updateCaseLifecycle(
                          docId: docId,
                          status: tempStatus,
                          nextDate: _nextDateController.text,
                          note: _hearingNoteController.text,
                          judgment: _judgmentController.text,
                        );
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade900, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
                      child: const Text("SAVE AND UPDATE LOG"),
                    ),

                    const Divider(height: 40),
                    _buildSectionTitle("CASE HISTORY (PAST HEARINGS)"),
                    _buildHistoryList(docId),
                      ElevatedButton.icon(
                       onPressed: () => _generatePdf(data, docId),
                       icon: const Icon(Icons.picture_as_pdf),
                       label: const Text("Export Case Summary"),
                       style: ElevatedButton.styleFrom(
                           backgroundColor: Colors.teal.shade800,
                           foregroundColor: Colors.white,
                           minimumSize: const Size(double.infinity, 50)
                       ),
                    ),// This shows the sub-collection data
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryList(String docId) {
    return StreamBuilder<QuerySnapshot>(
      stream: casesCollection!.doc(docId).collection('hearings').orderBy('timestamp', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        var docs = snapshot.data!.docs;

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            var h = docs[i].data() as Map<String, dynamic>;
            return Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade200)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(h['date'] ?? "", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.teal)),
                      Text(h['type'] ?? "", style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: Colors.grey.shade600)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(h['note'] ?? "No note provided", style: const TextStyle(fontSize: 12)),
                ],
              )
            );
          },
        );
      },
    );
  }
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(title, style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.teal),
          const SizedBox(width: 10),
          Text("$label: ", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          Expanded(child: Text(value ?? "N/A", style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  // --- LOGIC ADAPTATIONS ---
  bool _shouldShowCase(
      Map<String, dynamic> task,
      DateTime? dateToMatch,
      {bool filterByDate = true}) {

    // ⭐⭐⭐ HIDE COMPLETED CASES FIRST ⭐⭐⭐
    String status = task['status']?.toString().toLowerCase() ?? "";

    if (status == "complete" || status == "completed") {
      return false;
    }

    // DATE FILTER
    if (filterByDate) {
      if (task['entryDate'] == null) return false;

      try {
        DateTime taskDate =
        DateTime.parse(task['entryDate'].toString());

        if (!isSameDay(taskDate, dateToMatch!)) {
          return false;
        }
      } catch (e) {
        return false;
      }
    }

    // EMPLOYEE ASSIGNMENT FILTER
    if (OwnerDB.currentEmployee != null) {
      List assignedList = task['assignedEmployeeNames'] ?? [];
      return assignedList.contains(currentUserName);
    }

    return true;
  }
  Map<DateTime, List<QueryDocumentSnapshot>> _getCalendarMarkers(List<QueryDocumentSnapshot> docs) {
    Map<DateTime, List<QueryDocumentSnapshot>> map = {};
    for (var doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['nextDate'] != null && _shouldShowCase(data, null, filterByDate: false)) {
        try {
          DateTime date = DateTime.parse(data['nextDate'].toString());
          DateTime dayOnly = DateTime(date.year, date.month, date.day);
          map.putIfAbsent(dayOnly, () => []).add(doc);
        } catch (_) {}
      }
    }
    return map;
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

    // 1. Fetch Comments (Discussion)
    final commentSnap = await casesCollection!
        .doc(docId)
        .collection('comments')
        .orderBy('timestamp', descending: false)
        .get();

    // 2. Fetch Hearing History (Lifecycle)
    final historySnap = await casesCollection!
        .doc(docId)
        .collection('hearings')
        .orderBy('timestamp', descending: true)
        .get();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) => [
          // --- HEADER ---
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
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
                          pw.Text("Case Status Report",
                              style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700,)),
                        ],
                      ),),
                    pw.Text("Status: ${data['status'] ?? 'N/A'}",
                        style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
                  ],
                ),
                pw.Divider(thickness: 2, color: PdfColors.teal900),
                pw.SizedBox(height: 5),
                pw.Text("IN THE COURT OF: ${data['courtName']?.toUpperCase() ?? 'N/A'}",
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              ],
            ),
          ),

          pw.SizedBox(height: 20),

          // --- CASE IDENTITY TABLE (Using your _buildPdfRow) ---
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400),
            children: [
              _buildPdfRow("Case Title", data['title']?.toString().toUpperCase() ?? "N/A", isBold: true),
              _buildPdfRow("Case No / Year", "${data['caseNo'] ?? 'N/A'} / ${data['caseYear'] ?? 'N/A'}"),
              _buildPdfRow("Case Type", data['caseType'] ?? "N/A"),
              _buildPdfRow("On Behalf Of", data['onBehalfOf'] ?? "N/A"),
              _buildPdfRow("Respondent", data['respondentName'] ?? "N/A"),
            ],
          ),

          pw.SizedBox(height: 20),

          // --- FINAL JUDGMENT (Show if Case is Complete) ---
          if (data['status'] == "Complete" && data['finalJudgment'] != null) ...[
            pw.Text("FINAL JUDGMENT", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.green200), color: PdfColors.green50),
              child: pw.Text(data['finalJudgment'], style: const pw.TextStyle(fontSize: 10)),
            ),
            pw.SizedBox(height: 20),
          ],

          // --- REPRESENTATION & DATES ---
          pw.Text("REPRESENTATION & SCHEDULE", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.Divider(thickness: 0.5),
          pw.SizedBox(height: 5),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text("Advocate: ${data['advocateName']}", style: const pw.TextStyle(fontSize: 10)),
                  pw.Text("Contact: ${data['advocateNo']}", style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text("Entry Date: ${data['entryDate']}", style: const pw.TextStyle(fontSize: 10)),
                  pw.Text("Next Hearing: ${data['nextDate']}",
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 25),

          // --- HEARING HISTORY LOG (The Audit Trail) ---
          pw.Text("HEARING HISTORY LOG", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.Divider(color: PdfColors.grey400),
          ...historySnap.docs.map((doc) {
            final h = doc.data() as Map<String, dynamic>;
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 4),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text("Date: ${h['date']}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.teal)),
                      pw.Text("Type: ${h['type']}", style: pw.TextStyle(fontSize: 8, fontStyle: pw.FontStyle.italic)),
                    ],
                  ),
                  pw.Text("Note: ${h['note']}", style: const pw.TextStyle(fontSize: 9)),
                  pw.Divider(thickness: 0.2, color: PdfColors.grey300),
                ],
              ),
            );
          }).toList(),

          pw.SizedBox(height: 25),

          // --- DISCUSSION LOG ---
          pw.Text("TEAM DISCUSSION LOG", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.Divider(color: PdfColors.grey400),
          ...commentSnap.docs.map((doc) {
            final c = doc.data() as Map<String, dynamic>;
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 4),
              child: pw.Row(children: [
                pw.Text("${c['sender']}: ", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                pw.Text(c['text'] ?? "", style: const pw.TextStyle(fontSize: 9)),
              ]),
            );
          }).toList(),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save(), name: 'Case_${data['caseNo']}_Full_Report');
  }

// Helper for PDF Table Rows
  pw.TableRow _buildPdfRow(String label, String value, {bool isBold = false}) {
    return pw.TableRow(children: [
      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(label, style: const pw.TextStyle(fontSize: 10))),
      pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(value, style: pw.TextStyle(fontSize: 10, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal))
      ),
    ]);
  }
  Widget _buildEmptyView() {
    return Center(child: Padding(padding: const EdgeInsets.only(top: 50), child: Column(children: [Icon(Icons.folder_open, size: 80, color: Colors.grey.shade200), const SizedBox(height: 10), Text("No case hearings for this date.", style: GoogleFonts.poppins(color: Colors.grey))])));
  }
}