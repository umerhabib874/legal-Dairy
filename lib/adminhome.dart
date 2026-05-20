import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/addcasescreen.dart';
import 'package:dailydiaryfirebase/app_side_drawer.dart';
import 'package:dailydiaryfirebase/show_dateandtime.dart';
import 'package:dailydiaryfirebase/task.dart';
import 'package:dailydiaryfirebase/user_info_section.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:marquee/marquee.dart';
import 'package:printing/printing.dart';
import 'package:table_calendar/table_calendar.dart';
import 'app_state_handler.dart';
import 'package:http/http.dart' as http;
import 'ownerdb.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class AdminhomePage extends StatefulWidget {
  const AdminhomePage({super.key});

  @override
  State<AdminhomePage> createState() => _AdminhomePageState();
}



class _AdminhomePageState extends State<AdminhomePage> {
  Map<String, dynamic>? currentOwner;

  late final CollectionReference tasksCollection;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  Map<DateTime, List<Map<String, dynamic>>> _events = {};
  Map<DateTime, List<dynamic>> _calendarEvents = {};
  @override
  void initState() {
    super.initState();
    AppMemory.saveLastPage("adminHome");


    // 2. Safely initialize the data
    _initializeAppData();
  }
  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'upcoming':
        return Colors.blue;
      case 'complete':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
  Future<void> _initializeAppData() async {
    User? user = FirebaseAuth.instance.currentUser;

    // If OwnerDB is null but we have a Firebase user, re-populate it
    if (OwnerDB.currentOwner == null && user != null) {
      var doc = await FirebaseFirestore.instance
          .collection('owners')
          .doc(user.uid) // Or however you identify your owner doc
          .get();

      if (doc.exists) {
        OwnerDB.currentOwner = doc.data();
        OwnerDB.currentOwner!['docId'] = doc.id;
      }
    }

    // 3. Only initialize the collection AFTER we are sure OwnerDB is not null
    if (OwnerDB.currentOwner != null) {
      tasksCollection = FirebaseFirestore.instance
          .collection('owners')
          .doc(OwnerDB.currentOwner!['docId'])
          .collection('tasks');
      loadCalendarTasks();
    }
  }

  Future<void> loadCalendarTasks() async {
    // Use a local temporary map to collect EVERYTHING first
    Map<DateTime, List<Map<String, dynamic>>> temp = {};

    // --- PART A: LOAD CASES ---
    final taskSnapshot = await tasksCollection.get(); //
    for (var doc in taskSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['status'] == "Complete") continue; //

      String? dateStr = data['nextDate'] ?? data['entryDate'];
      if (dateStr != null && dateStr.isNotEmpty && dateStr != "Completed") {
        try {
          final date = DateTime.parse(dateStr);
          final day = DateTime(date.year, date.month, date.day);
          temp.putIfAbsent(day, () => []).add(Map<String, dynamic>.from(data)..['id'] = doc.id);
        } catch (e) { print("Task Date Error: $e"); }
      }
    }

    // --- PART B: LOAD EVENTS ---
    String ownerId = OwnerDB.currentOwner?['docId'] ?? '';

    if (ownerId.isNotEmpty) {
      var eventSnapshot = await FirebaseFirestore.instance
          .collection('owners')
          .doc(ownerId)
          .collection('events')
          .get();

      for (var doc in eventSnapshot.docs) {
        final data = doc.data();
        if (data['Dates'] != null) {
          try {
            final date = DateTime.parse(data['Dates']);
            final day = DateTime(date.year, date.month, date.day);

            temp.putIfAbsent(day, () => []).add({
              'isPureEvent': true, // Use a unique flag
              'title': data['Name'] ?? 'Event',
            });
          } catch (e) {
            print("Event Error: $e");
          }
        }
      }}


   if(mounted) {
     setState(() {
       _events = temp;
     });
   }
  }
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;
    bool isWeb = MediaQuery.of(context).size.width > 800;
    bool isMobile = w < 600;
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppSideDrawer(
        role: 'Owner',
        currentPage: "Home",
      ),

      appBar: AppBar(
        backgroundColor: Colors.green.shade800,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.menu, size: 28, color: Colors.white),
          onPressed: () {
            // Use the key instead of Scaffold.of(context)
            _scaffoldKey.currentState?.openDrawer();
          },
        ),
        title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Builder(
            builder: (context) {
              // 1. Get the name and handle the null/default case
              String rawName = OwnerDB.currentOwner?['firmName'] ?? 'law agency';

              // 2. Capitalize the first letter safely
              String capitalizedName = rawName.isNotEmpty
                  ? '${rawName[0].toUpperCase()}${rawName.substring(1)}'
                  : rawName;

              return Container(
                width: w * 0.6,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Text(
                      capitalizedName,
                      style: GoogleFonts.playfairDisplay(
                        // Use .clamp to set a minimum of 20 and a maximum of 40
                        // This keeps it responsive on mobile but elegant on PC
                        fontSize: (w * 0.07).clamp(20.0, 40.0),
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      ),
      body: SizedBox(
        width: w,
        height: h,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.only(top: 10.0),
            child: Column(
              children: [
                // Use this in your AdminHome build method
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: w * 0.02),
                  child: Container(
                      width: w * 1.4,
                    height: h * 0.20,
                    margin: const EdgeInsets.all(5),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [
                        BoxShadow(
                            color: Colors.green, blurRadius: 10, offset: Offset(0, 4))
                      ],
                    ),
                    child: // Wrap the Row in IntrinsicHeight to sync their heights
                    IntrinsicHeight(
                      child: Row(
                        // Change this to stretch so both children fill the available vertical space
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 4,
                            child: const UserInfoSection(),
                          ),
                          SizedBox(width: w * 0.01),
                          Expanded(
                            flex: 1,
                            child: const DateTimeContainer(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: h * 0.00),
                Container(
                  margin: const EdgeInsets.all(5),
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(
                          color: Colors.green, blurRadius: 10, offset: Offset(0, 4))
                    ],
                  ),
                  child: TableCalendar(
                    firstDay: DateTime.utc(2022, 1, 1),
                    lastDay: DateTime.utc(2035, 12, 31),
                    focusedDay: _focusedDay,
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    eventLoader: (day) {
                      final date = DateTime(day.year, day.month, day.day);
                      return _events[date] ?? []; // If this list has ANY items, a dot appears
                    },

                    calendarBuilders: CalendarBuilders(
                      prioritizedBuilder: (context, day, focusedDay) {
                        final date = DateTime(day.year, day.month, day.day);
                        final allItems = _events[date] ?? [];

                        // Filter: Look ONLY for actual cases (items that have a status)
                        final activeCases = allItems.where((item) =>
                        item.containsKey('status') && item['status'] != 'Complete'
                        ).toList();

                        // IF NO CASES: Return null so it looks like a normal calendar day
                        // (The markerBuilder below will still put a dot if there is an Event)
                        if (activeCases.isEmpty) return null;

                        // IF THERE IS A CASE: Show the Red/Green box
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        final bool isPast = day.isBefore(today);

                        return Container(
                          margin: const EdgeInsets.all(5.0),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isPast ? Colors.red.shade400 : Colors.green.shade600,
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                          child: Text(
                            '${day.day}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        );
                      },

                      markerBuilder: (context, day, events) {
                        if (events.isEmpty) return const SizedBox();

                        // 1. Separate the data
                        final caseCount = events.where((e) {
                          final data = e as Map<String, dynamic>?;
                          return data?['isPureEvent'] != true;
                        }).length;

                        final bool hasEvent = events.any((e) {
                          final data = e as Map<String, dynamic>?;
                          return data?['isPureEvent'] == true;
                        });

                        return Stack(
                          children: [
                            // --- CASE NUMBER (Left Side) ---
                            if (caseCount > 0)
                              Positioned(
                                right: 10,
                                bottom: 6,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade700, // Different color for Cases
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 1),
                                  ),
                                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                  child: Center(
                                    child: Text(
                                      '$caseCount',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                            // --- EVENT "E" (Right Side) ---
                            if (hasEvent)
                              Positioned(
                                left: 10,
                                bottom: 6,
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    // Get the device width
                                    double screenWidth = MediaQuery.of(context).size.width;

                                    // Logic: If width is less than 600, show 'E', otherwise 'Event'
                                    String label = screenWidth < 600 ? 'E' : 'Event';

                                    return Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: Colors.transparent,
                                        shape: BoxShape.rectangle,
                                        border: Border.all(color: Colors.green.shade700, width: 1),
                                      ),
                                      // On mobile, keep it square for 'E'; on desktop, let it grow for 'Event'
                                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                      child: Center(
                                        child: Text(
                                          label,
                                          style: const TextStyle(
                                            color: Colors.black,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    onDaySelected: (selectedDay, focusedDay) {
                      final date = DateTime(selectedDay.year, selectedDay.month, selectedDay.day);
                      final allItems = _events[date] ?? [];

                      // Check if there are any Cases (not "isPureEvent")
                      bool hasCases = allItems.any((item) => item['isPureEvent'] != true);
                      if(mounted) {
                        setState(() {
                          _selectedDay = selectedDay;
                          _focusedDay = focusedDay;
                        });
                      }
                      // ONLY show the dialog if a Case exists on this day
                      if (hasCases) {
                        _showTasksDialog(selectedDay);
                      }
                    },
                    headerStyle: const HeaderStyle(
                      formatButtonVisible: false,
                      titleCentered: true,
                    ),
                  ),

                ),
                SizedBox(height: h * 0.00),

                Padding(
                  padding: EdgeInsets.symmetric(horizontal: w * 0.01, vertical: 5),
                  child: Container(
                    // REMOVED fixed height: h * 0.25 to prevent vertical overflow
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(horizontal: w * 0.03, vertical: 15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.green.shade800),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.green.withOpacity(0.2), // Softened opacity for a cleaner look
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        )
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min, // Shrinks container to fit children exactly
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // --- SECTION HEADING ---
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Cases",
                              style: GoogleFonts.inter(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.black87,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              "Overview",
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // --- THE TASK BUTTONS ---
                        FutureBuilder<Map<String, int>>(
                          future: fetchAllCounts(),
                          builder: (context, snapshot) {
                            final counts = snapshot.data ?? {'recent': 0, 'pending': 0, 'upcoming': 0};

                            return LayoutBuilder(
                                builder: (context, constraints) {
                                  // Using a Row with Expanded ensures buttons stay side-by-side
                                  // but share the width equally.
                                  return Row(
                                    children: [
                                      Expanded(child: _taskButton('Recent', w, h, 'recent', counts['recent'] ?? 0)),
                                      const SizedBox(width: 8),
                                      Expanded(child: _taskButton('Pending', w, h, 'pending', counts['pending'] ?? 0)),
                                      const SizedBox(width: 8),
                                      Expanded(child: _taskButton('Upcoming', w, h, 'upcoming', counts['upcoming'] ?? 0)),
                                    ],
                                  );
                                }
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: h * 0.00),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: w * 0.01, vertical: 5),
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const TaskScreen()),
                      );
                    },
                    borderRadius: BorderRadius.circular(24),
                    child: StreamBuilder<Map<String, dynamic>>(
                      stream: watchTaskSummary(),
                      builder: (context, snapshot) {
                        final s = snapshot.data ?? {
                          'recent': 0, 'pending': 0, 'upcoming': 0, 'percent': 0.0, 'total': 0, 'completed': 0
                        };

                        final bool isOverloaded = (s['pending'] ?? 0) >= 5;
                        final Color themeColor = isOverloaded ? Colors.red.shade700 : Colors.blue.shade700;
                        final Color barBg = isOverloaded ? Colors.red.shade50 : Colors.blue.shade50;
                        final double progressValue = (s['percent'] ?? 0.0).toDouble();

                        return Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: isOverloaded ? Colors.red.shade200 : Colors.blue.shade100,
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: themeColor.withOpacity(0.08),
                                blurRadius: 15,
                                offset: const Offset(0, 8),
                              )
                            ],
                          ),
                          child: Column(
                            children: [
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // --- LEFT SIDE: TASKS COUNTER & PERCENT ---
                                    Expanded(
                                      flex: 4,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                "Tasks",
                                                style: GoogleFonts.inter(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w900,
                                                  color: themeColor,
                                                ),
                                              ),
                                              if (isOverloaded)
                                                Padding(
                                                  padding: const EdgeInsets.only(left: 4.0),
                                                  child: Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 18),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          // Displaying Total and Complete based on progress field
                                          Text(
                                            "${s['completed']} / ${s['total']} Done",
                                            style: GoogleFonts.inter(
                                              fontSize: 12,
                                              color: isOverloaded ? Colors.red.shade700 : Colors.grey.shade600,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            "${(progressValue * 100).toInt()}% Overall",
                                            style: GoogleFonts.inter(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: themeColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      child: VerticalDivider(color: Colors.grey.shade200, thickness: 1),
                                    ),

                                    // --- RIGHT SIDE: YOUR ORIGINAL STATS ---
                                    Expanded(
                                      flex: 5,
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          _buildMiniRow(Icons.bolt, "Recent", s['recent'], isOverloaded ? Colors.red : Colors.blue),
                                          const SizedBox(height: 6),
                                          _buildMiniRow(Icons.timer_outlined, "Pending", s['pending'], Colors.orange.shade800),
                                          const SizedBox(height: 6),
                                          _buildMiniRow(Icons.event_note, "Upcoming", s['upcoming'], Colors.teal),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),

                              // --- PROGRESS BAR (Driven by Progress field) ---
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: progressValue,
                                  minHeight: 10,
                                  backgroundColor: barBg,
                                  valueColor: AlwaysStoppedAnimation<Color>(themeColor),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),


                const SizedBox(height: 50),
              ],
            ),
          ),
        ),

      ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,


        floatingActionButton: SizedBox(
          height: 70, // Increased from the default 56
          width: 70,  // Increased from the default 56
          child: FloatingActionButton(

            backgroundColor: Colors.green.shade800,
            elevation: 8, // Higher elevation for a more premium look
            shape: const CircleBorder(), // Guarantees a perfect circle
            onPressed: () {
              // Navigate IMMEDIATELY
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddCaseScreen()),
              );
            },
            child: const Icon(
              Icons.add,
              color: Colors.white,
              size: 35, // Larger icon to match larger button
            ),
          ),
        ),
      // Inside your build method's Scaffold
      bottomSheet: Container(
        height: 45,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.green.shade900,
          border: Border(top: BorderSide(color: Colors.white24, width: 1)),
        ),
        child: StreamBuilder<DocumentSnapshot>(
          // 1. Fetch Owner Profile from 'owners' table
          stream: FirebaseFirestore.instance
              .collection('owners')
              .doc(FirebaseAuth.instance.currentUser?.uid)
              .snapshots(),
          builder: (context, ownerSnapshot) {
            if (!ownerSnapshot.hasData) return const SizedBox();

            var ownerData = ownerSnapshot.data!.data() as Map<String, dynamic>?;
            String fName = ownerData?['firmName'] ?? "Legal Associates";
            String oName = ownerData?['name'] ?? "Admin";

            return StreamBuilder<QuerySnapshot>(
              // 2. Fetch Today's Cases
              stream: tasksCollection
                  .where('entryDate', isEqualTo: DateTime.now().toIso8601String().split('T')[0])
                  .snapshots(),
              builder: (context, taskSnapshot) {
                String taskNames = "";
                if (taskSnapshot.hasData && taskSnapshot.data!.docs.isNotEmpty) {
                  taskNames = taskSnapshot.data!.docs
                      .map((doc) => "📁 ${doc['title']}")
                      .join("   |   ");
                } else {
                  taskNames = "No cases registered today";
                }

                // 3. Combine everything into the scrolling text
                String marqueeText =
                    "🏛️ $fName   |   👤 Owner: $oName   |   📅 ${DateTime.now().toString().split(' ')[0]}   |   Today's Cases: $taskNames          ";

                return Marquee(
                  text: marqueeText,
                  style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500
                  ),
                  scrollAxis: Axis.horizontal,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  blankSpace: 100.0,
                  velocity: 40.0, // Adjust speed here
                  pauseAfterRound: const Duration(seconds: 1),
                  startPadding: 10.0,
                  accelerationDuration: const Duration(seconds: 1),
                  accelerationCurve: Curves.linear,
                );
              },
            );
          },
        ),
      ),
        );

  }

  Stream<Map<String, dynamic>> watchTaskSummary() {
    // Get the current owner ID from your OwnerDB
    final String? ownerId = OwnerDB.currentOwner?['docId'];

    if (ownerId == null) {
      return Stream.value({
        'recent': 0, 'pending': 0, 'upcoming': 0, 'percent': 0.0, 'total': 0, 'completed': 0
      });
    }

    return FirebaseFirestore.instance
        .collection('owners')
        .doc(ownerId)
        .collection('employeetask')
        .where('status', isNotEqualTo: 'Complete')// Sub-collection name
        .snapshots()
        .map((snapshot) {

      int recent = 0;
      int pending = 0;
      int upcoming = 0;
      int completed = 0;
      int total = snapshot.docs.length;

      DateTime now = DateTime.now();
      DateTime today = DateTime(now.year, now.month, now.day);
      DateTime sevenDaysAgo = today.subtract(const Duration(days: 7));

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final String status = data['status'] ?? 'In Progress';

        // Parsing dates (Assumes format 'yyyy-MM-dd')
        DateTime? entryDate = data['entryDate'] != null ? DateTime.tryParse(data['entryDate']) : null;
        DateTime? dueDate = data['dueDate'] != null ? DateTime.tryParse(data['dueDate']) : null;

        // 1. RECENT: Entry date is exactly today
        if (entryDate != null && entryDate.isAtSameMomentAs(today)) {
          recent++;
        }

        // 2. PENDING: Due date has passed AND still In Progress
        if (dueDate != null && dueDate.isBefore(today) && status == 'In Progress') {
          pending++;
        }

        // 3. UPCOMING: Created within the last 7 days
        if (entryDate != null && entryDate.isAfter(sevenDaysAgo)) {
          upcoming++;
        }

        // 4. COMPLETED: Based on the status field
        if (status == 'Complete') {
          completed++;
        }
      }

      // Progress percentage based on completed tasks
      double percent = total > 0 ? completed / total : 0.0;

      return {
        'recent': recent,
        'pending': pending,
        'upcoming': upcoming,
        'completed': completed,
        'total': total,
        'percent': percent,
      };
    });
  }
  void _showTasksDialog(DateTime day) {
    final date = DateTime(day.year, day.month, day.day);

    // Filter the list to ONLY include Cases
    final tasksToDisplay = (_events[date] ?? [])
        .where((item) => item['isPureEvent'] != true)
        .toList();

    if (tasksToDisplay.isEmpty) return;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Manage Case: ${day.day}/${day.month}/${day.year}",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: tasksToDisplay.isEmpty
            ? const Text("No cases scheduled.")
            : SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: tasksToDisplay.length,
            itemBuilder: (context, index) {
              final task = tasksToDisplay[index];
              final noteController = TextEditingController();
              final nextDateController = TextEditingController();
              final judgmentController = TextEditingController();

              // We use tempStatus to allow the dropdown to change the UI dynamically
              String tempStatus = task['status'] ?? 'Continue';

              return StatefulBuilder(
                builder: (context, setDialogState) {
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    elevation: 3,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // --- 1. TITLE & STATUS PICKER ---
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(task['title'].toString().toUpperCase(),
                                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.green.shade900)),
                              ),
                              DropdownButton<String>(
                                value: tempStatus,
                                underline: Container(), // Removes default line
                                icon: Icon(Icons.edit, size: 16, color: Colors.green.shade800),
                                items: ["Continue", "Complete",].map((s) =>
                                    DropdownMenuItem(value: s, child: Text(s, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _getStatusColor(s))))).toList(),
                                onChanged: (val) {
                                  setDialogState(() => tempStatus = val!);
                                },
                              ),
                            ],
                          ),
                          const Divider(),

// --- FULL CASE DETAILS (TWO COLUMNS) ---
                          LayoutBuilder(
                            builder: (context, constraints) {
                              // Determine if we are on a narrow screen (like a phone)
                              bool isMobile = constraints.maxWidth < 600;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildResponsiveSection([
                                    _buildDetailRow(Icons.gavel, "Title", task['title']),
                                    _buildDetailRow(Icons.numbers, "Case No", "${task['caseNo']}/${task['caseYear']}"),
                                  ], isMobile),

                                  _buildResponsiveSection([
                                    _buildDetailRow(Icons.person, "On Behalf Of", task['onBehalfOf']),
                                    _buildDetailRow(Icons.person_outline, "Respondent", task['respondentName']),
                                  ], isMobile),

                                  _buildResponsiveSection([
                                    _buildDetailRow(Icons.account_balance, "Court Name", task['courtName']),
                                    _buildDetailRow(Icons.phone, "Contact No", task['contactNo']),
                                  ], isMobile),

                                  _buildResponsiveSection([
                                    _buildDetailRow(Icons.category, "Case Type", task['caseType']),
                                    _buildDetailRow(Icons.assignment, "Filed Under/Section", task['filedUnder']),
                                  ], isMobile),
                                ],
                              );
                            },
                          ),

                          const Divider(),

                          // --- 3. DYNAMIC INPUT FIELDS ---
                          if (tempStatus == "Complete") ...[
                            const Text("Final Judgment Result:", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                            const SizedBox(height: 5),
                            TextField(
                              controller: judgmentController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: "Enter the final decision...",
                                fillColor: Colors.red.shade50,
                                filled: true,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ] else ...[
                            const Text("Next Hearing Details:", style: TextStyle(fontWeight: FontWeight.bold)),
                            TextField(
                              controller: nextDateController,
                              readOnly: true,
                              decoration: const InputDecoration(
                                  labelText: "Select Next Date",
                                  suffixIcon: Icon(Icons.event, color: Colors.blue)
                              ),
                              onTap: () async {
                                DateTime? picked = await showDatePicker(
                                    context: context,
                                    initialDate: DateTime.now(),
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100));
                                if (picked != null) {
                                  setDialogState(() => nextDateController.text = picked.toIso8601String().split('T')[0]);
                                }
                              },
                            ),
                          ],

                          TextField(
                            controller: noteController,
                            decoration: const InputDecoration(labelText: "Hearing Note / Current Result"),
                          ),

                          const SizedBox(height: 15),

                          // --- 4. ACTION BUTTON ---
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: tempStatus == "Complete" ? Colors.red.shade900 : Colors.green.shade800,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                              ),
                              // Look for this button inside your AlertDialog builder
                              onPressed: () async {
                                // 1. MANDATORY DATE VALIDATION
                                // If the status is NOT "Complete", the user MUST select a next date.
                                if (tempStatus != "Complete" && nextDateController.text.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      elevation: 0,
                                      behavior: SnackBarBehavior.floating,
                                      backgroundColor: Colors.transparent,
                                      content: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(15),
                                          border: Border.all(color: Colors.red.shade200, width: 2),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.red.withOpacity(0.1),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            )
                                          ],
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.error_outline, color: Colors.red.shade700),
                                            const SizedBox(width: 12),
                                            const Text(
                                              "Selection Required: Next Date",
                                              style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                  return; // Stop execution if date is missing
                                }

                                // 2. JUDGMENT VALIDATION
                                if (tempStatus == "Complete" && judgmentController.text.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text("Judgment text is required.")));
                                  return;
                                }

                                // 3. PERFORM THE UPDATE
                                // nextDateController.text is now guaranteed to have a valid date string
                                await _updateCaseFromCalendar(
                                    docId: task['id'],
                                    status: tempStatus,
                                    nextDate: nextDateController.text,
                                    previousDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                    note: noteController.text,
                                    judgment: judgmentController.text,
                                    existingJudgment: task['finalJudgment'] ?? ""
                                );

                                // 4. CHECK IF MOUNTED
                                // This prevents the "Unexpected null value" error by ensuring the
                                // widget still exists in the tree before attempting to use 'context'.
                                if (!mounted) return;

                                // 5. SAFE NAVIGATION
                                Navigator.of(context).pop();

                                // 6. REFRESH DATA
                                loadCalendarTasks();
                              },
                              child: Text(tempStatus == "Complete" ? "Finalize & Close Case" : "Update Case Record", style: const TextStyle(color: Colors.white)),
                            ),
                          ),

                          const Divider(),
                          const Text("Previous History:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey)),
                          SizedBox(height: 80, child: _buildHearingMiniList(task['id'])),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await _generateCasesPdf(day);
            },
            child: const Text(
              "Generate PDF",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),

          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }
  Widget _buildResponsiveSection(List<Widget> children, bool isMobile) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Wrap(
        spacing: 10, // Horizontal space between items
        runSpacing: 12, // Vertical space when items wrap
        children: children.map((widget) {
          return SizedBox(
            // On mobile, take full width. On desktop, take half (minus spacing).
            width: isMobile ? double.infinity : (500 / 2) - 10,
            child: widget,
          );
        }).toList(),
      ),
    );
  }

  // --- Reusable Detail Row ---
  Widget _buildMiniRow(IconData icon, String label, int count, Color color) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Text(label, style: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade700, fontWeight: FontWeight.w500)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
          child: Text("$count", style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
        ),
      ],
    );
  }
  Future<Map<String, dynamic>> fetchTaskSummary() async {
    if (OwnerDB.currentOwner == null) return {'recent': 0, 'pending': 0, 'upcoming': 0, 'percent': 0.0};

    final snapshot = await FirebaseFirestore.instance
        .collection('owners')
        .doc(OwnerDB.currentOwner!['docId'])
        .collection('employeetask')
        .get();

    int recent = 0; int pending = 0; int upcoming = 0; int completed = 0;
    final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

    for (var doc in snapshot.docs) {
      final data = doc.data();
      DateTime? date = DateTime.tryParse(data['entryDate'] ?? '');
      String status = data['status'] ?? '';
      if (date == null) continue;
      DateTime normDate = DateTime(date.year, date.month, date.day);

      if (status == 'Complete') completed++;

      if (normDate.isAtSameMomentAs(today)) recent++;
      else if (normDate.isBefore(today) && status != 'Complete') pending++;
      else if (normDate.isAfter(today)) upcoming++;
    }

    double percent = snapshot.docs.isEmpty ? 0.0 : (completed / snapshot.docs.length);

    return {
      'recent': recent,
      'pending': pending,
      'upcoming': upcoming,
      'percent': percent,
      'total': snapshot.docs.length // Added total for reference
    };
  }
  Future<void> _updateCaseFromCalendar({
    required String docId,
    required String status,
    required String nextDate,
    required String previousDate,
    required String note,
    String? judgment,
    String? existingJudgment,
  }) async {
    final batch = FirebaseFirestore.instance.batch();
    final taskRef = tasksCollection.doc(docId);
    final hearingRef = taskRef.collection('hearings').doc();

    // Prepare Judgment String (Exactly like Task Page)
    String finalJudgText = existingJudgment ?? "";
    if (status == "Complete" && judgment != null && judgment.isNotEmpty) {
      String timestamp = DateTime.now().toString().split('.')[0];
      finalJudgText = "[$timestamp by ${currentOwner?['name']}]:\n${judgment.trim()}\n---\n" + finalJudgText;
    }

    // 1. Update Main Task Document
    batch.update(taskRef, {
      'status': status,
      'nextDate': status == "Complete" ? "Completed" : (nextDate.isEmpty ? "Not Scheduled" : nextDate),
      'lastHearingDate': previousDate,
      'lastNote': note,
      'finalJudgment': finalJudgText, // This saves the judgment to the task
    });

    // 2. Add to History (Hearings sub-collection)
    batch.set(hearingRef, {
      'hearingDate': previousDate,
      'nextDate': status == "Complete" ? "Completed" : nextDate,
      'note': note,
      'time': FieldValue.serverTimestamp(),
      'savedBy': currentOwner?['name'] ?? 'Admin',
    });

    await batch.commit();
  }
  Widget _buildHearingMiniList(String docId) {
    return StreamBuilder<QuerySnapshot>(
      stream: tasksCollection.doc(docId).collection('hearings').orderBy('time', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        var docs = snapshot.data!.docs;
        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, i) {
            var h = docs[i].data() as Map<String, dynamic>;
            return Text("•Next Hearing Date: ${h['nextDate']} | Previous Notes: ${h['note']}", style: const TextStyle(fontSize: 11));
          },
        );
      },
    );
  }
  Widget _taskButton(String title, double w, double h, String filter, int count) {
    Color baseColor;
    Color bgColor;
    IconData icon;

    switch (title) {
      case 'Recent':
        baseColor = const Color(0xFF2196F3);
        bgColor = const Color(0xFFE3F2FD); // Fixed hex (was FDE6)
        icon = Icons.history_rounded;
        break;
      case 'Pending':
        baseColor = const Color(0xFFFF9800);
        bgColor = const Color(0xFFFFF3E0);
        icon = Icons.pending_actions_rounded;
        break;
      default:
        baseColor = const Color(0xFF009688);
        bgColor = const Color(0xFFE0F2F1);
        icon = Icons.event_available_rounded;
    }

    // Define responsive sizes for Web vs Mobile
    double buttonWidth = w > 600 ? 160 : w * 0.24;
    double iconSize = (w * 0.045).clamp(20.0, 28.0);
    double fontSize = (w * 0.020).clamp(11.0, 14.0);

    return Container(
      // REMOVED fixed height to let Column + Padding define it
      width: buttonWidth,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: baseColor.withOpacity(0.15),
            blurRadius: 12,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showFilteredCasesSheet(filter),
          borderRadius: BorderRadius.circular(20),
          child: Column(
            // PREVENTS OVERFLOW: Column only takes space of its children
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: baseColor,
                      size: iconSize,
                    ),
                  ),
                  if (count > 0)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        child: Text(
                          '$count',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // FLEXIBLE ensures text won't push icon out of the box
              Flexible(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: baseColor,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Future<Map<String, int>> fetchAllCounts() async {
    // Ensure we have an owner logged in
    if (OwnerDB.currentOwner == null) return {'recent': 0, 'pending': 0, 'upcoming': 0};

    final snapshot = await FirebaseFirestore.instance
        .collection('owners')
        .doc(OwnerDB.currentOwner!['docId'])
        .collection('tasks')
        .get();

    int recent = 0;
    int pending = 0;
    int upcoming = 0;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (var doc in snapshot.docs) {
      final data = doc.data();
      String? entryDateStr = data['entryDate'];
      String status = (data['status'] ?? "Continue").toString();

      if (entryDateStr != null && entryDateStr.isNotEmpty) {
        try {
          DateTime entryDate = DateTime.parse(entryDateStr);
          DateTime normalizedEntry = DateTime(entryDate.year, entryDate.month, entryDate.day);

          // Logic Implementation:
          if (normalizedEntry.isAtSameMomentAs(today)) {
            recent++;
          } else if (normalizedEntry.isBefore(today) && status != "Complete") {
            pending++;
          } else if (normalizedEntry.isAfter(today)) {
            upcoming++;
          }
        } catch (e) {
          debugPrint("Error parsing date: $e");
        }
      }
    }
    return {'recent': recent, 'pending': pending, 'upcoming': upcoming};
  }
  void _showFilteredCasesSheet(String filterType) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.8,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          expand: false,
          builder: (context, scrollController) {
            return StreamBuilder<QuerySnapshot>(
              // Note: Replace 'tasksCollection' with your actual firestore collection reference
              stream: FirebaseFirestore.instance
                  .collection('owners')
                  .doc(OwnerDB.currentOwner!['docId']) // Target the specific owner
                  .collection('tasks')                 // Target their specific tasks
                  .orderBy('entryDate', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("No Data Found"));
                }

                // 1. Get Today's Date normalized to Midnight
                final now = DateTime.now();
                final today = DateTime(now.year, now.month, now.day);

                // 2. Filter Logic
                final filteredDocs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  String? entryDateStr = data['entryDate']?.toString().trim();
                  String status = (data['status'] ?? "Continue").toString();
                  print("Checking Case Date: $entryDateStr against Filter: $filterType");
                  print("Status is: $status");

                  if (entryDateStr == null || entryDateStr.isEmpty) return false;

                  try {
                    // Parse the YYYY-MM-DD string
                    DateTime entryDate = DateTime.parse(entryDateStr);
                    // Normalize entry date to Midnight for clean comparison
                    DateTime normalizedEntry = DateTime(entryDate.year, entryDate.month, entryDate.day);

                    // LOGIC BLOCK
                    if (filterType == 'recent') {
                      // Exactly Toda
                      return normalizedEntry.isAtSameMomentAs(today);
                    }

                    if (filterType == 'pending') {
                      // Strictly before Today AND not complete
                      return normalizedEntry.isBefore(today) && status != "Complete";
                    }

                    if (filterType == 'upcoming') {
                      // Strictly after Today
                      return normalizedEntry.isAfter(today);
                    }

                    return false; // Safety fallback
                  } catch (e) {
                    debugPrint("Error parsing date '$entryDateStr': $e");
                    return true;
                  }
                }).toList();

                return Column(
                  children: [
                    const SizedBox(height: 12),
                    // Drag Handle
                    Container(
                        width: 50,
                        height: 5,
                        decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(10)
                        )
                    ),

                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                          "$filterType Cases (${filteredDocs.length})",
                          style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade900
                          )
                      ),
                    ),
                    const Divider(),

                    Expanded(
                      child: filteredDocs.isEmpty
                          ? Center(
                          child: Text(
                              "No $filterType cases found.",
                              style: GoogleFonts.poppins(color: Colors.grey)
                          )
                      )
                          : ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        itemCount: filteredDocs.length,
                        itemBuilder: (context, index) {
                          final data = filteredDocs[index].data() as Map<String, dynamic>;
                          // Use your existing detail card widget here
                          return _buildFullDetailCard(data);
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
  Future<void> _generateCasesPdf(DateTime day) async {
    final date = DateTime(day.year, day.month, day.day);
    final tasks = _events[date] ?? [];

    if (tasks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No cases for this date")));
      return;
    }

    // --- LOGO FETCHING LOGIC ---
    pw.MemoryImage? profileImage;
    final String? logoData = OwnerDB.currentOwner?['logoUrl'];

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

    final pdf = pw.Document();

    // Define the Page Theme with the Watermark Background
    final pageTheme = pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(12),
      buildBackground: (pw.Context context) {
        if (profileImage == null) return pw.SizedBox();
        return pw.FullPage(
          ignoreMargins: true,
          child: pw.Center(
            child: pw.Opacity(
              opacity: 0.1,
              child: pw.Image(profileImage, width: 300),
            ),
          ),
        );
      },
    );

    final List<List<String>> tableData = [];
    for (int i = 0; i < tasks.length; i++) {
      final task = tasks[i];
      // ... (Your Firestore fetching logic remains exactly the same)
      tableData.add([
        "${i + 1}",
        "${task['caseNo'] ?? ''}\n${task['caseYear'] ?? ''}",
        (task['title'] ?? "").toString().toUpperCase(),
        task['onBehalfOf'] ?? '',
        task['courtName'] ?? '',
        "-", // Placeholder for history
        "",
      ]);
    }

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pageTheme, // Applied the theme here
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
                      child: pw.Image(profileImage),
                    ),
                  pw.Text(
                    OwnerDB.currentOwner?['firmName'] ?? "Law Firm",
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
            ],
          );
        },
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 10),
            child: pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey),
            ),
          );
        },
        build: (pw.Context context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text("Daily List: ${day.day}/${day.month}/${day.year}", style: const pw.TextStyle(fontSize: 9)),
              pw.Text("Total Cases: ${tasks.length}", style: const pw.TextStyle(fontSize: 9)),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['S#', 'Case No', 'Title', 'Client', 'Judge', 'History', 'Notes'],
            data: tableData,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
            cellStyle: const pw.TextStyle(fontSize: 7),
            columnWidths: {
              0: const pw.FixedColumnWidth(20),
              1: const pw.FixedColumnWidth(45),
              2: const pw.FlexColumnWidth(2.5),
              3: const pw.FlexColumnWidth(1.2),
              4: const pw.FlexColumnWidth(1.2),
              5: const pw.FlexColumnWidth(2.0),
              6: const pw.FixedColumnWidth(40),
            },
            border: pw.TableBorder.all(width: 0.3, color: PdfColors.grey500),
            cellPadding: const pw.EdgeInsets.all(3),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }
  Widget _buildFullDetailCard(Map<String, dynamic> data) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      elevation: 3,
      child: ExpansionTile(
        leading: const CircleAvatar(
          backgroundColor: Colors.green,
          child: Icon(Icons.gavel, color: Colors.white, size: 20),
        ),
        title: Text(data['title']?.toString().toUpperCase() ?? "UNTITLED",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87)),
        subtitle: Text("Client: ${data['onBehalfOf'] ?? 'N/A'}", style: const TextStyle(fontSize: 12)),
        childrenPadding: const EdgeInsets.all(16),
        expandedAlignment: Alignment.topLeft,
        children: [
          const Divider(),
          _infoRow(Icons.category, "Case Type", data['caseType']),
          _infoRow(Icons.tag, "Case Number", "${data['caseNo']} / ${data['caseYear']}"),
          _infoRow(Icons.account_balance, "Court", data['courtName']),
          _infoRow(Icons.person, "Respondent", data['respondentName']),
          _infoRow(Icons.description, "Filed Under/Section", data['filedUnder']),
          _infoRow(Icons.work, "Opp. Advocate", data['advocateName']),
          _infoRow(Icons.phone, "Opp. Contact", data['advocateNo']),
          _infoRow(Icons.assignment_ind, "Assigned To", data['assignedTo']),
          _infoRow(Icons.calendar_month, "Entry Date", data['entryDate']),
          _infoRow(Icons.event_repeat, "Next Date", data['nextDate']),
          _infoRow(Icons.info, "Status", data['status']),
          const SizedBox(height: 10),
          const Text("Last Notes:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          Text(data['lastNote'] ?? "No notes available", style: const TextStyle(fontSize: 13, color: Colors.black54)),

          if (data['finalJudgment'] != null && data['finalJudgment'].toString().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("JUDGMENT RECORD:", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 11)),
                  Text(data['finalJudgment'], style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
  Widget _buildDetailRow(IconData icon, String label, dynamic value, {bool isFullWidth = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: Colors.green.shade700),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          (value == null || value.toString().isEmpty) ? "N/A" : value.toString(),
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
          // If it's a note or judgment, let it wrap. Otherwise, keep it to 1 line.
          maxLines: isFullWidth ? 10 : 1,
          overflow: isFullWidth ? TextOverflow.visible : TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.green.shade700),
          const SizedBox(width: 8),
          Text("$label: ", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          Expanded(child: Text(value?.toString() ?? "N/A", style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }

}
class MyDonutPainter extends CustomPainter {
  final double percentage;
  final Color activeColor;
  final Color backgroundColor;

  MyDonutPainter({required this.percentage, required this.activeColor, required this.backgroundColor});

  @override
  void paint(Canvas canvas, Size size) {
    double strokeWidth = 14;
    Rect rect = Offset.zero & size;
    Paint bgPaint = Paint()..color = backgroundColor..strokeWidth = strokeWidth..style = PaintingStyle.stroke;
    Paint activePaint = Paint()
      ..shader = LinearGradient(colors: [activeColor, activeColor.withOpacity(0.5)]).createShader(rect)
      ..strokeWidth = strokeWidth..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, 0, 2 * 3.14159, false, bgPaint);
    canvas.drawArc(rect, -1.5708, 2 * 3.14159 * percentage, false, activePaint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}