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

  bool _fabExpanded = false;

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
  void _showContextMenu(Note note) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.drive_file_move),
                title: const Text("Move"),
                onTap: () {
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text("Rename"),
                onTap: () {
                  Navigator.pop(context);
                  _promptRename(note);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete),
                title: const Text("Delete"),
                onTap: () {
                  Navigator.pop(context);
                  _deleteNote(note);
                },
              ),
              ListTile(
                leading: const Icon(Icons.share),
                title: const Text("Export"),
                onTap: () {
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }
  Future<void> _showCreateTextNoteDialog() async {
    final controller = TextEditingController();

    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Title',
          ),
          onSubmitted: (_) => Navigator.of(context).pop(controller.text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    String finalTitle;

    if (title == null || title.trim().isEmpty) {
      finalTitle = "Untitled";
    } else {
      finalTitle = title.trim();
    }

    String generateUniqueTitle(String baseTitle) {
      final existingTitles = notes.map((n) => n.title).toSet();

      if (!existingTitles.contains(baseTitle)) {
        return baseTitle;
      }

      int counter = 2;
      while (existingTitles.contains("$baseTitle $counter")) {
        counter++;
      }

      return "$baseTitle $counter";
    }
    String uniqueTitle = generateUniqueTitle(finalTitle);

    final id = DateTime.now().millisecondsSinceEpoch.toString();

    await _storage.createNote(
      id: id,
      title: uniqueTitle,
      type: 'text',
    );
    await _loadNotes();
  }


  Future<void> _deleteNote(Note note) async {
    await _storage.deleteNote(note.id);
    await _loadNotes(); // disk is truth
  }

  Future<void> _promptRename(Note note) async {
    final controller = TextEditingController(text: note.title);

    final newTitle = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'New title',
          ),
          onSubmitted: (_) => Navigator.of(context).pop(controller.text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );

    if (newTitle == null) return;            // user cancelled
    if (newTitle.trim().isEmpty) return;     // ignore empty rename
    if (newTitle == note.title) return;      // nothing changed

    await _storage.renameNote(
      id: note.id,
      newTitle: newTitle,
    );
    await _loadNotes();
  }
Widget _buildNoteTile(Note note) {
  return Material(
    color: Colors.blueGrey.shade100,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        print("Open ${note.title}"); // Ignore for now
      },
      onLongPress: () {
        _showContextMenu(note);
      },
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                const Center(
                  child: Icon(
                    Icons.description,
                    size: 50,
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                    icon: const Icon(Icons.more_vert),
                    onPressed: () => _showContextMenu(note),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            alignment: Alignment.center,
            child: Text(
              note.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
  );
}




  @override
  void dispose() {
    _noteTitleController.dispose();
    super.dispose();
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
            //This takes up the remaining space and becomes scrollable
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5, // number of tiles per row
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.8,
                ),
                itemCount: notes.length,
                itemBuilder: (context, index) {
                  final note = notes[index];
                  return _buildNoteTile(note);
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_fabExpanded)
            FloatingActionButton(
              heroTag: "textNote",
              onPressed: () async {
                setState(() => _fabExpanded = false);
                await _showCreateTextNoteDialog();
              },
              child: const Icon(Icons.description),
            ),

          const SizedBox(height: 8),
          FloatingActionButton(
            heroTag: "mainFab",
            onPressed: () {
              setState(() => _fabExpanded = !_fabExpanded);
            },
            child: Icon(_fabExpanded ? Icons.close : Icons.add),
          ),
        ],
      ),
    );
  }
}

