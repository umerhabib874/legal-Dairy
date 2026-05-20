import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  Future<String?> signup({
    required String name,
    required String email,
    required String password,
    required String designation,
    required String imageUrl,
  }) async {
    final userCred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    await _db.collection('users').doc(userCred.user!.uid).set({
      'name': name,
      'email': email,
      'designation': designation,
      'image': imageUrl,
      'createdAt': Timestamp.now(),
    });

    return userCred.user!.uid;
  }

  Future<void> login(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> forgotPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<DocumentSnapshot> currentUserData() async {
    final uid = _auth.currentUser!.uid;
    return _db.collection('users').doc(uid).get();
  }

  logout() async => _auth.signOut();
}
