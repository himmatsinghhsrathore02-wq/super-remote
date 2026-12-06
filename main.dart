import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/backup_service.dart';

const bool kIsCentralApp = bool.fromEnvironment(
  'IS_CENTRAL_APP',
  defaultValue: true,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 8));
  } catch (_) {}
  runApp(const SuperRemoteApp());
}

class SuperRemoteApp extends StatelessWidget {
  const SuperRemoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    final String title = kIsCentralApp ? 'Super Central' : 'Super Control';
    return MaterialApp(
      title: title,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: AuthGate(appTitle: title),
    );
  }
}

class AuthGate extends StatelessWidget {
  final String appTitle;
  const AuthGate({super.key, required this.appTitle});

  @override
  Widget build(BuildContext context) {
    final AuthService authService = AuthService();
    return StreamBuilder(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData) {
          return HomeScreen(appTitle: appTitle, authService: authService);
        }
        return LoginScreen(appTitle: appTitle);
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  final String appTitle;
  final AuthService authService;

  const HomeScreen({
    super.key,
    required this.appTitle,
    required this.authService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BackupService _backupService = BackupService();
  bool isSyncing = false;
  String statusText = 'Ready';

  Future<void> _startBackup() async {
    setState(() {
      isSyncing = true;
      statusText = 'Backing up contacts...';
    });

    try {
      final int count = await _backupService.backupContactsToCloud();
      if (mounted) {
        setState(() {
          statusText = 'Backed up $count contacts';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          statusText = 'Error: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          isSyncing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.appTitle),
        actions: [
          IconButton(
            onPressed: () => widget.authService.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: kIsCentralApp
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(statusText, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: isSyncing ? null : _startBackup,
                      child: Text(isSyncing ? 'Syncing...' : 'Backup Contacts'),
                    ),
                  ],
                ),
              ),
            )
          : StreamBuilder<QuerySnapshot>>(
              stream: _backupService.watchCloudContacts(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(child: Text('No cloud contacts found'));
                }
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    return ListTile(
                      title: Text(data['name'] as String? ?? 'No Name'),
                      subtitle: Text(data['phone'] as String? ?? ''),
                    );
                  },
                );
              },
            ),
    );
  }
}
