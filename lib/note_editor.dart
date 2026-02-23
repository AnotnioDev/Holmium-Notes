import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import 'note_making.dart';
import 'main.dart'; // for Note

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
  bool _previewMode = false; // false = edit, true = preview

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

    // Expect { "body": "..." }
    String body = '';

    if (content['body'] is String) {
      body = content['body'] as String;
    } else if (content['blocks'] is List) {
      // Old format: flatten into text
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
  // Markdown helpers
  // ----------------------------

  void _insertAtSelection(String snippet, {int caretOffsetFromEnd = 0}) {
    final text = _controller.text;
    final selection = _controller.selection;

    final int baseIndex =
        (selection.start >= 0 && selection.start <= text.length)
            ? selection.start
            : text.length;

    final newText = text.replaceRange(baseIndex, baseIndex, snippet);

    final newCaretPos =
        baseIndex + snippet.length + caretOffsetFromEnd;

    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: newCaretPos.clamp(0, newText.length),
      ),
    );
  }

  void _wrapSelectionWith(String left, String right) {
    final text = _controller.text;
    final selection = _controller.selection;

    if (!selection.isValid || selection.isCollapsed) {
      // No selection: just insert markers and put caret between.
      final pos = selection.start.clamp(0, text.length);
      final newText = text.replaceRange(pos, pos, '$left$right');
      final caretPos = pos + left.length;
      _controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: caretPos),
      );
      return;
    }

    final start = selection.start;
    final end = selection.end;
    final selected = text.substring(start, end);
    final replacement = '$left$selected$right';

    final newText = text.replaceRange(start, end, replacement);

    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection(
        baseOffset: start,
        extentOffset: start + replacement.length,
      ),
    );
  }

  void _showContextMenu(Offset globalPosition) {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;

    showMenu(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          child: const Text('Insert link'),
          onTap: () {
            Future.microtask(() {
              _insertAtSelection(
                '[link text](https://example.com)',
                caretOffsetFromEnd: -('](https://example.com)'.length),
              );
            });
          },
        ),
        PopupMenuItem(
          child: const Text('Insert image'),
          onTap: () {
            Future.microtask(() {
              _insertAtSelection(
                '![alt text](path/to/image.png)',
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
            tooltip: _previewMode ? 'Edit markdown' : 'Preview markdown',
            icon: Icon(
              _previewMode ? Icons.edit : Icons.visibility,
            ),
            onPressed: () {
              setState(() {
                _previewMode = !_previewMode;
              });
            },
          ),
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
          // Formatting toolbar (markdown helpers)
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
                  _previewMode ? 'Preview' : 'Markdown editor',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(width: 12),
                if (!_previewMode) ...[
                  IconButton(
                    tooltip: 'Bold (**text**)',
                    icon: const Icon(Icons.format_bold),
                    onPressed: () => _wrapSelectionWith('**', '**'),
                  ),
                  IconButton(
                    tooltip: 'Italic (*text*)',
                    icon: const Icon(Icons.format_italic),
                    onPressed: () => _wrapSelectionWith('*', '*'),
                  ),
                  IconButton(
                    tooltip: 'Code (`code`)',
                    icon: const Icon(Icons.code),
                    onPressed: () => _wrapSelectionWith('`', '`'),
                  ),
                ],
                const Spacer(),
              ],
            ),
          ),

          Expanded(
            // IMPORTANT: no Center here -> content starts at top like a normal doc.
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: _previewMode
                      ? _buildMarkdownPreview()
                      : _buildMarkdownEditor(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarkdownEditor() {
    return GestureDetector(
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
          hintText: 'Start typing your markdown note...',
        ),
      ),
    );
  }

  Widget _buildMarkdownPreview() {
    final text = _controller.text;

    return Markdown(
      data: text,
      selectable: true,
      // For now, let it use default styles.
      // Later you can style headings, code, etc.
    );
  }
}