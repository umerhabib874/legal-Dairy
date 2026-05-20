import 'package:cloud_firestore/cloud_firestore.dart';
import 'ownerdb.dart';

class EmployeeDB {

  static CollectionReference get _employeeRef {
    if (OwnerDB.currentOwner == null) {
      throw Exception("Owner not logged in");
    }

    return FirebaseFirestore.instance
        .collection('owners')
        .doc(OwnerDB.currentOwner!['docID'])
        .collection('employees');
  }

  // stream
  static Stream<QuerySnapshot> streamEmployees() {
    return _employeeRef.orderBy('createdAt', descending: true).snapshots();
  }

  // add
  static Future<void> addEmployee(Map<String, dynamic> data) async {
    await _employeeRef.add(data);
  }

  // update
  static Future<void> updateEmployee(String id, Map<String, dynamic> data) async {
    await _employeeRef.doc(id).update(data);
  }

  // delete
  static Future<void> deleteEmployee(String id) async {
    await _employeeRef.doc(id).delete();
  }
}
