import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'ownerdb.dart';

class TaskDB {

  // --- UPDATED GETTER ---
  // This uses the helper from OwnerDB which points to owners/{ownerId}/tasks
  static CollectionReference get _tasksCollection => OwnerDB.tasksCollection;

  // Stream of all tasks for this owner
  static Stream<QuerySnapshot> getTasksStream() {
    return _tasksCollection.orderBy('date', descending: false).snapshots();
  }

  // Add new task for this owner
  static Future<void> addTask(Map<String, dynamic> taskData) async {
    // We don't need to manually check FirebaseAuth here anymore 
    // because OwnerDB.tasksCollection already handles the security check.

    // Ensure titleLower exists for search functionality
    if (taskData.containsKey('title')) {
      taskData['titleLower'] = taskData['title'].toString().toLowerCase();
    }

    await _tasksCollection.add(taskData);
  }

  // Update existing task
  static Future<void> updateTask(String docId, Map<String, dynamic> taskData) async {
    if (taskData.containsKey('title')) {
      taskData['titleLower'] = taskData['title'].toString().toLowerCase();
    }
    await _tasksCollection.doc(docId).update(taskData);
  }

  // Delete task
  static Future<void> deleteTask(String docId) async {
    await _tasksCollection.doc(docId).delete();
  }
}