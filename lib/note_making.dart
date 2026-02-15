import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'dart:convert';


class NoteStorage {
  /// Returns the app's documents directory (a safe place to store files).
  Future<Directory> _getAppDocsDir() async {
    return await getApplicationDocumentsDirectory();
  }

  /// Returns the folder where all notes live: docs/notes
  Future<Directory> getNotesRootDir() async {
    final docsDir = await _getAppDocsDir();
    final notesRoot = Directory('${docsDir.path}/notes');

    // If the folder doesn't exist yet, create it.
    if (!await notesRoot.exists()) {
      await notesRoot.create(recursive: true);
    }

    return notesRoot;
  }

  /// Returns a folder for a specific note: docs/notes/noteId
  Future<Directory> getNoteDir(String noteId) async {
    final root = await getNotesRootDir();
    final noteDir = Directory('${root.path}/$noteId');

    if (!await noteDir.exists()) {
      await noteDir.create(recursive: true);
    }

    return noteDir;
  }
  Future<void> createNote({
  required String id,
  required String title,
  required String type,
}) async {
  //Get the folder for this note
  final noteDir = await getNoteDir(id);

  //Create metadata map
  final metadata = {
    'id': id,
    'title': title,
    'createdAt': DateTime.now().toIso8601String(),
    'modifiedAt': DateTime.now().toIso8601String(),
    'type': type,
  };

  //Convert to JSON string
  final metadataJson = jsonEncode(metadata);

  //Create metadata.json file
  final metadataFile = File('${noteDir.path}/metadata.json');
  await metadataFile.writeAsString(metadataJson);

  //Create empty content.json
  final contentFile = File('${noteDir.path}/content.json');
  await contentFile.writeAsString(jsonEncode({
    'blocks': []
  }));

  //Create assets folder
  final assetsDir = Directory('${noteDir.path}/assets');
  if (!await assetsDir.exists()) {
    await assetsDir.create();
  }
}
Future<List<Map<String, dynamic>>> listAllMetadata() async {
  final root = await getNotesRootDir();

  if (!await root.exists()) {
    return [];
  }

  final List<Map<String, dynamic>> result = [];

  final entries = root.listSync(); // folders/files inside /notes
  for (final entry in entries) {
    if (entry is Directory) {
      final metadataFile = File('${entry.path}/metadata.json');
      if (await metadataFile.exists()) {
        final text = await metadataFile.readAsString();
        final data = jsonDecode(text) as Map<String, dynamic>;
        result.add(data);
      }
    }
  }

  return result;
}
  Future<void> renameNote({
    required String id,
    required String newTitle,
  }) async {
    final noteDir = await getNoteDir(id);
    final metadataFile = File('${noteDir.path}/metadata.json');

    if (!await metadataFile.exists()) {
      throw Exception('metadata.json not found for note $id');
    }

    final text = await metadataFile.readAsString();
    final data = jsonDecode(text) as Map<String, dynamic>;

    data['title'] = newTitle;
    data['modifiedAt'] = DateTime.now().toIso8601String();

    await metadataFile.writeAsString(jsonEncode(data));
  }

  Future<void> deleteNote(String id) async {
    final noteDir = await getNoteDir(id);

    // getNoteDir creates the folder if missing, which is annoying for delete.
    // So: check existence via a direct Directory path from root.
    final root = await getNotesRootDir();
    final realDir = Directory('${root.path}/$id');

    if (await realDir.exists()) {
      await realDir.delete(recursive: true);
    }
  }
}
