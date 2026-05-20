import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/addcasescreen.dart';
import 'package:dailydiaryfirebase/app_side_drawer.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'adminhome.dart';
import 'ownerdb.dart';

class CaseScreen extends StatefulWidget {
  final String initialFilter;
  const CaseScreen({super.key, this.initialFilter = 'All'});

  @override
  State<CaseScreen> createState() => _CaseScreenState();
}

class _CaseScreenState extends State<CaseScreen> {
  final CollectionReference tasksCollection = OwnerDB.tasksCollection;
  String searchQuery = "";
  String? currentUserName;
  List<String> _employeeNames = [];

  @override
  void initState() {
    super.initState();
    _loadUserIdentity();
    _fetchEmployees();
  }
  Future<void> _fetchEmployees() async {
    try {
      // Reference the sub-collection: owners -> {ownerId} -> employees
      // We use OwnerDB.currentOwner['docId'] to get the current firm's ID
      final String? ownerId = OwnerDB.currentOwner?['docId'];
      if (ownerId == null) return;

      var empSnap = await FirebaseFirestore.instance
          .collection('owners')
          .doc(ownerId)
          .collection('employees')
          .get();

      setState(() {
        _employeeNames = empSnap.docs
            .map((doc) => doc['name'].toString())
            .toList();
      });
    } catch (e) {
      print("Error fetching employees: $e");
    }
  }
  void _loadUserIdentity() {
    setState(() {
      currentUserName = OwnerDB.currentEmployee != null
          ? OwnerDB.currentEmployee!['name']
          : (OwnerDB.currentOwner?['name'] ?? 'Admin');
    });
  }

  // --- 3. THE DETAIL VIEW DIALOG ---
  void _viewJudgmentDialog(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(item['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              item['judgment'],
              style: GoogleFonts.roboto(height: 1.5),
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text("CLOSE", style: TextStyle(color: Colors.grey))
          ),
        ],
      ),
    );
  }
  Future<void> _generatePdf(Map<String, dynamic> data, String docId) async {
    String displayFirmName = "LEGAL ASSOCIATES";
    pw.MemoryImage? profileImage;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        var ownerDoc = await FirebaseFirestore.instance
            .collection('owners')
            .doc(user.uid)
            .get();

        if (!ownerDoc.exists) {
          ownerDoc = await FirebaseFirestore.instance
              .collection('owners')
              .doc(user.email)
              .get();
        }

        if (ownerDoc.exists && ownerDoc.data() != null) {
          final docData = ownerDoc.data()!;
          displayFirmName = docData['firmName'] ?? "LEGAL ASSOCIATES";

          // --- LOGO FETCHING LOGIC ---
          final String? logoData = docData['logoUrl'];
          if (logoData != null && logoData.isNotEmpty) {
            try {
              if (logoData.startsWith('http')) {
                final response = await http.get(Uri.parse(logoData));
                if (response.statusCode == 200) {
                  profileImage = pw.MemoryImage(response.bodyBytes);
                }
              } else {
                final bytes = base64Decode(logoData);
                profileImage = pw.MemoryImage(bytes);
              }
            } catch (e) {
              debugPrint("Error loading logo: $e");
            }
          }
        }
      }
    } catch (e) {
      debugPrint("PDF Fetch Error: $e");
    }

    final pdf = pw.Document();

    // Define PageTheme for the Watermark
    final pageTheme = pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(30),
      buildBackground: (pw.Context context) {
        if (profileImage == null) return pw.SizedBox();
        return pw.FullPage(
          ignoreMargins: true,
          child: pw.Center(
            child: pw.Opacity(
              opacity: 0.1,
              child: pw.Image(profileImage!, width: 300),
            ),
          ),
        );
      },
    );

    // Fetch Hearing History
    final historySnap = await FirebaseFirestore.instance
        .collection('owners')
        .doc(FirebaseAuth.instance.currentUser?.uid) // Ensure correct path
        .collection('tasks')
        .doc(docId)
        .collection('hearings')
        .orderBy('time', descending: true)
        .get();

    final List<pw.Widget> historyWidgets = [];
    for (var doc in historySnap.docs) {
      var h = doc.data();
      historyWidgets.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 5),
          padding: const pw.EdgeInsets.all(5),
          decoration: const pw.BoxDecoration(
              border: pw.Border(left: pw.BorderSide(color: PdfColors.green, width: 2))
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text("Date: ${h['nextDate']} | Recorded by: ${h['savedBy']}",
                  style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.Text("Note: ${h['note']}", style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pageTheme,
        header: (pw.Context context) {
          return pw.Column(
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                    if (profileImage != null)
                      pw.Container(
                        width: 40,
                        height: 40,
                        margin: const pw.EdgeInsets.only(right: 10),
                        child: pw.Image(profileImage!),
                      ),
                    pw.Text(displayFirmName.toUpperCase(),
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 22, color: PdfColors.blue900)),
                  ],
                ),
                pw.SizedBox(height: 5),
                pw.Container(height: 1, color: PdfColors.grey400),
                pw.SizedBox(height: 10),
              ]
          );
        },
        build: (pw.Context context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text("CASE SUMMARY REPORT", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16)),
                pw.Text(data['status']?.toUpperCase() ?? "",
                    style: pw.TextStyle(
                      color: data['status'] == "Complete" ? PdfColors.green : PdfColors.orange,
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 12,
                    )),
              ],
            ),
          ),

          pw.SizedBox(height: 10),

          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 10),
            data: [
              ['Field', 'Details'],
              ['Case Title', data['title'] ?? 'N/A'],
              ['Court Name', data['courtName'] ?? 'N/A'],
              ['Case Number', "${data['caseNo']} / ${data['caseYear']}"],
              ['Case Type', data['caseType'] ?? 'N/A'],
              ['Filed Under', data['filedUnder'] ?? 'N/A'],
              ['On Behalf Of', data['onBehalfOf'] ?? 'N/A'],
              ['Contact No', data['contactNo'] ?? 'N/A'],
              ['Reference', data['respondentName'] ?? 'N/A'],
              ['Entry Date', data['entryDate'] ?? 'N/A'],
            ],
          ),

          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 15),
            child: pw.Text("JUDGMENT HISTORY", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14, color: PdfColors.blueGrey800)),
          ),
          pw.Text(data['finalJudgment'] ?? "No judgment history recorded.", style: const pw.TextStyle(fontSize: 10)),

          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 15),
            child: pw.Text("HEARING LOGS", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14, color: PdfColors.blueGrey800)),
          ),
          if (historyWidgets.isEmpty) pw.Text("No hearing logs available.", style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey)),
          ...historyWidgets,
        ],
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 20),
            child: pw.Text("Generated on: ${DateTime.now().toString().split('.')[0]}", style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  // --- HEARING HISTORY BOTTOM SHEET ---
  void _showHistory(String docId, String title) {
    String ownerId = OwnerDB.currentOwner?['docId'] ?? '';

    print("DEBUG: Using Owner ID: $ownerId");
    print("DEBUG: Using Task ID: $docId");
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Allows the sheet to take up more space
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75, // 75% of screen height
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          children: [
            // Drag Handle bar at the top
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                "HEARING HISTORY: ${title.toUpperCase()}",
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.blue.shade900,
                ),
              ),
            ),

            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('owners')
                    .doc(ownerId) // Verified as ExxATYJh...
                    .collection('tasks')
                    .doc(docId)   // Verified as FuaKy2g1...
                    .collection('hearings')
                // REMOVE .orderBy temporarily to test
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text("Firebase Error: ${snapshot.error}"));
                  }

                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.history_toggle_off, size: 50, color: Colors.grey[300]),
                          const SizedBox(height: 10),
                          const Text("No records found in this path.", style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    );
                  }

                  var history = snapshot.data!.docs;
                  print("DEBUG: Successfully loaded ${history.length} records"); // Check logs for this!

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: history.length,
                    itemBuilder: (context, index) {
                      var h = history[index].data() as Map<String, dynamic>;

                      // 1. Identify the status/type
                      String type = h['type']?.toString() ?? "Hearing";
                      bool isJudgment = type == "Final Judgment";

                      return Card(
                        elevation: 0,
                        color: isJudgment ? Colors.green.shade50 : Colors.grey.shade50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    // Use 'hearingDate' based on your list
                                    isJudgment ? "COMPLETED" : "HEARING DATE: ${h['hearingDate'] ?? 'N/A'}",
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isJudgment ? Colors.green.shade700 : Colors.blue.shade700,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Text(
                                    type,
                                    style: const TextStyle(fontSize: 10, fontStyle: FontStyle.italic),
                                  ),
                                ],
                              ),
                              const Divider(height: 20),

                              // 2. Use 'note' exactly as it appears in your list
                              Text(
                                h['note'] ?? "No notes recorded.",
                                style: const TextStyle(fontSize: 14, color: Colors.black87),
                              ),

                              const SizedBox(height: 10),

                              // 3. Use 'savedBy' instead of 'updatedBy'
                              Text(
                                "Saved by: ${h['savedBy'] ?? 'Unknown'}",
                                style: const TextStyle(fontSize: 10, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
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
      backgroundColor: Colors.grey[50],
      appBar: AppBar(elevation: 0, backgroundColor: Colors.green.shade800, foregroundColor: Colors.white, title: Text('Case Management', style: GoogleFonts.poppins())),
      drawer: AppSideDrawer(role: (OwnerDB.currentOwner?['designation']?.toLowerCase() == 'owner') ? 'Owner' : 'Other', currentPage: "Case"),

      body: Column(
        children: [
          _buildSearchHeader(),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: w * 0.03, vertical: 10),
            child: StreamBuilder<Map<String, int>>(
              stream: _getTaskStream(),
              builder: (context, snapshot) {
                // Provide default values while loading
                final counts = snapshot.data ?? {'continue': 0, 'complete': 0};
                return _buildStatusGraph(w, counts); // Pass counts to the function
              },
            ),
          ),
          Expanded(child: _buildTaskList()),
          SizedBox(height: 10,),
          FloatingActionButton.extended(
            backgroundColor: Colors.green.shade800,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddCaseScreen()),
              );
            },
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text("Add Case", style: TextStyle(color: Colors.white)),),
          SizedBox(height: 40,),
        ],
      ),

    );
  }
  // 1. Change the return type to a Stream so the graph updates live
  Stream<Map<String, int>> _getTaskStream() {
    return tasksCollection.snapshots().map((snapshot) {
      int continueCount = 0;
      int completeCount = 0;

      for (var doc in snapshot.docs) {
        var data = doc.data() as Map<String, dynamic>;
        // Check the status field
        if (data['status'] == 'Complete') {
          completeCount++;
        } else {
          continueCount++;
        }
      }
      return {'continue': continueCount, 'complete': completeCount};
    });
  }
  Widget _buildSearchHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
      decoration: BoxDecoration(color: Colors.green.shade800, borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30))),
      child: Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
        child: TextField(onChanged: (v) => setState(() => searchQuery = v.toLowerCase()), decoration: const InputDecoration(hintText: "Search records...", prefixIcon: Icon(Icons.search, color: Colors.green), border: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 15))),
      ),
    );
  }
  Widget _buildStatusGraph(double w, Map<String, int> counts) {
    int total = counts['continue']! + counts['complete']!;
    double targetProgress = total == 0 ? 0 : counts['complete']! / total;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.green.shade800),
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 10))
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: targetProgress),
            duration: const Duration(milliseconds: 1500),
            curve: Curves.easeOutQuart,
            builder: (context, value, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(100, 100),
                    painter: MyDonutPainter(
                      percentage: value,
                      activeColor: Colors.green.shade700,
                      backgroundColor: Colors.green.shade50,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text("${(value * 100).toInt()}%",
                          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green.shade900)),
                      Text("Success", style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                ],
              );
            },
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _statTile("Ongoing", counts['continue']!, Colors.orange),
              const SizedBox(height: 12),
              _statTile("Closed", counts['complete']!, Colors.green),
              const Divider(),
              Text("Total: $total", style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
  Widget _statTile(String title, int value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(title, style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value.toString(), style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(width: 5),
            Container(width: 4, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5))),
          ],
        ),
      ],
    );
  }
  Widget _buildTaskList() {
    return StreamBuilder<QuerySnapshot>(
      stream: tasksCollection.snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final docs = snapshot.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final bool isNotComplete = data['status'] != "Complete";
          final bool matchesSearch = data['title'].toString().toLowerCase().contains(searchQuery);
          return isNotComplete && matchesSearch;
        }).toList();

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            bool isComplete = data['status'] == "Complete";

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border(left: BorderSide(
                      color: isComplete ? Colors.green : Colors.orange,
                      width: 6
                  ))
              ),
              child: ExpansionTile(
                // 1. Responsive Title with Flexible text
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        data['title'].toString().toUpperCase(),
                        overflow: TextOverflow.ellipsis, // Prevents pushing icons off-screen
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: (MediaQuery.of(context).size.width * 0.045).clamp(14.0, 22.0),
                        ),
                      ),
                    ),
                    if (data['contactNo'] != null && data['contactNo'] != 'N/A')
                      IconButton(
                        icon: const Icon(Icons.phone_android, color: Colors.blue),
                        onPressed: () => _makePhoneCall(data['contactNo']),
                      ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Status: ${data['status'] ?? 'Continue'}"),
                    const SizedBox(height: 4),
                    Text("Next Date: ${data['nextDate'] ?? ''}"),
                  ],
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // Professional Breakpoint: 500px width
                        bool isSmallScreen = constraints.maxWidth < 500;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // --- SECTION 1: TEAM (Already responsive with Wrap) ---
                            if (data['assignedEmployeeNames'] != null) ...[
                              Text("ASSIGNED TEAM", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue.shade900)),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: (data['assignedEmployeeNames'] as List).map((name) => Chip(
                                  backgroundColor: Colors.blue.shade50,
                                  label: Text(name.toString(), style: const TextStyle(fontSize: 11)),
                                  avatar: const Icon(Icons.person, size: 14, color: Colors.blue),
                                )).toList(),
                              ),
                              const Divider(),
                            ],

                            // --- SECTION 2: CORE DETAILS ---
                            _sectionHeader("CASE INFORMATION"),
                            _buildDetailRow(Icons.gavel, "Case Type", data['caseType']),
                            _buildDetailRow(Icons.menu_book, "Section", data['filedUnder']),
                            _buildDetailRow(Icons.calendar_month, "Entry", data['entryDate']),
                            _buildDetailRow(Icons.balance, "Court", data['courtName']),

                            const SizedBox(height: 12),

                            // --- SECTION 3: CLIENT & REFERENCE (Responsive Row vs Column) ---
                            if (isSmallScreen) ...[
                              _buildClientSection(data),
                              const Divider(),
                              _buildReferenceSection(data),
                            ] else ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _buildClientSection(data)),
                                  const VerticalDivider(),
                                  Expanded(child: _buildReferenceSection(data)),
                                ],
                              ),
                            ],

                            const Divider(height: 30),

                            // --- SECTION 4: ACTIONS (Responsive Wrap) ---
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                _responsiveBtn("Share", Icons.share, () => _shareToWhatsAppcase(doc.id, data), Colors.green.shade600, isSmallScreen),
                                _responsiveBtn("History", Icons.history, () => _showHistory(doc.id, data['title']), Colors.orange, isSmallScreen),
                                _responsiveBtn("Edit", Icons.edit, () =>Navigator.push(context, MaterialPageRoute(builder: (context) => AddCaseScreen(task: data, docId: doc.id))), Colors.blue, isSmallScreen),
                                _responsiveBtn("PDF", Icons.picture_as_pdf, () => _generatePdf(data, doc.id), Colors.red, isSmallScreen),
                              ],
                            ),

                            if (isComplete) ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: _smallBtn(Icons.description, "View Final Judgment", () {
                                  _viewJudgmentDialog({'title': data['title'], 'judgment': data['finalJudgment'] ?? ""});
                                }, Colors.green),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
  // Helper to switch button width based on screen size
  Widget _responsiveBtn(String label, IconData icon, VoidCallback action, Color color, bool fullWidth) {
    return SizedBox(
      width: fullWidth ? double.infinity : 120, // Full width on mobile, fixed on desktop
      child: _smallBtn(icon, label, action, color),
    );
  }
  Future<void> _makePhoneCall(dynamic contactNo) async {
    if (contactNo == null || contactNo.toString().isEmpty || contactNo == 'N/A') {
      // Optional: Show a snackbar if number is missing
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No contact number available")),
      );
      return;
    }

    // Clean the number: remove spaces, dashes, and parentheses
    final String cleanNumber = contactNo.toString().replaceAll(RegExp(r'[^0-9+]'), '');
    final Uri launchUri = Uri.parse('tel:$cleanNumber');

    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      } else {
        throw 'Could not launch $launchUri';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Could not open dialer: $e")),
      );
    }
  }
// Clean extracted sections for Client/Reference
  Widget _buildClientSection(Map<String, dynamic> data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader("CLIENT"),
        _buildDetailRow(Icons.person, "Name", data['onBehalfOf']),
        _buildDetailRow(Icons.phone, "Contact", data['contactNo']),
      ],
    );
  }

  Widget _buildReferenceSection(Map<String, dynamic> data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader("REFERENCE"),
        _buildDetailRow(Icons.person_outline, "Name", data['respondentName']),
      ],
    );
  }
  // Helper for Section Titles
  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(title, style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green.shade900)),
    );
  }
  Future<void> _shareToWhatsAppcase(String docId, Map<String, dynamic> data) async {
    // 1. Fetch Hearing History
    final historySnap = await tasksCollection
        .doc(docId)
        .collection('hearings')
        .orderBy('time', descending: true)
        .get();

    // 2. Build the Message (using * for bold in WhatsApp)
    String message = "*CASE UPDATE*\n"
        "--------------------------\n"
        "*Case:* ${data['title']}\n"
        "*No:* ${data['caseNo']} / ${data['caseYear']}\n"
        "*Judge:* ${data['courtName']}\n"
        "*Status:* ${data['status']}\n\n"
        "*HEARING LOGS:*\n";

    if (historySnap.docs.isEmpty) {
      message += "No history recorded.";
    } else {
      for (var doc in historySnap.docs) {
        var h = doc.data();
        message += "• Date: ${h['nextDate']}\n  Note: ${h['note']}\n\n";
      }
    }

    // 3. Handle the "03" to "92" Conversion
    String rawNumber = data['contactNo'] ?? "";
    // Remove all spaces, dashes, and non-numeric characters
    String cleanNumber = rawNumber.replaceAll(RegExp(r'[^0-9]'), '');

    // Logic: If starts with '03' and is 11 digits long, replace '0' with '92'
    if (cleanNumber.startsWith('03') && cleanNumber.length == 11) {
      cleanNumber = '92' + cleanNumber.substring(1);
      // This turns 03001234567 into 923001234567
    }

    // 4. Launch WhatsApp
    final Uri whatsappUri = Uri.parse(
        "https://wa.me/$cleanNumber?text=${Uri.encodeComponent(message)}"
    );

    try {
      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Could not open WhatsApp. Check if installed."))
        );
      }
    } catch (e) {
      debugPrint("WhatsApp Error: $e");
    }
  }
  Widget _buildDetailRow(IconData i, String l, String? v) {
    // Check if this row is the Contact/Phone row
    bool isPhone = l.toLowerCase().contains("contact") || l.toLowerCase().contains("phone");

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        // If it's a phone row, make it clickable
        onTap: (isPhone && v != null && v != 'N/A')
            ? () async {
          final Uri launchUri = Uri(
            scheme: 'tel',
            path: v.replaceAll(RegExp(r'\s+|-'), ''), // Cleans spaces/dashes
          );
          if (await canLaunchUrl(launchUri)) {
            await launchUrl(launchUri);
          }
        }
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(i, size: 16, color: isPhone ? Colors.blue : Colors.green.shade700),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: "$l: ", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    TextSpan(
                        text: v ?? 'N/A',
                        style: TextStyle(
                          fontSize: 13,
                          // Style it like a link if it's a phone number
                          color: isPhone ? Colors.blue : Colors.black,
                          decoration: isPhone ? TextDecoration.underline : TextDecoration.none,
                        )
                    ),
                  ],
                ),
              ),
            ),
            // Add a call icon at the end for clarity
            if (isPhone && v != 'N/A')
              const Icon(Icons.call, size: 14, color: Colors.blue),
          ],
        ),
      ),
    );
  }
  Widget _smallBtn(IconData i, String l, VoidCallback o, Color c) => ElevatedButton.icon(
      style: ElevatedButton.styleFrom(backgroundColor: c, padding: const EdgeInsets.symmetric(horizontal: 10)),
      onPressed: o, icon: Icon(i, size: 20, color: Colors.white), label: Text(l, style: const TextStyle(color: Colors.white, fontSize: 15))
  );
  }


