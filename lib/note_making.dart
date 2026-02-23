import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class NoteStorage {
  Future<Directory> _getAppDocsDir() async {
    return await getApplicationDocumentsDirectory();
  }

  Future<Directory> getNotesRootDir() async {
    final docsDir = await _getAppDocsDir();
    final notesRoot = Directory('${docsDir.path}/notes');

    await notesRoot.create(recursive: true); // checks for directory and makes one if not there

    return notesRoot;
  }

  /// Finds the note's directory using id
  /// Creates a new directory if one was not there
  Future<Directory> getNoteDir(String id) async {
    final root = await getNotesRootDir();
    final dir = Directory('${root.path}/$id');

    await dir.create(recursive: true);

    return dir;
  }

  Future<void> createNote({
    required String id,
    required String title,
    required String type,     // 'note' or 'folder'
    String? parentId,         // null = Home
  }) async {
    final noteDir = await getNoteDir(id);

  final now = DateTime.now().millisecondsSinceEpoch;

  final metadata = <String, dynamic>{
    'id': id,
    'title': title,
    'type': type,
    'parentId': parentId,
    'createdAt': now,
    'modifiedAt': now,
  };

    // Write metadata map to metadata file.
    final metadataFile = File('${noteDir.path}/metadata.json');
    await metadataFile.writeAsString(jsonEncode(metadata));

    // Content only matters for notes, but we can still create it for folders too (empty).
    final contentFile = File('${noteDir.path}/content.json');
    if (!await contentFile.exists()) {
      await contentFile.writeAsString(jsonEncode({'blocks': []}));
    }

    final assetsDir = Directory('${noteDir.path}/assets');
    if (!await assetsDir.exists()) {
      await assetsDir.create();
    }
  }
  Future<Map<String, dynamic>> loadContent(String id) async {
    final dir = await getNoteDir(id);
    final file = File('${dir.path}/content.json');

    if (!await file.exists()) {
      return <String, dynamic>{};
    }

    try {
      final text = await file.readAsString();
      final data = jsonDecode(text);
      if (data is Map<String, dynamic>) {
        return data;
      }
      return <String, dynamic>{};
    } catch (_) {
      // If the file is garbage for some reason, don't crash the app.
      return <String, dynamic>{};
    }
  }

  Future<void> saveContent(String id, Map<String, dynamic> content) async {
    final dir = await getNoteDir(id);
    final file = File('${dir.path}/content.json');
    await file.writeAsString(jsonEncode(content));
  }
  // Goes through all files and adds file specific metadata to a list
  Future<List<Map<String, dynamic>>> listAllMetadata() async {
    final root = await getNotesRootDir();
    final result = <Map<String, dynamic>>[];

    final entries = root.listSync();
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
  Future<void> moveItem({
  required String id,
  required String? newParentId, // null = Home
}) async {
  final dir = await getNoteDir(id);
  final metadataFile = File('${dir.path}/metadata.json');
  if (!await metadataFile.exists()) return; // Checking the file being moved exists

  final text = await metadataFile.readAsString();
  final data = jsonDecode(text) as Map<String, dynamic>;

  data['parentId'] = newParentId;
  data['modifiedAt'] = DateTime.now().millisecondsSinceEpoch;

  await metadataFile.writeAsString(jsonEncode(data));
}
  Future<void> setColor({
    required String id,
    required int? colorValue, // null = default
  }) async {
    final dir = await getNoteDir(id);
    final metadataFile = File('${dir.path}/metadata.json');
    if (!await metadataFile.exists()) return;

    final text = await metadataFile.readAsString();
    final data = jsonDecode(text) as Map<String, dynamic>;

    if (colorValue == null) {
      data.remove('color');
    } else {
      data['color'] = colorValue;
    }

    data['modifiedAt'] = DateTime.now().millisecondsSinceEpoch;
    await metadataFile.writeAsString(jsonEncode(data));
  }


  Future<void> renameNote({
    required String id,
    required String newTitle,
  }) async {
    final dir = await getNoteDir(id);
    final metadataFile = File('${dir.path}/metadata.json');

    if (!await metadataFile.exists()) return;

    final text = await metadataFile.readAsString();
    final data = jsonDecode(text) as Map<String, dynamic>;

    data['title'] = newTitle;
    data['modifiedAt'] = DateTime.now().millisecondsSinceEpoch;

    await metadataFile.writeAsString(jsonEncode(data));
  }

  Future<void> deleteNote(String id) async {
    final dir = await getNoteDir(id);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
  // ----------------------------
  // Content loading & saving
  // ----------------------------

  Future<Map<String, dynamic>> loadContent(String id) async {
    final dir = await getNoteDir(id);
    final contentFile = File('${dir.path}/content.json');

    if (!await contentFile.exists()) {
      final empty = <String, dynamic>{'body': ''};
      await contentFile.writeAsString(jsonEncode(empty));
      return empty;
    }

    final text = await contentFile.readAsString();
    final data = jsonDecode(text);

    if (data is Map<String, dynamic>) {
      data['body'] ??= '';
      return data;
    }

    return <String, dynamic>{'body': ''};
  }

  Future<void> saveContent(String id, Map<String, dynamic> content) async {
    final dir = await getNoteDir(id);

    final contentFile = File('${dir.path}/content.json');
    await contentFile.writeAsString(jsonEncode(content));

    // metadata.modifiedAt as you already do
    final metadataFile = File('${dir.path}/metadata.json');
    if (await metadataFile.exists()) {
      final text = await metadataFile.readAsString();
      final data = jsonDecode(text);
      if (data is Map<String, dynamic>) {
        data['modifiedAt'] = DateTime.now().millisecondsSinceEpoch;
        await metadataFile.writeAsString(jsonEncode(data));
      }
    }
  }
}