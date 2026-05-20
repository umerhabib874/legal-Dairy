import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'ownerdb.dart';

class AddCaseScreen extends StatefulWidget {
  final Map<String, dynamic>? task;
  final String? docId;

  const AddCaseScreen({super.key, this.task, this.docId});

  @override
  State<AddCaseScreen> createState() => _AddCaseScreenState();
}

class _AddCaseScreenState extends State<AddCaseScreen> {
  final _formKey = GlobalKey<FormState>();
  final CollectionReference tasksCollection = OwnerDB.tasksCollection;
  bool _hasShownResearch = false;
  List<String> savedCourts = [];
  late TextEditingController titleCtrl, yearCtrl, noCtrl, behalfCtrl,
      contactCtrl, respondentCtrl, filedUnderCtrl, advNameCtrl, refCtrl,
      courtCtrl, nextDateCtrl, judgmentInputCtrl, noteCtrl, entryDate;

  // DROPDOWN STATE VARIABLES
  String currentStatus = 'Continue';
  String? selectedCaseType;
  String _lastSearchQuery = "";
  bool _isSearching = false;
  List<Map<String, dynamic>> employeeList = [];
  List<String> selectedEmployeeIds = [];
  List<String> savedCaseTypes = [];
  final List<String> defaultCaseTypes = ["Civil", "Criminal", "Family", "Taxation", "Others"];
  List<String> savedSections = [];
  List<String> savedBehalfTypes = [];
  String existingJudgments = "";
  String? currentUserName;
  late TextEditingController typeCtrl;
  late FocusNode typeFocusNode;
  @override
  void initState() {
    super.initState();
    _loadUserIdentity();
    _fetchSavedCourts();
    _fetchEmployees();
    _fetchSavedSections();
    _fetchSavedBehalfTypes();
    _fetchSavedCaseTypes();
    selectedCaseType = widget.task?['caseType'];

    // Initialize Controllers (Removed typeCtrl as it's now a Dropdown)
    titleCtrl = TextEditingController(text: widget.task?['title'] ?? '');
    typeCtrl = TextEditingController(text: widget.task?['caseType'] ?? '');
    typeFocusNode = FocusNode();
    typeFocusNode = FocusNode();
    yearCtrl = TextEditingController(text: widget.task?['caseYear'] ?? '');
    noCtrl = TextEditingController(text: widget.task?['caseNo'] ?? '');
    behalfCtrl = TextEditingController(text: widget.task?['onBehalfOf'] ?? '');
    contactCtrl = TextEditingController(text: widget.task?['contactNo'] ?? '');
    respondentCtrl = TextEditingController(text: widget.task?['respondentName'] ?? '');
    filedUnderCtrl = TextEditingController(text: widget.task?['filedUnder'] ?? '');
    refCtrl = TextEditingController(text: widget.task?['reference'] ?? '');
    courtCtrl = TextEditingController(text: widget.task?['courtName'] ?? '');
    nextDateCtrl = TextEditingController(text: widget.task?['nextDate'] ?? '');
    judgmentInputCtrl = TextEditingController();
    noteCtrl = TextEditingController(text: widget.task?['lastNote'] ?? '');
    entryDate = TextEditingController(
        text: widget.task?['entryDate'] ?? DateTime.now().toIso8601String().split('T')[0]
    );

    // Set Initial Dropdown Values
    currentStatus = widget.task?['status'] ?? 'Continue';

    // Logic to handle existing case type if editing
    String? existingType = widget.task?['caseType'];

    existingJudgments = widget.task?['finalJudgment'] ?? "";
  }
  void _fetchEmployees() async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    var snapshot = await FirebaseFirestore.instance
        .collection('owners')
        .doc(currentUser.uid)
        .collection('employees')
        .get();

    setState(() {
      employeeList = snapshot.docs.map((doc) => {
        'id': doc.id,
        'name': doc['name'] ?? 'Unknown',
        'designation': doc['designation'] ?? 'Staff',
      }).toList();

      // If editing, load the existing list of assigned IDs
      if (widget.task?['assignedEmployeeIds'] != null) {
        selectedEmployeeIds = List<String>.from(widget.task?['assignedEmployeeIds']);
      }
    });
  }
   void _fetchSavedCourts() async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    var snapshot = await FirebaseFirestore.instance
        .collection('owners')
        .doc(currentUser.uid)
        .collection('court_list')
        .get();

    setState(() {
      savedCourts = snapshot.docs.map((doc) => doc['name'] as String).toList();
    });
  }

// Save the court name if it's new
  Future<void> _checkAndSaveCourt(String courtName) async {
    if (courtName.isEmpty) return;
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final docRef = FirebaseFirestore.instance
        .collection('owners')
        .doc(currentUser.uid)
        .collection('court_list');

    // Check if it exists in local list first to avoid extra Firebase calls
    if (!savedCourts.contains(courtName)) {
      await docRef.add({'name': courtName});
      _fetchSavedCourts(); // Refresh list
    }
  }
  void _fetchSavedCaseTypes() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    var snapshot = await FirebaseFirestore.instance
        .collection('owners').doc(user.uid).collection('case_types_list').get();

    setState(() {
      List<String> fromDb = snapshot.docs.map((doc) => doc['name'] as String).toList();
      // Combine defaults with database entries
      savedCaseTypes = {...defaultCaseTypes, ...fromDb}.toList();
    });
  }

  Future<void> _checkAndSaveCaseType(String name) async {
    if (name.isEmpty || savedCaseTypes.contains(name)) return;
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('owners').doc(user.uid).collection('case_types_list').add({'name': name});
    _fetchSavedCaseTypes();
  }

  Future<void> _deleteCaseType(String name) async {
    if (defaultCaseTypes.contains(name)) return; // Don't delete system defaults
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    var snap = await FirebaseFirestore.instance.collection('owners').doc(user.uid).collection('case_types_list').where('name', isEqualTo: name).get();
    for (var doc in snap.docs) { await doc.reference.delete(); }
    _fetchSavedCaseTypes();
  }
// Delete a court name
  Future<void> _deleteCourt(String courtName) async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    var snapshot = await FirebaseFirestore.instance
        .collection('owners')
        .doc(currentUser.uid)
        .collection('court_list')
        .where('name', isEqualTo: courtName)
        .get();

    for (var doc in snapshot.docs) {
      await doc.reference.delete();
    }
    _fetchSavedCourts(); // Refresh
  }
  void _fetchSavedSections() async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    var snapshot = await FirebaseFirestore.instance
        .collection('owners').doc(currentUser.uid).collection('sections_list').get();
    setState(() {
      savedSections = snapshot.docs.map((doc) => doc['name'] as String).toList();
    });
  }

  void _fetchSavedBehalfTypes() async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    var snapshot = await FirebaseFirestore.instance
        .collection('owners').doc(currentUser.uid).collection('behalf_list').get();
    setState(() {
      savedBehalfTypes = snapshot.docs.map((doc) => doc['name'] as String).toList();
    });
  }
  // SAVE FUNCTIONS
  Future<void> _checkAndSaveSection(String name) async {
    if (name.isEmpty || savedSections.contains(name)) return;
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('owners').doc(user.uid).collection('sections_list').add({'name': name});
    _fetchSavedSections();
  }

  Future<void> _checkAndSaveBehalf(String name) async {
    if (name.isEmpty || savedBehalfTypes.contains(name)) return;
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('owners').doc(user.uid).collection('behalf_list').add({'name': name});
    _fetchSavedBehalfTypes();
  }

// DELETE FUNCTIONS
  Future<void> _deleteSection(String name) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    var snap = await FirebaseFirestore.instance.collection('owners').doc(user.uid).collection('sections_list').where('name', isEqualTo: name).get();
    for (var doc in snap.docs) { await doc.reference.delete(); }
    _fetchSavedSections();
  }

  Future<void> _deleteBehalf(String name) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    var snap = await FirebaseFirestore.instance.collection('owners').doc(user.uid).collection('behalf_list').where('name', isEqualTo: name).get();
    for (var doc in snap.docs) { await doc.reference.delete(); }
    _fetchSavedBehalfTypes();
  }

  void _loadUserIdentity() {
    setState(() {
      currentUserName = OwnerDB.currentEmployee != null
          ? OwnerDB.currentEmployee!['name']
          : (OwnerDB.currentOwner?['name'] ?? 'Admin');
    });
  }

  void _showRelatedJudgments(String query) async {
    String searchKey = query.trim().toLowerCase();
    if (searchKey.isEmpty || searchKey.length < 3) return;
    if (searchKey == _lastSearchQuery) return;

    final String? ownerId = FirebaseAuth.instance.currentUser?.uid;
    if (ownerId == null) return;

    setState(() => _isSearching = true);

    List<Map<String, dynamic>> results = [];
    try {
      // 1. Reference the sub-collections correctly using the ownerId
      final ownerDocRef = FirebaseFirestore.instance.collection('owners').doc(ownerId);

      // Updated Paths: owners/{ownerId}/tasks  AND  owners/{ownerId}/judgment
      var taskSnap = await ownerDocRef.collection('tasks').where('status', isEqualTo: 'Complete').get();
      var judSnap = await ownerDocRef.collection('judgment').get();

      print("DEBUG: Found ${taskSnap.docs.length} tasks and ${judSnap.docs.length} library entries");

      // Process Tasks
      for (var doc in taskSnap.docs) {
        var data = doc.data();
        String title = (data['title'] ?? "").toString().toLowerCase();
        if (title.contains(searchKey)) {
          results.add({
            'title': data['title'],
            'judgment': data['finalJudgment'] ?? data['judgment'] ?? "",
            'source': 'Previous Case history'
          });
        }
      }

      // Process Library Judgments
      for (var doc in judSnap.docs) {
        var data = doc.data();
        String title = (data['title'] ?? "").toString().toLowerCase();
        if (title.contains(searchKey)) {
          results.add({
            'title': data['title'],
            'judgment': data['finaljudgment'] ?? data['finalJudgment'] ?? "",
            'source': 'Legal Library'
          });
        }
      }

      setState(() {
        _isSearching = false;
        _lastSearchQuery = searchKey;
      });

      if (results.isNotEmpty) {
        setState(() => _hasShownResearch = true);
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _displayResultsSheet(results, query);
        });
      } else {
        print("DEBUG: No match found for '$searchKey' in sub-collections.");
      }
    } catch (e) {
      setState(() => _isSearching = false);
      print("DEBUG: Firestore Error: $e");
    }
  }
  @override
  void dispose() {
    typeCtrl.dispose();
    typeFocusNode.dispose(); // Don't forget to dispose!
    super.dispose();
  }
  void _displayResultsSheet(List<Map<String, dynamic>> results, String query) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Crucial for showing above keyboard
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom), // Adjust for keyboard
        child: Container(
          padding: const EdgeInsets.all(20),
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
          ),
          child: Column(
            children: [
              Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
              const SizedBox(height: 15),
              Text("Suggestions for '$query'", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16)),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, i) => Card(
                    elevation: 0,
                    color: Colors.green.shade50,
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    child: ListTile(
                      title: _highlightText(results[i]['title'], query),
                      subtitle: Text("Source: ${results[i]['source']}"),
                      onTap: () {
                        Navigator.pop(context); // Close sheet
                        _viewJudgmentDialog(results[i]); // Open details
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _highlightText(String text, String query) {
    if (query.isEmpty || !text.toLowerCase().contains(query.toLowerCase())) {
      return Text(text, style: const TextStyle(fontWeight: FontWeight.bold));
    }
    final String lowercaseText = text.toLowerCase();
    final String lowercaseQuery = query.toLowerCase();
    final int start = lowercaseText.indexOf(lowercaseQuery);

    return RichText(
      text: TextSpan(
        style: const TextStyle(color: Colors.black, fontSize: 14),
        children: [
          TextSpan(text: text.substring(0, start)),
          TextSpan(
            text: text.substring(start, start + query.length),
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, backgroundColor: Colors.yellowAccent),
          ),
          TextSpan(text: text.substring(start + query.length)),
        ],
      ),
    );
  }

  void _viewJudgmentDialog(Map<String, dynamic> item) {
    showDialog(context: context, builder: (c) => AlertDialog(
      title: Text(item['title']),
      content: SingleChildScrollView(child: SelectableText(item['judgment'])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text("CLOSE")),
        ElevatedButton(onPressed: () { judgmentInputCtrl.text = item['judgment']; Navigator.pop(c); }, child: const Text("USE THIS"))
      ],
    ));
  }

  Future<void> _saveCase() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("All fields are required!"), backgroundColor: Colors.redAccent)
      );
      return;
    }

    // 1. Show Loading Indicator immediately
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator(color: Colors.green)),
    );

    try {
      String finalJudgText = existingJudgments;
      if (judgmentInputCtrl.text.isNotEmpty) {
        String time = DateTime.now().toString().split('.')[0];
        finalJudgText = "[$time by $currentUserName]:\n${judgmentInputCtrl.text.trim()}\n---\n" + existingJudgments;
      }

      // 2. RUN IN BACKGROUND: Notice NO 'await' here.
      // This saves the court name while the rest of the code continues.
      _checkAndSaveCourt(courtCtrl.text.trim());
      _checkAndSaveSection(filedUnderCtrl.text.trim()); // Add this
      _checkAndSaveBehalf(behalfCtrl.text.trim());
      _checkAndSaveCaseType(selectedCaseType ?? "");
      List<String> assignedNames = employeeList
          .where((e) => selectedEmployeeIds.contains(e['id']))
          .map((e) => e['name'] as String)
          .toList();
      final data = {
        'assignedEmployeeIds': selectedEmployeeIds,
        'assignedEmployeeNames': assignedNames,
        'title': titleCtrl.text.trim(),
        'caseType': selectedCaseType,
        'caseYear': yearCtrl.text.trim(),
        'caseNo': noCtrl.text.trim(),
        'filedUnder': filedUnderCtrl.text.trim(),
        'onBehalfOf': behalfCtrl.text.trim(),
        'entryDate': entryDate.text,
        'contactNo': contactCtrl.text.trim(),
        'respondentName': respondentCtrl.text.trim(),
        'reference': refCtrl.text.trim(),
        'courtName': courtCtrl.text.trim(),
        'nextDate': currentStatus == "Complete" ? "Completed" : nextDateCtrl.text,
        'lastNote': noteCtrl.text.trim(),
        'status': currentStatus,
        'finalJudgment': finalJudgText,
      };

      // 3. Save Case Data
      if (widget.docId == null) {
        await tasksCollection.add(data);
      } else {
        await tasksCollection.doc(widget.docId).update(data);
      }

      // 4. Close everything
      if (mounted) {
        Navigator.pop(context); // Remove Loading Dialog
        Navigator.pop(context); // Return to Case Page
      }
    } catch (e) {
      if (mounted) Navigator.pop(context); // Remove loading on error
      debugPrint("Save Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to save: $e"), backgroundColor: Colors.red)
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double screenHeight = MediaQuery.of(context).size.height;

    // Create a scaling factor (base on a standard 400px width phone)
    final double scale = screenWidth / 400;
    return Scaffold(
      appBar: AppBar(elevation: 0, backgroundColor: Colors.green.shade800, foregroundColor: Colors.white, title: Text('Add Case Details', style: GoogleFonts.poppins())),


      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            _buildProfessionalField(
              label: "Case Title",
              controller: titleCtrl,
              icon: Icons.title,
              suffixIcon: _isSearching
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                icon: const Icon(Icons.search, color: Colors.green),
                onPressed: () {
                  _hasShownResearch = false;
                  _lastSearchQuery = "";
                  _showRelatedJudgments(titleCtrl.text);
                },
              ),
              onChanged: (v) {
                setState(() {}); // Updates icon
                if (v.length > 3 && !_hasShownResearch) {
                  _showRelatedJudgments(v);
                }
              },
            ),

            // ROW FOR CASE TYPE (DROPDOWN) AND YEAR
            Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: RawAutocomplete<String>(
                    // 1. Link the controllers you initialized in initState
                    textEditingController: typeCtrl,
                    focusNode: typeFocusNode,

                    optionsBuilder: (textValue) => textValue.text.isEmpty
                        ? savedCaseTypes
                        : savedCaseTypes.where((s) => s.toLowerCase().contains(textValue.text.toLowerCase())),

                    onSelected: (selection) {
                      setState(() {
                        selectedCaseType = selection;
                        // 2. Ensure the controller updates when an option is clicked
                        typeCtrl.text = selection;
                      });
                    },

                    fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
                      // 3. REMOVED the 'WidgetsBinding' and 'if controller.text != selectedCaseType' logic.
                      // It is no longer needed because 'controller' IS 'typeCtrl'.
                      return TextFormField(
                        controller: controller,
                        focusNode: focusNode,
                        onChanged: (v) => selectedCaseType = v,
                        decoration: InputDecoration(
                          labelText: "Case Type",
                          prefixIcon: Icon(Icons.gavel, color: Colors.green.shade800),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                          fillColor: Colors.grey[50],
                        ),
                      );
                    },
                    optionsViewBuilder: (context, onSelected, options) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 4,
                          child: SizedBox(
                            width: MediaQuery.of(context).size.width - 32,
                            child: ListView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              itemCount: options.length,
                              itemBuilder: (ctx, i) {
                                final opt = options.elementAt(i);
                                return ListTile(
                                  title: Text(opt),
                                  trailing: defaultCaseTypes.contains(opt)
                                      ? null
                                      : IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                                    onPressed: () => _deleteCaseType(opt),
                                  ),
                                  onTap: () => onSelected(opt),
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _buildProfessionalField(label: "Year", controller: yearCtrl, icon: Icons.calendar_today)),
            ]),

            _buildProfessionalField(
                label: "Entry Date", controller: entryDate, icon: Icons.event, readOnly: true,
                onTap: () async {
                  DateTime? p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
                  if (p != null) setState(() => entryDate.text = p.toIso8601String().split('T')[0]);
                }
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: InkWell(
                onTap: () => _showMultiSelectDialog(),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: "Assign To Employees",
                    prefixIcon: Icon(Icons.people, color: Colors.green.shade800),
                    suffixIcon: const Icon(Icons.arrow_drop_down),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  child: Text(
                    selectedEmployeeIds.isEmpty
                        ? "Select Employees"
                        : employeeList
                        .where((e) => selectedEmployeeIds.contains(e['id']))
                        .map((e) => e['name'])
                        .join(", "),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selectedEmployeeIds.isEmpty ? Colors.grey[600] : Colors.black,
                    ),
                  ),
                ),
              ),
            ),
            _buildProfessionalField(label: "Case No", controller: noCtrl, icon: Icons.numbers),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: RawAutocomplete<String>(
                optionsBuilder: (TextEditingValue textEditingValue) {
                  if (textEditingValue.text.isEmpty) return const Iterable<String>.empty();
                  return savedCourts.where((String option) {
                    return option.toLowerCase().contains(textEditingValue.text.toLowerCase());
                  });
                },
                onSelected: (String selection) {
                  courtCtrl.text = selection;
                },
                fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                  // Sync the internal autocomplete controller with your courtCtrl
                  if (courtCtrl.text.isNotEmpty && controller.text.isEmpty) {
                    controller.text = courtCtrl.text;
                  }
                  return TextFormField(
                    controller: controller,
                    focusNode: focusNode,
                    onChanged: (v) => courtCtrl.text = v,
                    decoration: InputDecoration(
                      labelText: "Judge Name",
                      prefixIcon: Icon(Icons.account_balance, color: Colors.green.shade800),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true, fillColor: Colors.grey[50],
                    ),
                  );
                },
                optionsViewBuilder: (context, onSelected, options) {
                  return Align(
                    alignment: Alignment.topLeft,
                    child: Material(
                      elevation: 4,
                      child: SizedBox(
                        width: MediaQuery.of(context).size.width - 32,
                        child: ListView.builder(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          itemCount: options.length,
                          itemBuilder: (BuildContext context, int index) {
                            final String option = options.elementAt(index);
                            return ListTile(
                              title: Text(option),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => _deleteCourt(option),
                              ),
                              onTap: () => onSelected(option),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: RawAutocomplete<String>(
                optionsBuilder: (textValue) => textValue.text.isEmpty
                    ? savedSections
                    : savedSections.where((s) => s.toLowerCase().contains(textValue.text.toLowerCase())),
                onSelected: (selection) => filedUnderCtrl.text = selection,
                fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
                  if (filedUnderCtrl.text.isNotEmpty && controller.text.isEmpty) controller.text = filedUnderCtrl.text;
                  return TextFormField(
                    controller: controller, focusNode: focusNode,
                    onChanged: (v) => filedUnderCtrl.text = v,
                    decoration: InputDecoration(
                      labelText: "Filed Under / Section",
                      prefixIcon: Icon(Icons.menu_book, color: Colors.green.shade800),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true, fillColor: Colors.grey[50],
                    ),
                  );
                },
                optionsViewBuilder: (context, onSelected, options) {
                  return Align(alignment: Alignment.topLeft, child: Material(elevation: 4, child: SizedBox(
                    width: MediaQuery.of(context).size.width - 32,
                    child: ListView.builder(
                      shrinkWrap: true, itemCount: options.length,
                      itemBuilder: (ctx, i) {
                        final opt = options.elementAt(i);
                        return ListTile(
                          title: Text(opt),
                          trailing: IconButton(icon: Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _deleteSection(opt)),
                          onTap: () => onSelected(opt),
                        );
                      },
                    ),
                  )));
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: RawAutocomplete<String>(
                optionsBuilder: (textValue) => textValue.text.isEmpty
                    ? savedBehalfTypes
                    : savedBehalfTypes.where((s) => s.toLowerCase().contains(textValue.text.toLowerCase())),
                onSelected: (selection) => behalfCtrl.text = selection,
                fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
                  // FIXED: Was previously using filedUnderCtrl
                  if (behalfCtrl.text.isNotEmpty && controller.text.isEmpty) controller.text = behalfCtrl.text;
                  return TextFormField(
                    controller: controller, focusNode: focusNode,
                    onChanged: (v) => behalfCtrl.text = v,
                    decoration: InputDecoration(
                      labelText: "On Behalf Of",
                      prefixIcon: Icon(Icons.person, color: Colors.green.shade800),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true, fillColor: Colors.grey[50],
                    ),
                  );
                },
                optionsViewBuilder: (context, onSelected, options) {
                  return Align(alignment: Alignment.topLeft, child: Material(elevation: 4, child: SizedBox(
                    width: MediaQuery.of(context).size.width - 32,
                    child: ListView.builder(
                      shrinkWrap: true, itemCount: options.length,
                      itemBuilder: (ctx, i) {
                        final opt = options.elementAt(i);
                        return ListTile(
                          title: Text(opt),
                          trailing: IconButton(icon: Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _deleteBehalf(opt)),
                          onTap: () => onSelected(opt),
                        );
                      },
                    ),
                  )));
                },
              ),
            ),
            _buildProfessionalFieldphn(
              label: "Contact No",
              controller: contactCtrl,
              icon: Icons.phone,
              keyboardType: TextInputType.phone, // Opens the numeric keypad
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return "Phone number is required";
                }
                // Check if the input contains exactly 10 digits
                final phoneRegExp = RegExp(r'^\d{11}$');
                if (!phoneRegExp.hasMatch(value)) {
                  return "Enter a valid 11-digit number";
                }
                return null;
              },
            ),
            _buildProfessionalField(label: "Reference", controller: respondentCtrl, icon: Icons.person_outline),
            const SizedBox(height: 15),
            DropdownButtonFormField<String>(
              value: currentStatus,
              decoration: InputDecoration(
                  labelText: "Current Status",
                  prefixIcon: const Icon(Icons.star_half),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))
              ),
              items: ["Continue", "Complete"].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (val) => setState(() => currentStatus = val!),
            ),

            if (currentStatus == "Continue")
              _buildProfessionalField(
                  label: "Next Hearing Date", controller: nextDateCtrl, icon: Icons.calendar_month, readOnly: true,
                  onTap: () async {
                    DateTime? p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
                    if (p != null) setState(() => nextDateCtrl.text = p.toIso8601String().split('T')[0]);
                  }
              ),

            if (currentStatus == "Complete")
              _buildProfessionalField(label: "Judgment Entry", controller: judgmentInputCtrl, icon: Icons.history_edu, maxLines: 5),

            _buildProfessionalField(label: "Case Proceeding", controller: noteCtrl, icon: Icons.note_alt, maxLines: 2),

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity, height: 55,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade800, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: _saveCase,
                child: const Text("SAVE CASE", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            )
          ]),
        ),
      ),
    );
  }
  void _showMultiSelectDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Select Employees"),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: employeeList.length,
                  itemBuilder: (context, index) {
                    final emp = employeeList[index];
                    final isSelected = selectedEmployeeIds.contains(emp['id']);
                    return CheckboxListTile(
                      title: Text(emp['name']),
                      subtitle: Text(emp['designation']),
                      value: isSelected,
                      activeColor: Colors.green.shade800,
                      onChanged: (bool? checked) {
                        setDialogState(() {
                          if (checked == true) {
                            selectedEmployeeIds.add(emp['id']);
                          } else {
                            selectedEmployeeIds.remove(emp['id']);
                          }
                        });
                        // Refresh the main screen UI to show selected names
                        setState(() {});
                      },
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("CANCEL",style: TextStyle(color: Colors.green),),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade800),
                  child: const Text("CONFIRM",style: TextStyle(color: Colors.white),),
                ),
              ],
            );
          },
        );
      },
    );
  }
  Widget _buildProfessionalFieldphn({
    required String label,
    Widget? suffixIcon,
    required TextEditingController controller,
    required IconData icon,
    bool readOnly = false,
    VoidCallback? onTap,
    int maxLines = 1,
    Function(String)? onChanged,
    String? Function(String?)? validator, // Add this
    TextInputType? keyboardType,          // Add this
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        onTap: onTap,
        maxLines: maxLines,
        onChanged: onChanged,
        keyboardType: keyboardType, // Set keyboard type
        // Use the custom validator if provided, otherwise use the default "Required" check
        validator: validator ?? (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.green.shade800),
          suffixIcon: suffixIcon,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
          fillColor: Colors.grey[50],
        ),
      ),
    );
  }
  Widget _buildProfessionalField({required String label,Widget? suffixIcon, required TextEditingController controller, required IconData icon, bool readOnly = false, VoidCallback? onTap, int maxLines = 1, Function(String)? onChanged}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextFormField(
        controller: controller, readOnly: readOnly, onTap: onTap, maxLines: maxLines, onChanged: onChanged,
        validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
        decoration: InputDecoration(
          labelText: label, prefixIcon: Icon(icon, color: Colors.green.shade800),
          suffixIcon: suffixIcon,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true, fillColor: Colors.grey[50],
        ),
      ),
    );
  }
}