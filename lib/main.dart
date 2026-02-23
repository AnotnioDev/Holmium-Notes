import 'package:flutter/material.dart';
import 'package:holmium_notes/note_making.dart';
import 'package:holmium_notes/note_editor.dart';

void main() {
  runApp(const HolmiumNotes());
}

class Note {
  Note({
    required this.id,
    required this.title,
    required this.type,
    this.parentId,
    this.colorValue,
    this.modifiedAt, // NEW
  });

  final String id;
  String title;
  final String type;
  final String? parentId;

  final int? colorValue; // ARGB int, nullable = default
  final int? modifiedAt; // ms since epoch, nullable

  bool get isFolder => type == 'folder';
}


enum SortField { title, modified }
enum SortDir { asc, desc }


class HolmiumNotes extends StatelessWidget {
  const HolmiumNotes({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Holmium Notes',
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Montserrat',
    ),
    darkTheme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Montserrat',
    ),
      home: const HolmiumHome(),
    );
  }
}

class HolmiumHome extends StatefulWidget {
  const HolmiumHome({super.key});

  @override
  State<HolmiumHome> createState() => _HolmiumHomeState();
}

class _HolmiumHomeState extends State<HolmiumHome> {
  final List<Note> notes = [];
  final NoteStorage _storage = NoteStorage();

  bool _fabExpanded = false;
  bool _editMode = false;
  bool _sidebarOpen = false;

  final Set<String> _selectedIds = {};

  SortField _sortField = SortField.title;
  SortDir _sortDir = SortDir.asc;
  /// null means "Home"
  String? _currentFolderId;

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  // ----------------------------
  // Loading + helpers
  // ----------------------------
  Future<void> _openNoteEditor(Note note) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => NoteEditorPage(
          note: note,
          storage: _storage,
        ),
      ),
    );

    // When coming back, reload notes so modifiedAt / metadata is fresh.
    await _loadNotes();
  }
  Future<void> _loadNotes() async {
    final allMeta = await _storage.listAllMetadata();

    setState(() {
      notes.clear();
        for (final m in allMeta) {
          notes.add(
            Note(
              id: m['id'] as String,
              title: (m['title'] as String?) ?? 'Untitled',
              type: (m['type'] as String?) ?? 'note',
              parentId: m['parentId'] as String?,
              colorValue: m['color'] as int?,
              modifiedAt: m['modifiedAt'] as int?, // simple now
            ),
          );
        }
    });
  }

  List<Note> get _visibleItems {
    final items = notes.where((n) => n.parentId == _currentFolderId).toList();

    int compare(Note a, Note b) {
      // Folders first
      if (a.isFolder != b.isFolder) {
        return a.isFolder ? -1 : 1;
      }

      int c;
      switch (_sortField) {
        case SortField.title:
          c = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          break;

        case SortField.modified:
          final am = a.modifiedAt ?? 0;
          final bm = b.modifiedAt ?? 0;
          c = am.compareTo(bm);
          break;
      }

      return _sortDir == SortDir.asc ? c : -c;
    }

    items.sort(compare);
    return items;
  }


  Note? _findById(String id) {
    for (final n in notes) {
      if (n.id == id) return n;
    }
    return null;
  }
  bool _wouldCreateCycle({required Note item, required String targetFolderId}) {
  if (!item.isFolder) return false;
  if (item.id == targetFolderId) return true;

  String? cursor = targetFolderId;
  while (cursor != null) {
    if (cursor == item.id) return true;
    final node = _findById(cursor);
    cursor = node?.parentId;
  }
  return false;
}

  void _toggleEditMode() {
    setState(() {
      _editMode = !_editMode;
      _selectedIds.clear();
    });
  }

  void _toggleSelected(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  bool _isSelected(Note n) => _selectedIds.contains(n.id);

  List<Note> get _selectedItems =>
      notes.where((n) => _selectedIds.contains(n.id)).toList();

  List<Note> _childrenOf(String? parentId) {
    return notes
        .where((n) => n.parentId == parentId)
        .toList()
      ..sort((a, b) {
        if (a.isFolder != b.isFolder) {
          return a.isFolder ? -1 : 1; // folders first
        }
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
  }

  /// Builds "Home / Folder1 / Folder2"
  String _currentPathString({int maxChars = 35}) {
    if (_currentFolderId == null) return 'Home';

    final parts = <String>[];
    String? cursor = _currentFolderId;

    while (cursor != null) {
      final node = _findById(cursor);
      if (node == null) break;
      parts.add(node.title);
      cursor = node.parentId;
    }

    final path = 'Home / ${parts.reversed.join(" / ")}';
    if (path.length <= maxChars) return path;

    // Trim path if too long
    return '... / ${parts.isNotEmpty ? parts.last : "Folder"}';
  }

  void _goBack() {
    // If editing, back exits edit mode first.
    if (_editMode) {
      final folder = _findById(_currentFolderId!);
      setState(() {
        _currentFolderId = folder?.parentId;
        _editMode = false;
        _selectedIds.clear();
        _fabExpanded = false;
      });
      return;
    }

    // Otherwise, navigate up a folder.
    if (_currentFolderId == null) return;

    final folder = _findById(_currentFolderId!);
    setState(() {
      _currentFolderId = folder?.parentId;
      _fabExpanded = false;
    });
  }

  Future<void> _showSortPicker() async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text('Sort'),
                subtitle: Text('Choose field and direction'),
              ),

              // --- Sort Field ---
              ListTile(
                leading: const Icon(Icons.sort_by_alpha),
                title: const Text('Alphabetical'),
                trailing: _sortField == SortField.title
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  setState(() => _sortField = SortField.title);
                  Navigator.pop(context);
                },
              ),

              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('Last modified'),
                trailing: _sortField == SortField.modified
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  setState(() => _sortField = SortField.modified);
                  Navigator.pop(context);
                },
              ),

              const Divider(),

              // --- Direction ---
              ListTile(
                leading: Icon(
                  _sortDir == SortDir.asc
                      ? Icons.arrow_upward
                      : Icons.arrow_downward,
                ),
                title: Text(
                  _sortDir == SortDir.asc ? 'Ascending' : 'Descending',
                ),
                onTap: () {
                  setState(() {
                    _sortDir =
                        _sortDir == SortDir.asc ? SortDir.desc : SortDir.asc;
                  });
                  Navigator.pop(context);
                },
              ),

              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }


  String _generateUniqueTitle(String baseTitle) {
    final existingTitles = _visibleItems.map((n) => n.title).toSet();

    if (!existingTitles.contains(baseTitle)) return baseTitle;

    int counter = 2;
    while (existingTitles.contains("$baseTitle $counter")) {
      counter++;
    }
    return "$baseTitle $counter";
  }

  // ----------------------------
  // Context menu actions
  // ----------------------------


  Future<void> _deleteNote(Note note) async {
    await _storage.deleteNote(note.id);
    await _loadNotes();
  }

Future<void> _promptMove(Note item) async {
  const cancelToken = '__CANCEL__';

  final folders = notes.where((n) => n.isFolder).toList();
  folders.removeWhere((f) => f.id == item.id);

  final chosen = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text('Move "${item.title}" to...'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, ''), // '' means Home
          child: const Text('Home'),
        ),
        const Divider(),
        ...folders.map((folder) {
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(context, folder.id),
            child: Text(folder.title),
          );
        }),
        const Divider(),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, cancelToken),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );

  if (!mounted) return;
  if (chosen == null) return; // user dismissed
  if (chosen == cancelToken) return;

  final newParentId = chosen.isEmpty ? null : chosen;

  if (newParentId != null &&
    _wouldCreateCycle(item: item, targetFolderId: newParentId)) {
  if (!mounted) return;

  // quick feedback
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text("Can't move a folder into itself.")),
  );
  return;
}

  await _storage.moveItem(id: item.id, newParentId: newParentId);
  await _loadNotes();
}
  Future<String?> _pickMoveDestination() async {
    const cancelToken = '__CANCEL__';

    final folders = notes.where((n) => n.isFolder).toList();

    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Move to...'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, ''), // Home
            child: const Text('Home'),
          ),
          const Divider(),
          ...folders.map((folder) {
            return SimpleDialogOption(
              onPressed: () => Navigator.pop(context, folder.id),
              child: Text(folder.title),
            );
          }),
          const Divider(),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, cancelToken),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (chosen == null) return null;
    if (chosen == cancelToken) return null;

    return chosen.isEmpty ? null : chosen;
  }


  Future<void> _deleteSelected() async {
    final items = _selectedItems;
    final count = _selectedItems.length;
    if (items.isEmpty) return;

    for (final item in items) {
      await _storage.deleteNote(item.id);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Deleted $count item${count == 1 ? '' : 's'}")),
    );
    await _loadNotes();
    setState(() {
      _selectedIds.clear();
      _editMode = false;
    });
  }
  Future<void> _moveSelected() async {
  final items = _selectedItems;
  final count = _selectedItems.length;
  if (items.isEmpty) return;

  final target = await _pickMoveDestination();
  if (target == null) return;

  for (final item in items) {
    if (_wouldCreateCycle(item: item, targetFolderId: target)) {
      continue;
    }
    await _storage.moveItem(id: item.id, newParentId: target);
  }
  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text("Moved $count item${count == 1 ? '' : 's'}")),
  );

    await _loadNotes();
    setState(() {
      _selectedIds.clear();
      _editMode = false;
    });
}

Future<void> _promptColor(Note note) async {
  final colors = <String, Color>{
    'Default': const Color.fromARGB(0, 0, 0, 0), // we'll treat as null
    'Grey': Colors.blueGrey,
    'Blue': const Color.fromARGB(255, 73, 124, 165),
    'Green': const Color.fromARGB(255, 74, 134, 76),
    'Orange': const Color.fromARGB(255, 227, 142, 14),
    'Pink': const Color.fromARGB(255, 216, 43, 101),
    'Purple': const Color.fromARGB(255, 149, 44, 167),
    'Red': const Color.fromARGB(255, 179, 54, 45),
  };

  final chosen = await showDialog<Color>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Tile color'),
      children: colors.entries.map((e) {
        final isDefault = e.key == 'Default';
        return SimpleDialogOption(
          onPressed: () => Navigator.pop(context, e.value),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: isDefault ? Theme.of(context).colorScheme.surface : e.value,
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
              ),
              const SizedBox(width: 12),
              Text(e.key),
            ],
          ),
        );
      }).toList(),
    ),
  );

  if (!mounted) return;
  if (chosen == null) return;

  // Default = remove stored color
  final int? newColorValue = (chosen == Colors.transparent) ? null : chosen.toARGB32();

  await _storage.setColor(id: note.id, colorValue: newColorValue);
  await _loadNotes();
}

  Future<void> _promptRename(Note note) async {
    final controller = TextEditingController(text: note.title);

    final newTitle = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(note.isFolder ? 'Rename folder' : 'Rename note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'New title'),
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

    if (newTitle == null) return;
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    if (trimmed == note.title) return;

    // Keep it unique within the current folder view
    final unique = _generateUniqueTitle(trimmed);

    await _storage.renameNote(
      id: note.id,
      newTitle: unique,
    );
    await _loadNotes();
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
                  _promptMove(note);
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
                  // TODO: export later
                },
              ),
              ListTile(
                leading: const Icon(Icons.palette),
                title: const Text("Color"),
                onTap: () {
                  Navigator.pop(context);
                  _promptColor(note);
                },
              ),

            ],
          ),
        );
      },
    );
  }
  // ----------------------------
  // Create dialogs
  // ----------------------------

  Future<void> _showCreateItemDialog({required String type}) async {
    final controller = TextEditingController();

    final inputTitle = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(type == 'folder' ? 'New folder' : 'New note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Title (optional)'),
          onSubmitted: (_) => Navigator.of(context).pop(controller.text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null), // Cancel -> no create
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    // Cancel means do nothing.
    if (inputTitle == null) return;

    final baseTitle = inputTitle.trim().isEmpty
        ? (type == 'folder' ? 'New Folder' : 'Untitled')
        : inputTitle.trim();

    final uniqueTitle = _generateUniqueTitle(baseTitle);

    final id = DateTime.now().millisecondsSinceEpoch.toString();

    await _storage.createNote(
      id: id,
      title: uniqueTitle,
      type: type,
      parentId: _currentFolderId,
    );

    await _loadNotes();
  }

  Widget _buildSidebar() {
    final roots = _childrenOf(null); // top-level stuff (Home)

    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'Folders',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ...roots.map((note) => _buildSidebarItem(note, depth: 0)),
        ],
      ),
    );
  }

  Widget _buildSidebarItem(Note note, {required int depth}) {
    final children = _childrenOf(note.id);
    final isCurrentFolder = note.isFolder && note.id == _currentFolderId;

    // base indent per level
    final double indent = 12.0 * depth;

    if (note.isFolder) {
      return Padding(
        padding: EdgeInsets.only(left: indent),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
          ),
          child: ExpansionTile(
            initiallyExpanded: isCurrentFolder,
            leading: const Icon(Icons.folder),
            title: InkWell(
              onTap: () {
                // tapping the folder name should navigate to that folder
                setState(() {
                  _currentFolderId = note.id;
                  _editMode = false;
                  _selectedIds.clear();
                });
              },
              child: Text(
                note.title,
                style: isCurrentFolder
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null,
              ),
            ),
            children: children
                .map((child) => _buildSidebarItem(child, depth: depth + 1))
                .toList(),
          ),
        ),
      );
    } else {
      // Note entry
      return Padding(
        padding: EdgeInsets.only(left: indent + 24), // a bit more than folder
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.only(right: 16),
          leading: const Icon(Icons.description, size: 18),
          title: Text(
            note.title,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () {
            // later: open the note editor
            _openNoteEditor(note);
          },
        ),
      );
    }
  }


Widget _buildNoteTile(Note note) {
  final icon = note.isFolder ? Icons.folder : Icons.description;
  final isSelected = _editMode && _isSelected(note);
  final Color defaultTile = Theme.of(context).colorScheme.surfaceContainerHigh;
  final Color selectedTile = Theme.of(context).colorScheme.surfaceContainerHighest;

  final Color tileColor = Color(note.colorValue ?? defaultTile.toARGB32()
);

  final Color bg = isSelected ? selectedTile : tileColor;

  // 1) Base tile UI (NO draggable, NO droptarget)
  final baseTile = Material(
    
    color: bg,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        if (_editMode) {
          _toggleSelected(note.id);
          return;
        }
        if (note.isFolder) {
          setState(() {
            _currentFolderId = note.id;
          });
        } else {
          Navigator.of(context)
              .push(
                MaterialPageRoute(
                  builder: (_) => NoteEditorPage(
                    note: note,
                    storage: _storage,
                  ),
                ),
              )
              .then((_) {
                // refresh metadata after editing
                _loadNotes();
              });
        }
      },
      child: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Center(child: Icon(icon, size: 50)),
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

          if (isSelected)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withAlpha(160), // replaces withOpacity
                ),
                child: const Icon(Icons.check, color: Color.fromARGB(255, 255, 255, 255), size: 18),
              ),
            ),
        ],
      ),
    ),
  );

  // 2) Draggable wrapper (always enabled)
  final platform = Theme.of(context).platform;
  final isDesktop =
      platform == TargetPlatform.macOS ||
      platform == TargetPlatform.windows ||
      platform == TargetPlatform.linux;

  final dragFeedback = Material(
    color: Colors.transparent,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.86, end: 1.0),
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.scale(scale: value, child: child);
      },
      child: Container(
        width: 140,
        height: 160,
        decoration: BoxDecoration(
          color: Colors.blueGrey.shade100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(child: Icon(icon, size: 50)),
      ),
    ),
  );


final draggableTile = isDesktop
    ? Draggable<Note>(
        data: note,
dragAnchorStrategy: pointerDragAnchorStrategy,
feedback: Transform.translate(
  offset: const Offset(-70, -80), // half of feedback size
  child: dragFeedback,
),

        childWhenDragging: Opacity(opacity: 0.35, child: baseTile),
        child: baseTile,
      )
    : LongPressDraggable<Note>(
        data: note,
dragAnchorStrategy: pointerDragAnchorStrategy,
feedback: Transform.translate(
  offset: const Offset(-70, -80), // half of feedback size
  child: dragFeedback,
),

        childWhenDragging: Opacity(opacity: 0.35, child: baseTile),
        child: baseTile,
      );


  // 3) If it's a folder, make it a drop target.
  // IMPORTANT: builder returns draggableTile, NOT the DragTarget itself.
  if (note.isFolder) {
    return DragTarget<Note>(
      onWillAcceptWithDetails: (details) {
        final dragged = details.data;
        if (dragged.id == note.id) return false;
        return true;
      },
      onAcceptWithDetails: (details) async {
        final dragged = details.data;

        if (dragged.isFolder &&
            _wouldCreateCycle(item: dragged, targetFolderId: note.id)) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Can't move a folder into itself/subfolder."),
            ),
          );
          return;
        }

        await _storage.moveItem(id: dragged.id, newParentId: note.id);
        await _loadNotes();
      },
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty && !_editMode;

        return AnimatedScale(
          scale: isHovering ? 1.03 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: draggableTile,
        );
      },
    );
  }

  // Non-folder: draggable only
  return draggableTile;
}


  // ----------------------------
  // Build
  // ----------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
    appBar: AppBar(
      leading: IconButton(
        icon: Icon(_sidebarOpen ? Icons.menu_open : Icons.menu),
        tooltip: _sidebarOpen ? 'Hide sidebar' : 'Show sidebar',
        onPressed: () {
          setState(() {
            _sidebarOpen = !_sidebarOpen;
          });
        },
      ),
      title: Row(
        children: [
          if (_currentFolderId != null)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Up',
              onPressed: _goBack,
            ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              _editMode
                  ? '${_selectedIds.length} selected'
                  : _currentPathString(),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: SizedBox(
            height: kToolbarHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 40, height: 28),
                  icon: Icon(_editMode ? Icons.close : Icons.edit),
                  tooltip: _editMode ? 'Exit edit mode' : 'Edit',
                  onPressed: _toggleEditMode,
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 40, height: 28),
                  icon: Icon(
                    _sortField == SortField.title
                        ? Icons.sort_by_alpha
                        : Icons.schedule,
                  ),
                  tooltip: 'Sort',
                  onPressed: _showSortPicker,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
      bottomNavigationBar: _editMode
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _selectedIds.isEmpty ? null : () async {
                          await _moveSelected();
                        },
                        icon: const Icon(Icons.drive_file_move),
                        label: const Text('Move'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _selectedIds.isEmpty ? null : () async {
                          await _deleteSelected();
                        },
                        icon: const Icon(Icons.delete),
                        label: const Text('Delete'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,

          body: LayoutBuilder(
            builder: (context, constraints) {
              // Simple guard so it doesn't completely implode on tiny windows
              if (constraints.maxWidth < 600 || constraints.maxHeight < 400) {
                return const Center(
                  child: Text('Make the window bigger to use Holmium Notes.'),
                );
              }

              final grid = Padding(
                padding: const EdgeInsets.all(16),
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 180,   // "target" tile width, not fixed count
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.8,
                  ),
                  itemCount: _visibleItems.length,
                  itemBuilder: (context, index) {
                    final note = _visibleItems[index];
                    return _buildNoteTile(note);
                  },
                ),
              );

              return Row(
                children: [
                  if (_sidebarOpen) ...[
                    SizedBox(
                      width: 260,
                      child: _buildSidebar(),
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(child: grid),
                ],
              );
            },
          ),

      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_fabExpanded) ...[
            FloatingActionButton(
              heroTag: "createFolder",
              onPressed: () async {
                setState(() => _fabExpanded = false);
                await _showCreateItemDialog(type: 'folder');
              },
              child: const Icon(Icons.folder),
            ),
            const SizedBox(height: 8),
            FloatingActionButton(
              heroTag: "createNote",
              onPressed: () async {
                setState(() => _fabExpanded = false);
                await _showCreateItemDialog(type: 'note');
              },
              child: const Icon(Icons.description),
            ),
            const SizedBox(height: 8),
          ],
          FloatingActionButton(
            heroTag: "mainFab",
            onPressed: () => setState(() => _fabExpanded = !_fabExpanded),
            child: Icon(_fabExpanded ? Icons.close : Icons.add),
          ),
        ],
      ),
    );
  }
}