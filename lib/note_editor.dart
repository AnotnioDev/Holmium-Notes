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

  // Each block: { 'id': String, 'type': 'paragraph' | 'image' | 'link', 'text': String, ... }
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

  // ----------------------------
  // Loading / saving
  // ----------------------------

  Future<void> _loadContent() async {
    final content = await widget.storage.loadContent(widget.note.id);

    final rawBlocks = (content['blocks'] as List?) ?? [];

    _blocks = rawBlocks
        .whereType<Map>() // safety
        .map<Map<String, dynamic>>((b) => {
              'id': b['id']?.toString() ??
                  DateTime.now().millisecondsSinceEpoch.toString(),
              'type': b['type']?.toString() ?? 'paragraph',
              'text': b['text']?.toString() ?? '',
            })
        .toList();

    if (_blocks.isEmpty) {
      _blocks.add(_newParagraphBlock());
    }

    for (final block in _blocks) {
      final id = block['id'] as String;
      _controllers[id] = TextEditingController(
        text: block['text'] as String,
      );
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

  // ----------------------------
  // Block operations
  // ----------------------------

  void _insertParagraphBelow(int index) {
    final newBlock = _newParagraphBlock();

    setState(() {
      _blocks.insert(index + 1, newBlock);
      _controllers[newBlock['id'] as String] =
          TextEditingController(text: '');
    });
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

  void _changeBlockType(int index, String newType) {
    setState(() {
      _blocks[index]['type'] = newType;
      // For now, type change doesn't alter data,
      // but later you can add extra fields for image, link, etc.
    });
  }

  // ----------------------------
  // Block menus
  // ----------------------------

  void _showBlockTypeMenu(int index) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.text_fields),
                title: const Text('Paragraph'),
                onTap: () {
                  Navigator.pop(context);
                  _changeBlockType(index, 'paragraph');
                },
              ),
              ListTile(
                leading: const Icon(Icons.image),
                title: const Text('Image'),
                onTap: () {
                  Navigator.pop(context);
                  _changeBlockType(index, 'image');
                  // Later: prompt for image selection and store path in block.
                },
              ),
              ListTile(
                leading: const Icon(Icons.link),
                title: const Text('Embedded link'),
                onTap: () {
                  Navigator.pop(context);
                  _changeBlockType(index, 'link');
                  // Later: maybe show a dialog for the URL.
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.delete),
                title: const Text('Delete block'),
                onTap: () {
                  Navigator.pop(context);
                  _deleteBlock(index);
                },
              ),
              const SizedBox(height: 4),
            ],
          ),
        );
      },
    );
  }

  // ----------------------------
  // Block widgets
  // ----------------------------

  Widget _buildBlock(int index) {
    final block = _blocks[index];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left gutter – three dots
        IconButton(
          icon: const Icon(Icons.more_horiz, size: 18),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          onPressed: () => _showBlockTypeMenu(index),
        ),
        const SizedBox(width: 8),

        // Content
        Expanded(
          child: _buildBlockContent(index, block),
        ),
      ],
    );
  }

  Widget _buildAddButton(int index) {
    return Padding(
      padding: const EdgeInsets.only(left: 40, top: 4),
      child: InkWell(
        onTap: () => _insertParagraphBelow(index),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add, size: 18),
            const SizedBox(width: 6),
            Text(
              'Add block',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockContent(int index, Map<String, dynamic> block) {
    final type = block['type'] as String? ?? 'paragraph';

    switch (type) {
      case 'image':
        return _buildImageBlock(index, block);
      case 'link':
        return _buildLinkBlock(index, block);
      case 'paragraph':
      default:
        return _buildParagraphBlock(index, block);
    }
  }

  Widget _buildParagraphBlock(int index, Map<String, dynamic> block) {
    final id = block['id'] as String;
    final controller = _controllers[id]!;

    // NOTE: Right now Enter and Shift+Enter both just insert newlines.
    // To split blocks on Enter and use Shift+Enter for newline,
    // you'd intercept key events and split controller.text at the caret.
    return TextField(
      controller: controller,
      maxLines: null,
      keyboardType: TextInputType.multiline,
      decoration: const InputDecoration(
        border: InputBorder.none,
        isCollapsed: true,
        hintText: 'Type something...',
      ),
    );
  }

  Widget _buildImageBlock(int index, Map<String, dynamic> block) {
    // Placeholder image block until you wire actual assets.
    return Container(
      height: 160,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Image block (type: image)',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }

  Widget _buildLinkBlock(int index, Map<String, dynamic> block) {
    final id = block['id'] as String;
    final controller = _controllers[id]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Link',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          maxLines: 1,
          decoration: const InputDecoration(
            isDense: true,
            border: UnderlineInputBorder(),
            hintText: 'Paste or type a URL...',
          ),
        ),
      ],
    );
  }

  // ----------------------------
  // Build
  // ----------------------------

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
          // Formatting bar placeholder (for future bold/size/colour etc.)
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
                  'Formatting',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: 'Bold (todo)',
                  icon: const Icon(Icons.format_bold),
                  onPressed: null, // wire up later
                ),
                IconButton(
                  tooltip: 'Italic (todo)',
                  icon: const Icon(Icons.format_italic),
                  onPressed: null,
                ),
                IconButton(
                  tooltip: 'Text size (todo)',
                  icon: const Icon(Icons.format_size),
                  onPressed: null,
                ),
                const Spacer(),
                // You could add per-document options here later.
              ],
            ),
          ),

          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 24,
                  ),
                  itemCount: _blocks.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildBlock(index),
                          _buildAddButton(index),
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