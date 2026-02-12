import 'package:flutter/material.dart';
import 'package:holmium_notes/note_making.dart';

void main() {
  runApp(const HolmiumNotes());
}

class Note {
  Note({required this.id, required this.title});

  final String id;
  String title;
}

class HolmiumNotes extends StatelessWidget {
  const HolmiumNotes({super.key});  

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Holmium Notes',
      home: const HolmiumHome(),
    );
  }
}

class HolmiumHome extends StatefulWidget {
  const HolmiumHome({super.key});
  // This widget is the root of your application.
  @override
  State<HolmiumHome> createState() => _HolmiumHomeState();
}

class _HolmiumHomeState extends State<HolmiumHome> {
  // This list can now change while the app is running
  final List<Note> notes = [];
  // Controls the text in the "new note title" input box.
  final TextEditingController _noteTitleController = TextEditingController();

  final NoteStorage _storage = NoteStorage();

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    final allMeta = await _storage.listAllMetadata();

    setState(() {
      notes.clear();
      for (final m in allMeta) {
        notes.add(Note(
          id: m['id'] as String,
          title: m['title'] as String,
        ));
      }
    });
  }

  @override
  void dispose() {
    _noteTitleController.dispose();
    super.dispose();
  }

  Future<void> _addNoteFromInput() async {
    final rawText = _noteTitleController.text.trim();
    if (rawText.isEmpty) return;

    final id = DateTime.now().millisecondsSinceEpoch.toString();

    await _storage.createNote(
      id: id,
      title: rawText,
      type: 'text',
    );

    setState(() {
      notes.add(Note(id: id, title: rawText));
      _noteTitleController.clear();
    });
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Holmium Notes'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Holmium Notes',
              style: TextStyle(fontSize: 24),
            ),
            const SizedBox(height: 16),
            const Text(
              'Recent notes:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            // New Row: [ TextField ][ Add button ]
            Row(
              children: [
                // Text field grows to fill horizontal space
                Expanded(
                  child: TextField(
                    controller: _noteTitleController,
                    decoration: const InputDecoration(
                      hintText: 'New note title',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _addNoteFromInput,
                  child: const Text('Add'),
                ),
              ],
            ),
            //This takes up the remaining space and becomes scrollable
            Expanded(
              child: ListView.builder(
                itemCount: notes.length,
                itemBuilder: (context, index) {
                  final note = notes[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('• ${note.title}'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addNoteFromInput,
        child: const Icon(Icons.add),
      ),
    );
  }
}