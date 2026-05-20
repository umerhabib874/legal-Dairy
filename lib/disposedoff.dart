import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Needed for current user ID
import 'package:url_launcher/url_launcher.dart';
import 'app_side_drawer.dart';
import 'ownerdb.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class DisposedOffScreen extends StatefulWidget {
  const DisposedOffScreen({super.key});

  @override
  State<DisposedOffScreen> createState() => _DisposedOffScreenState();
}

class _DisposedOffScreenState extends State<DisposedOffScreen> {
  String searchQuery = "";
  final TextEditingController _searchController = TextEditingController();

  // --- DYNAMIC SUB-COLLECTION PATH ---
  // This points to owners -> YourID -> tasks
  CollectionReference get _userTasks => FirebaseFirestore.instance
      .collection('owners')
      .doc(FirebaseAuth.instance.currentUser?.uid)
      .collection('tasks');

  // --- FUNCTION: RESTORE CASE ---
  Future<void> _restoreCase(String docId) async {
    try {
      await _userTasks.doc(docId).update({
        'status': 'Continue',
        'nextDate': '',
      });
      if(mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Case Restored to Active List"), backgroundColor: Colors.blue),
      );
    } catch (e) {
      debugPrint("Restore Error: $e");
    }
  }

  // --- FUNCTION: PERMANENT DELETE ---
  Future<void> _deletePermanently(String docId) async {
    try {
      var hearings = await _userTasks.doc(docId).collection('hearings').get();
      for (var doc in hearings.docs) { await doc.reference.delete(); }
      await _userTasks.doc(docId).delete();

      if(mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Case & History Deleted Permanently"), backgroundColor: Colors.red),
      );
    } catch (e) {
      debugPrint("Delete Error: $e");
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
          title: Text('Disposed Off', style: GoogleFonts.poppins())
      ),
      drawer: AppSideDrawer(
          role: (OwnerDB.currentOwner?['designation']?.toLowerCase() == 'owner') ? 'Owner' : 'Other',
          currentPage: "disposeoff"
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
            decoration: BoxDecoration(
                color: Colors.green.shade800,
                borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30))
            ),
            child: Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => searchQuery = v.toLowerCase()),
                decoration: InputDecoration(
                  hintText: "Search Title or Case No...",
                  prefixIcon: const Icon(Icons.search, color: Colors.green),
                  border: InputBorder.none, // Clean look inside the container
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              // STREAM points to the sub-collection
              stream: _userTasks.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text("No Disposed Cases Found"));

                final docs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  // Exact match for "Complete"
                  bool isComplete = (data['status'] ?? "").toString().trim() == "Complete";
                  bool matches = data['title'].toString().toLowerCase().contains(searchQuery) ||
                      data['caseNo'].toString().toLowerCase().contains(searchQuery);
                  return isComplete && matches;
                }).toList();

                if (docs.isEmpty) return const Center(child: Text("No matching records found"));

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    final docId = docs[index].id;
                    return _buildDisposedCard(data, docId);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ... (Keep your _buildDisposedCard, _infoRow, _actionBtn, and _showConfirm exactly as you have them)
  Widget _buildDisposedCard(Map<String, dynamic> data, String docId) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: const Border(left: BorderSide(color: Colors.green, width: 6)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: ExpansionTile(
        leading: const Icon(Icons.verified_user, color: Colors.green),
        title: Text(
          data['title'].toString().toUpperCase(),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text("Disposed Case No: ${data['caseNo'] ?? 'N/A'}"),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- SECTION 1: ASSIGNED TEAM ---
                if (data['assignedEmployeeNames'] != null) ...[
                  Text("ASSIGNED TEAM",
                      style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue.shade900)),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 8,
                    children: (data['assignedEmployeeNames'] as List).map((name) => Chip(
                      backgroundColor: Colors.blue.shade50,
                      label: Text(name.toString(), style: const TextStyle(fontSize: 11)),
                      avatar: const Icon(Icons.person, size: 14, color: Colors.blue),
                    )).toList(),
                  ),
                  const Divider(),
                ],

                // --- SECTION 2: CORE CASE DETAILS ---
                _sectionHeader("CASE INFORMATION"),
                _infoRow(Icons.gavel, "Case Type", data['caseType']),
                _infoRow(Icons.menu_book, "Filed Under", data['filedUnder']),
                _infoRow(Icons.calendar_month, "Entry Date", data['entryDate']),
                _infoRow(Icons.balance, "Court", data['courtName']),

                const SizedBox(height: 12),

                // --- SECTION 3: CLIENT & OPPOSITION ---
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionHeader("CLIENT"),
                          _infoRow(Icons.person, "Name", data['onBehalfOf']),
                          _infoRow(Icons.phone, "Contact", data['contactNo']),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionHeader("Reference"),
                          _infoRow(Icons.person_outline, "Reference", data['respondentName']),
//                          _infoRow(Icons.badge, "Advocate", data['advocateName']),
                        ],
                      ),
                    ),
                  ],
                ),

                const Divider(height: 30),

                // --- SECTION 4: FINAL JUDGMENT (Unique to Disposed Page) ---
                _sectionHeader("FINAL JUDGMENT / NOTES"),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    data['finalJudgment'] ?? "No judgment notes provided.",
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                ),

                const SizedBox(height: 20),

                // --- SECTION 5: ARCHIVE ACTIONS ---
                Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _actionBtn(Icons.settings_backup_restore, "Restore", Colors.teal, () => _showConfirm(docId, "Restore")),
                        const SizedBox(width: 12),
                        _actionBtn(Icons.share, "Share", Colors.green.shade600, () => _shareToWhatsAppcase(docId, data)),
                        const SizedBox(width: 12),
                        _actionBtn(Icons.picture_as_pdf, "PDF", Colors.red, () => _generatePdf(data, docId)),
                        const SizedBox(width: 12),
                        _actionBtn(Icons.delete_forever, "Delete", Colors.red.shade900, () => _showConfirm(docId, "Delete")),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

// Helper for Section Headers to match your main page
  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(
        title,
        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
      ),
    );
  }
  Future<void> _shareToWhatsAppcase(String docId, Map<String, dynamic> data) async {
    try {
      // 1. Fetch Hearing History - Added 'await' here!
      final QuerySnapshot historySnap = await FirebaseFirestore.instance
          .collection('owners')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .collection('tasks')
          .doc(docId)
          .collection('hearings')
          .orderBy('time', descending: true)
          .get();

      // 2. Build the Message
      String message = "*CASE UPDATE*\n"
          "--------------------------\n"
          "*Case:* ${data['title']?.toString().toUpperCase()}\n"
          "*No:* ${data['caseNo']} / ${data['caseYear']}\n"
          "*Judge:* ${data['courtName']}\n"
          "*Status:* ${data['status']}\n\n"
          "*HEARING LOGS:*\n";

      if (historySnap.docs.isEmpty) {
        message += "No history recorded.";
      } else {
        for (var doc in historySnap.docs) {
          var h = doc.data() as Map<String, dynamic>;
          // Use ?? 'N/A' to prevent null errors in the message
          message += "• Date: ${h['nextDate'] ?? 'N/A'}\n  Note: ${h['note'] ?? 'No notes'}\n\n";
        }
      }

      // 3. Phone Number Logic
      String rawNumber = data['contactNo']?.toString() ?? "";
      String cleanNumber = rawNumber.replaceAll(RegExp(r'[^0-9]'), '');

      if (cleanNumber.startsWith('03') && cleanNumber.length == 11) {
        cleanNumber = '92' + cleanNumber.substring(1);
      }

      // 4. Construct URI
      final Uri whatsappUri = Uri.parse(
          "https://wa.me/$cleanNumber?text=${Uri.encodeComponent(message)}"
      );

      // 5. Launch
      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("WhatsApp not found or link invalid")),
          );
        }
      }
    } catch (e) {
      debugPrint("WhatsApp Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    }
  }
  Widget _infoRow(IconData i, String l, String? v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(children: [Icon(i, size: 14), const SizedBox(width: 8), Text("$l: ${v ?? 'N/A'}", style: const TextStyle(fontSize: 12))]),
  );

  Widget _actionBtn(IconData i, String l, Color c, VoidCallback t) => TextButton.icon(
      onPressed: t, icon: Icon(i, size: 16, color: c), label: Text(l, style: TextStyle(color: c, fontSize: 12))
  );
  Future<void> _generatePdf(Map<String, dynamic> data, String docId) async {
    String displayFirmName = "LEGAL ASSOCIATES";
    pw.MemoryImage? profileImage; // To store the logo for the watermark/header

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
      debugPrint("Firm Name Fetch Error: $e");
    }

    final pdf = pw.Document();

    // --- DEFINE THE PAGE THEME (WATERMARK LOGIC) ---
    final pageTheme = pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      buildBackground: (pw.Context context) {
        if (profileImage == null) return pw.SizedBox();
        return pw.FullPage(
          ignoreMargins: true,
          child: pw.Center(
            child: pw.Opacity(
              opacity: 0.1, // Subtle watermark
              child: pw.Image(profileImage!, width: 300),
            ),
          ),
        );
      },
    );

    // Fetch Hearing History
    final QuerySnapshot historySnap = await FirebaseFirestore.instance
        .collection('owners')
        .doc(FirebaseAuth.instance.currentUser?.uid)
        .collection('tasks')
        .doc(docId)
        .collection('hearings')
        .orderBy('time', descending: true)
        .get();

    final List<pw.Widget> historyWidgets = [];

    for (var doc in historySnap.docs) {
      var h = doc.data() as Map<String, dynamic>;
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
              pw.Text("Date: ${h['nextDate'] ?? 'N/A'} | Recorded by: ${h['savedBy'] ?? 'N/A'}",
                  style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.Text("Note: ${h['note'] ?? 'No notes'}", style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ),
      );
    }

    // --- 2. Build the PDF Layout ---
    pdf.addPage(
      pw.MultiPage(
        pageTheme: pageTheme, // Apply the Watermark Theme here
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
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 20, color: PdfColors.blue900)),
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
              ['Case Number', "${data['caseNo'] ?? 'N/A'} / ${data['caseYear'] ?? ''}"],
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
            child: pw.Text("FINAL JUDGMENT", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14, color: PdfColors.blueGrey800)),
          ),
          pw.Text(data['finalJudgment'] ?? "No judgment history recorded.", style: const pw.TextStyle(fontSize: 10)),

          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 15),
            child: pw.Text("HEARING LOGS", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14, color: PdfColors.blueGrey800)),
          ),

          if (historyWidgets.isEmpty)
            pw.Text("No hearing logs available.", style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey))
          else
            ...historyWidgets,
        ],
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 20),
            child: pw.Text(
              "Page ${context.pageNumber} of ${context.pagesCount} | Generated: ${DateTime.now().toString().split('.')[0]}",
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey),
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }
  void _showConfirm(String id, String type) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: Text("$type Case?"),
      content: Text("Are you sure you want to $type this record?"),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: type == "Delete" ? Colors.red : Colors.teal),
          onPressed: () => type == "Delete" ? _deletePermanently(id) : _restoreCase(id),
          child: Text(type, style: const TextStyle(color: Colors.white)),
        )
      ],
    ));
  }
}