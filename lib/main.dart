import 'package:flutter/material.dart';

void main() {
  runApp(const HolmiumNotes());
}

class Note {
  Note({required this.title});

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
  final List<Note> notes = [
    Note(title: 'Physics - pain'),
    Note(title: 'Maths - Trig pain'),
    Note(title: 'English - Essay pain'),
  ];
  // Controls the text in the "new note title" input box.
  final TextEditingController _noteTitleController = TextEditingController();

  @override
  void dispose() {
    _noteTitleController.dispose();
    super.dispose();
  }

  void _addNoteFromInput() {
    final rawText = _noteTitleController.text.trim();
    if (rawText.isEmpty) {
      // Do nothing if the input is blank
      return;
    }

    setState(() {
      notes.add(Note(title: rawText));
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
              'Welcome to Notest',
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
            // 👇 This takes up the remaining space and becomes scrollable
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