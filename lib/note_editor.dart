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

  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadContent();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ----------------------------
  // Loading / saving
  // ----------------------------

  Future<void> _loadContent() async {
    final content = await widget.storage.loadContent(widget.note.id);

    // We now treat content.json as:
    // { "body": "...", ... }
    // If "body" doesn't exist but "blocks" does (old format), flatten it.
    String body = '';

    if (content['body'] is String) {
      body = content['body'] as String;
    } else if (content['blocks'] is List) {
      // Legacy: flatten paragraph blocks into plain text.
      final blocks = content['blocks'] as List;
      final paragraphs = blocks
          .whereType<Map>()
          .map((b) => b['text']?.toString() ?? '')
          .toList();
      body = paragraphs.join('\n\n');
    }

    _controller.text = body;

    if (mounted) {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _saveContent() async {
    setState(() => _saving = true);

    final content = <String, dynamic>{
      'body': _controller.text,
    };

    await widget.storage.saveContent(widget.note.id, content);

    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved')),
    );
  }

  // ----------------------------
  // Editing helpers
  // ----------------------------

  void _insertAtSelection(String snippet, {int caretOffsetFromEnd = 0}) {
    final text = _controller.text;
    final selection = _controller.selection;

    // Basic sanity
    final int baseIndex =
        (selection.start >= 0 && selection.start <= text.length)
            ? selection.start
            : text.length;

    final newText =
        text.replaceRange(baseIndex, baseIndex, snippet);

    final newCaretPos =
        baseIndex + snippet.length + caretOffsetFromEnd;

    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: newCaretPos.clamp(0, newText.length),
      ),
    );
  }

  void _showContextMenu(Offset globalPosition) {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;

    showMenu(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          child: const Text('Insert link markdown'),
          onTap: () {
            // Need to schedule after menu closes
            Future.microtask(() {
              _insertAtSelection(
                '[link text](https://example.com)',
                // Move caret back inside link text
                caretOffsetFromEnd: -('](https://example.com)'.length),
              );
            });
          },
        ),
        PopupMenuItem(
          child: const Text('Insert image markdown'),
          onTap: () {
            Future.microtask(() {
              _insertAtSelection(
                '![alt text](path/to/image.png)',
                // Move caret back inside alt text
                caretOffsetFromEnd: -'(path/to/image.png)'.length,
              );
            });
          },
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
          // You can still have a formatting toolbar here if you later
          // want to apply markdown shortcuts or wrap selections.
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
                  'Plain document (markdown-friendly)',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Bold (wrap selection with **)',
                  icon: const Icon(Icons.format_bold),
                  onPressed: () {
                    // Simple example of selection-based markdown
                    final selection = _controller.selection;
                    if (!selection.isValid || selection.isCollapsed) return;

                    final text = _controller.text;
                    final start = selection.start;
                    final end = selection.end;

                    final selected = text.substring(start, end);
                    final replacement = '**$selected**';

                    final newText = text.replaceRange(start, end, replacement);

                    _controller.value = TextEditingValue(
                      text: newText,
                      selection: TextSelection(
                        baseOffset: start,
                        extentOffset: start + replacement.length,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onSecondaryTapDown: (details) {
                      _showContextMenu(details.globalPosition);
                    },
                    child: TextField(
                      controller: _controller,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Start typing your note...',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}