import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

class BackupService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User is not logged in');
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _contactsCollection {
    return _db.collection('users').doc(_uid).collection('contacts');
  }

  Future<int> backupContactsToCloud() async {
    final bool permissionGranted = await FlutterContacts.requestPermission();
    if (!permissionGranted) {
      throw Exception('Contacts permission denied');
    }

    final List<Contact> contacts = await FlutterContacts.getContacts(
      withProperties: true,
    );

    int savedCount = 0;

    for (final contact in contacts) {
      final String phone =
          contact.phones.isNotEmpty ? contact.phones.first.number : '';
      final String name = contact.displayName.trim();

      if (name.isEmpty && phone.isEmpty) continue;

      await _contactsCollection.doc(contact.id).set({
        'id': contact.id,
        'name': name.isEmpty ? 'No Name' : name,
        'phone': phone,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      savedCount++;
    }

    return savedCount;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchCloudContacts() {
    return _contactsCollection
        .orderBy('name', descending: false)
        .snapshots();
  }
}
