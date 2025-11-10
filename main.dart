import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // sign in anonymously so Firestore read rules (request.auth != null) pass
  try {
    await FirebaseAuth.instance.signInAnonymously();
  } catch (e) {
    debugPrint('Anonymous sign-in failed: $e');
  }

  runApp(const LibrarySearchApp());
}

class LibrarySearchApp extends StatelessWidget {
  const LibrarySearchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Library Book Search',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const LibrarySearchScreen(),
    );
  }
}
class LibrarySearchScreen extends StatefulWidget {
  const LibrarySearchScreen({super.key});

  @override
  State<LibrarySearchScreen> createState() => _LibrarySearchScreenState();
}

class _LibrarySearchScreenState extends State<LibrarySearchScreen> {
  final _titleController = TextEditingController();
  final CollectionReference<Map<String, dynamic>> books =
      FirebaseFirestore.instance.collection('books');

  String message = '';
  bool searching = false;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> results = [];

  // Search function (exact title match). If you want case-insensitive,
  // store title_lower in Firestore and query on that instead.
  Future<void> searchByTitle() async {
    final titleInput = _titleController.text.trim();
    setState(() {
      searching = true;
      message = '';
      results = [];
    });

    if (titleInput.isEmpty) {
      setState(() {
        searching = false;
        message = 'Please enter a title to search';
      });
      return;
    }

    try {
      // Exact match query:
      final querySnap = await books.where('title', isEqualTo: titleInput).get();

      // If you prefer case-insensitive search and you have stored `title_lower`
      // in Firestore, use:
      // final querySnap = await books.where('title_lower', isEqualTo: titleInput.toLowerCase()).get();

      final docs = querySnap.docs;
      setState(() {
        searching = false;
        results = docs;
        if (docs.isEmpty) message = 'Book not found';
      });
    } catch (e) {
      setState(() {
        searching = false;
        message = 'Error searching books: $e';
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Widget _buildResultTile(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final title = (data['title'] ?? 'Unknown') as String;
    final author = (data['author'] ?? 'Unknown') as String;
    final copies = (data['copies'] ?? 0) as num;

    return ListTile(
      title: Text('$title', style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text('Author: $author'),
      trailing: copies == 0
          ? const Text(
              'Not Available – All Copies Issued',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            )
          : Text('Copies: $copies', style: const TextStyle(color: Colors.green)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library Book Search'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Search input
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Enter book title',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => searchByTitle(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                ElevatedButton(
                  onPressed: searching ? null : searchByTitle,
                  child: searching ? const SizedBox(width:16, height:16, child: CircularProgressIndicator(strokeWidth:2)) : const Text('Search'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () {
                    _titleController.clear();
                    setState(() {
                      results = [];
                      message = '';
                    });
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.grey),
                  child: const Text('Clear'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Message or results
            if (message.isNotEmpty)
              Text(message, style: TextStyle(color: message == 'Book not found' ? Colors.orange[800] : Colors.red)),
            if (results.isNotEmpty)
              Expanded(
                child: ListView.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, index) => _buildResultTile(results[index]),
                ),
              ),

            // If nothing is searched yet show a hint
            if (!searching && results.isEmpty && message.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 20),
                child: Text('Enter a title and press Search. Do not add books from this app.'),
              ),
          ],
        ),
      ),
    );
  }
}
