import 'package:cloud_firestore/cloud_firestore.dart';

class TaskService {
  final _db = FirebaseFirestore.instance;

  Stream<QuerySnapshot> allTasks() {
    return _db.collection('tasks').orderBy('date').snapshots();
  }

  Future<void> addTask(Map<String, dynamic> task) {
    return _db.collection('tasks').add(task);
  }
}
