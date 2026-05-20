import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dailydiaryfirebase/ownerdb.dart';

class FS {
  // --- UPDATED: Points to the Owner's ID regardless of who is logged in ---
  static DocumentReference get ownerDoc {
    if (OwnerDB.currentOwner == null) {
      throw Exception("No Owner context found. Please log in.");
    }
    return FirebaseFirestore.instance
        .collection('owners')
        .doc(OwnerDB.currentOwner!['docId']);
  }

  // Task collection for the current firm
  static CollectionReference<Map<String, dynamic>> get tasks =>
      ownerDoc.collection('tasks');

  // Judgment collection for the current firm
  static CollectionReference<Map<String, dynamic>> get judgments =>
      ownerDoc.collection('judgment');

  // Staff/User collection for the current firm
  static CollectionReference get users => ownerDoc.collection('employees');
}