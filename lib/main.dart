import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/responsive.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'adminhome.dart';
import 'app_state_handler.dart';
import 'applock.dart';
import 'addcasescreen.dart';
import 'case.dart';
import 'employeecrud.dart';
import 'events.dart';
import 'firebase_options.dart';
import 'get_start.dart';
import 'judgment_database.dart';
import 'navigator_services.dart';
import 'notification_service.dart';
import 'ownerdb.dart';
import 'task.dart';
import 'usercases.dart';
import 'userhome.dart';
import 'usertask.dart';
import 'splash_screen.dart'; // We will create this file next

void main() async {
  // Required for all async setups in main
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp( options: DefaultFirebaseOptions.currentPlatform,);

    // Enable Offline Persistence
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );

    // 1. Initialize Notifications FIRST
    await NotificationService.init();

    // 2. Optional: Test if notifications work on boot
    // await NotificationService.showInstantTestNotification();

  } catch (e) {
    debugPrint("CRITICAL INITIALIZATION ERROR: $e");
  }

  runApp(const MyApp());
}


class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late Future<Widget> _initialScreen;

  @override
  void initState() {
    super.initState();
    _initialScreen = _determineStartScreen();
  }

  Future<Widget> _determineStartScreen() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        print("DEBUG: No user found. Going to GetStartedPage.");
        return const ResponsiveWebShell(child: GetStartedPage());
      }
      print("DEBUG: Step 1 - User identified: ${user.email}");

      if (OwnerDB.currentOwner == null && OwnerDB.currentEmployee == null) {
        print("DEBUG: Step 2 - Fetching role from Firestore...");

        // Try Owner first
        final ownerDoc = await FirebaseFirestore.instance
            .collection('owners')
            .doc(user.uid)
            .get();

        if (ownerDoc.exists) {
          print("DEBUG: Step 2a - User is an Owner.");
          OwnerDB.currentOwner = ownerDoc.data();
          OwnerDB.currentOwner!['docId'] = ownerDoc.id;
        } else {
          print("DEBUG: Step 2b - Not an owner. Searching collectionGroup('employees')...");

          // This is the line that usually requires a Firestore Index
          final empQuery = await FirebaseFirestore.instance
              .collectionGroup('employees')
              .where('email', isEqualTo: user.email)
              .get();

          if (empQuery.docs.isNotEmpty) {
            print("DEBUG: Step 2c - User found in Employee sub-collection.");
            final empDoc = empQuery.docs.first;
            OwnerDB.currentEmployee = empDoc.data();

            // Linking to Parent Owner
            String parentId = empDoc.reference.parent.parent!.id;
            OwnerDB.currentOwner = {'docId': parentId};
            print("DEBUG: Step 2d - Parent Owner ID set to: $parentId");
          } else {
            print("DEBUG: Step 2e - User not found in any collection.");
            return const ResponsiveWebShell(child: GetStartedPage());
          }
        }
      }

      print("DEBUG: Step 3 - Checking SharedPreferences for last page...");
      String? lastPage = await AppMemory.getLastPage();
      print("DEBUG: Step 4 - Memory found: '$lastPage'");

      if (lastPage != null && lastPage.isNotEmpty) {
        print("DEBUG: Final - Navigating to mapped page: $lastPage");
        return _mapTitleToWidget(lastPage);
      }

      print("DEBUG: Final - No last page. Navigating to default Home.");
      return ResponsiveWebShell(child: OwnerDB.currentEmployee != null ? const Userhome() : const AdminhomePage());

    } catch (e) {
      print("DEBUG ERROR: Animation/Logic blocked by: $e");
      return const ResponsiveWebShell(child:GetStartedPage());
    }
  }
  Widget _mapTitleToWidget(String? title) {
    final String normalizedTitle = title?.toLowerCase() ?? "";
    debugPrint("DEBUG: Normalized mapping for: $normalizedTitle");

    Widget screen;

    switch (normalizedTitle) {
      case "userhome":
        screen = const Userhome();
        break;
      case "usertask":
        screen = const UserTaskScreen();
        break;
      case "usercase":
        screen = const UserCaseScreen();
        break;
      case "adminhome":
        screen = const AdminhomePage();
        break;
      case "task":
        screen = const TaskScreen();
        break;
      case "case":
        screen = const CaseScreen();
        break;
      case "addcase":
        screen = const AddCaseScreen();
        break;
      case "judgment":
        screen = const JudgmentDatabase();
        break;
      case "employee":
        screen = const EmployeeCrudPage();
        break;
      case "events":
        screen = const EventScreen();
        break;
      default:
        debugPrint("DEBUG: No mapping found for $title, going to Role Default.");
        screen = OwnerDB.currentEmployee != null ? const Userhome() : const AdminhomePage();
    }

    // Now, every screen—including the default—is wrapped before returning
    return ResponsiveWebShell(child: screen);
  }


  @override
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Daily Diary',
      navigatorKey: NavigationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Colors.green,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      // The builder acts as a global wrapper for all routes
      builder: (context, child) {
        return ResponsiveWebShell(child: child!);
      },
      // Keep your SplashScreen as the home
      home: SplashScreen(destinationFuture: _determineStartScreen()),
    );
  }
}