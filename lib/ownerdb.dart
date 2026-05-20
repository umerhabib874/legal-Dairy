
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'app_state_handler.dart';

class OwnerDB {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Collection Reference
  static final CollectionReference owners = _db.collection('owners');

  // To hold profile data in memory
  static Map<String, dynamic>? currentOwner;

  // --- ADDED: To hold staff/employee data ---
  static Map<String, dynamic>? currentEmployee;

  // Get the current logged-in User UID from Firebase Auth
  static String? get currentUserId => _auth.currentUser?.uid;

  // ------------------- SIGNUP -------------------
  static Future<bool> addOwner(String email, String password, Map<String, dynamic> data) async {
    try {
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      String uid = credential.user!.uid;
      await owners.doc(uid).set({
        ...data,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });

      currentOwner = {...data, 'docId': uid, 'email': email};
      return true;
    } catch (e) {
      print("Signup error: $e");
      return false;
    }
  }

  // ------------------- LOGIN (Owner Only) -------------------
  static Future<bool> login(String email, String password) async {
    try {
      UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      DocumentSnapshot doc = await owners.doc(credential.user!.uid).get();

      if (doc.exists) {
        currentOwner = doc.data() as Map<String, dynamic>;
        currentOwner!['docId'] = doc.id;
        return true;
      }
      return false;
    } catch (e) {
      print("Login error: $e");
      return false;
    }
  }

  // ------------------- FETCH CURRENT OWNER -------------------
  static Future<Map<String, dynamic>?> fetchCurrentOwner() async {
    try {
      if (currentUserId == null) return null;

      final doc = await owners.doc(currentUserId).get();
      if (doc.exists) {
        currentOwner = doc.data() as Map<String, dynamic>;
        currentOwner!['docId'] = doc.id;
        return currentOwner;
      }
      return null;
    } catch (e) {
      print("Fetch owner error: $e");
      return null;
    }
  }

  // ------------------- LOGOUT -------------------
  static Future<void> logout() async {
    await _auth.signOut();
    currentOwner = null;
    currentEmployee = null;

    // IMPORTANT: Clear the last visited page memory
    await AppMemory.clear();
  }

  // ------------------- SUB-COLLECTIONS -------------------

  /// UPDATED: This now works for both Owners and Staff.
  /// It uses the 'docId' inside currentOwner which we set during staff login.
  static CollectionReference _ownerSubCollection(String name) {
    if (currentOwner == null) throw Exception("Owner context missing");
    return owners.doc(currentOwner!['docId']).collection(name);
  }

  static CollectionReference get employeesCollection => _ownerSubCollection('employees');

  static CollectionReference get tasksCollection => _ownerSubCollection('tasks');

  static CollectionReference get judgmentsCollection => _ownerSubCollection('judgment');

  // ------------------- UTILS -------------------

  static Future<bool> emailExists(String email) async {
    final snapshot = await owners.where('email', isEqualTo: email).get();
    return snapshot.docs.isNotEmpty;
  }

  static Future<bool> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return true;
    } catch (e) {
      print("Reset password error: $e");
      return false;
    }
  }

  static String getLoggedInRole() {
    if (currentEmployee != null) {
      // Returns exactly "Clerk" or "Assistant" as stored in the DB
      return currentEmployee!['designation'] ?? "Assistant";
    }
    // Returns "Owner" if no employee is logged in
    return "Owner";
  }

  static Map<String, dynamic>? getCurrentOwner() {
    return currentOwner;
  }
}