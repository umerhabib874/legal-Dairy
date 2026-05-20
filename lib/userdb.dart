// import 'package:cloud_firestore/cloud_firestore.dart';
//
// class UserDB {
//   static final CollectionReference usersCollection =
//   FirebaseFirestore.instance.collection('users');
//
//   static Map<String, dynamic>? currentUser;
//
//   // 🔁 Used by SyncService (ADD OR UPDATE)
//   static Future<void> addOrUpdateUser(Map<String, dynamic> userData) async {
//     try {
//       final snapshot = await usersCollection
//           .where('email', isEqualTo: userData['email'])
//           .get();
//
//       if (snapshot.docs.isEmpty) {
//         await usersCollection.add(userData);
//       } else {
//         await usersCollection
//             .doc(snapshot.docs.first.id)
//             .update(userData);
//       }
//     } catch (e) {
//       print("Firebase addOrUpdate error: $e");
//       rethrow;
//     }
//   }
//
//   // ---------------- SIGN UP ----------------
//   static Future<bool> addUser(Map<String, dynamic> userData) async {
//     try {
//       final existing = await usersCollection
//           .where('email', isEqualTo: userData['email'])
//           .get();
//       if (existing.docs.isNotEmpty) return false;
//
//       await usersCollection.add(userData);
//       return true;
//     } catch (e) {
//       print("Error adding user: $e");
//       return false;
//     }
//   }
//
//   static Future<bool> idExists(String id) async {
//     final snapshot = await FirebaseFirestore.instance
//         .collection('users')
//         .where('id', isEqualTo: id)
//         .get();
//     return snapshot.docs.isNotEmpty;
//   }
//
//   // ---------------- FETCH CURRENT USER ----------------
//   static Future<Map<String, dynamic>?> fetchCurrentUser(String email) async {
//     try {
//       final snapshot =
//       await usersCollection.where('email', isEqualTo: email).get();
//       if (snapshot.docs.isNotEmpty) {
//         final user = snapshot.docs.first.data() as Map<String, dynamic>;
//         user['docId'] = snapshot.docs.first.id;
//         currentUser = user;
//         return user;
//       }
//       return null;
//     } catch (e) {
//       print("Error fetching current user: $e");
//       return null;
//     }
//   }
//
//   // ---------------- LOGIN ----------------
//   static Future<bool> login(String email, String password) async {
//     try {
//       final querySnapshot = await usersCollection
//           .where('email', isEqualTo: email)
//           .where('password', isEqualTo: password)
//           .get();
//
//       if (querySnapshot.docs.isEmpty) return false;
//
//       currentUser = querySnapshot.docs.first.data() as Map<String, dynamic>;
//       currentUser!['docId'] = querySnapshot.docs.first.id;
//       return true;
//     } catch (e) {
//       print("Login error: $e");
//       return false;
//     }
//   }
//
//   // ---------------- RESET PASSWORD ----------------
//   static Future<bool> resetPassword(String email, String newPassword) async {
//     try {
//       final querySnapshot =
//       await usersCollection.where('email', isEqualTo: email).get();
//
//       if (querySnapshot.docs.isEmpty) return false;
//
//       final docId = querySnapshot.docs.first.id;
//       await usersCollection.doc(docId).update({'password': newPassword});
//       return true;
//     } catch (e) {
//       print("Reset password error: $e");
//       return false;
//     }
//   }
//
//   // ---------------- CHECK EMAIL ----------------
//   static Future<bool> emailExists(String email) async {
//     final querySnapshot =
//     await usersCollection.where('email', isEqualTo: email).get();
//     return querySnapshot.docs.isNotEmpty;
//   }
//
//   // ---------------- ADD EMPLOYEE AS USER ----------------
//   static Future<void> addEmployeeAsUser(Map<String, dynamic> empData) async {
//     try {
//       final exists = await emailExists(empData['email']);
//       if (!exists) {
//         await addUser(empData);
//       }
//     } catch (e) {
//       print("Add employee as user error: $e");
//     }
//   }
//
//   // ---------------- CURRENT USER ----------------
//   static Map<String, dynamic>? getCurrentUser() {
//     return currentUser;
//   }
//
//   // ---------------- LOGOUT ----------------
//   static void logout() {
//     currentUser = null;
//   }
// }
