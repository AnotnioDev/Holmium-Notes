import 'package:flutter/material.dart';
import 'note_making.dart';
import 'main.dart'; // for the Note class. If Note is moved to its own file later, update this import.

class NoteEditorPage extends StatefulWidget {
  const NoteEditorPage({
    super.key,
    required this.note,
    required this.storage,
  });

  final Note note;
  final NoteStorage storage;

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  bool _loading = true;
  bool _saving = false;

  // Each block: { 'id': String, 'type': 'paragraph', 'text': String }
  List<Map<String, dynamic>> _blocks = [];

  // A controller per block for quick editing.
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    _loadContent();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadContent() async {
    final content = await widget.storage.loadContent(widget.note.id);

    final rawBlocks = (content['blocks'] as List?) ?? [];

    _blocks = rawBlocks
        .whereType<Map>() // safety
        .map<Map<String, dynamic>>((b) => {
              'id': b['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
              'type': b['type']?.toString() ?? 'paragraph',
              'text': b['text']?.toString() ?? '',
            })
        .toList();

    if (_blocks.isEmpty) {
      _blocks.add(_newParagraphBlock());
    }

    for (final block in _blocks) {
      final id = block['id'] as String;
      _controllers[id] = TextEditingController(text: block['text'] as String);
    }

    if (mounted) {
      setState(() {
        _loading = false;
      });
    }
  }

  Map<String, dynamic> _newParagraphBlock() {
    return {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'type': 'paragraph',
      'text': '',
    };
  }

  Future<void> _saveContent() async {
    setState(() => _saving = true);

    // Sync controllers back into the blocks list
    for (final block in _blocks) {
      final id = block['id'] as String;
      final controller = _controllers[id];
      block['text'] = controller?.text ?? '';
    }

    final content = <String, dynamic>{
      'blocks': _blocks,
    };

    await widget.storage.saveContent(widget.note.id, content);

    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved')),
    );
  }

  void _addParagraphBelow(int index) {
    final newBlock = _newParagraphBlock();

    setState(() {
      _blocks.insert(index + 1, newBlock);
      _controllers[newBlock['id'] as String] =
          TextEditingController(text: '');
    });
  }

  void _showBlockMenu(int index) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('Add paragraph below'),
                onTap: () {
                  Navigator.pop(context);
                  _addParagraphBelow(index);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete),
                title: const Text('Delete block'),
                onTap: () {
                  Navigator.pop(context);
                  _deleteBlock(index);
                },
              ),
              // Later: add 'Turn into heading', 'Insert image', etc.
              const SizedBox(height: 4),
            ],
          ),
        );
      },
    );
  }

  void _deleteBlock(int index) {
    if (_blocks.length == 1) {
      // Never delete the last block; just clear it.
      final id = _blocks.first['id'] as String;
      _controllers[id]?.text = '';
      return;
    }

    final removed = _blocks.removeAt(index);
    final id = removed['id'] as String;
    final controller = _controllers.remove(id);
    controller?.dispose();

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.note.title),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        title: Text(
          widget.note.title,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            onPressed: _saving ? null : _saveContent,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            tooltip: 'Save',
          ),
        ],
      ),
      body: Column(
        children: [
          // Simple formatting bar placeholder
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor,
                ),
              ),
            ),
            child: Row(
              children: [
                Text(
                  'Blocks',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Add paragraph at end',
                  icon: const Icon(Icons.add),
                  onPressed: () {
                    setState(() {
                      final newBlock = _newParagraphBlock();
                      _blocks.add(newBlock);
                      _controllers[newBlock['id'] as String] =
                          TextEditingController(text: '');
                    });
                  },
                ),
              ],
            ),
          ),

          Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                itemCount: _blocks.length,
                itemBuilder: (context, index) {
                  final block = _blocks[index];
                  final id = block['id'] as String;
                  final controller = _controllers[id]!;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left gutter – tiny menu / plus, etc.
                        IconButton(
                          icon: const Icon(Icons.more_horiz, size: 18),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                          onPressed: () {
                            _showBlockMenu(index);
                          },
                        ),
                        const SizedBox(width: 8),

                        // Actual text area
                        Expanded(
                          child: TextField(
                            controller: controller,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              isCollapsed: true,
                              hintText: 'Type something...',
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        ],
      ),
    );
  }
}