import 'package:cloud_firestore/cloud_firestore.dart';

class EmployeeService {
  final _db = FirebaseFirestore.instance;

  Stream<QuerySnapshot> allEmployees() {
    return _db.collection('users').snapshots();
  }

  Future<void> addEmployee(Map<String, dynamic> data) {
    return _db.collection('employees').add(data);
  }

  Future<void> deleteEmployee(String id) {
    return _db.collection('employees').doc(id).delete();
  }
}
