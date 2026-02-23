import 'package:flutter/material.dart';

import 'note_making.dart';
import 'main.dart'; // for Note
import 'package:super_editor/super_editor.dart';
import 'package:super_editor_markdown/super_editor_markdown.dart';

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

  MutableDocument? _document;
  late final DocumentComposer _composer;
  DocumentEditor? _editor;

  @override
  void initState() {
    super.initState();
    _composer = DocumentComposer();
    _loadDocument();
  }

  @override
  void dispose() {
    _editor?.dispose();
    _document?.dispose();
    _composer.dispose();
    super.dispose();
  }

  Future<void> _loadDocument() async {
    // Expecting something like: { "markdown": "## Title\n\nSome text" }
    final content = await widget.storage.loadContent(widget.note.id);

    final markdown = (content['markdown'] as String?) ?? '';

    final doc = markdown.trim().isEmpty
        ? MutableDocument(
            nodes: [
              ParagraphNode(
                id: Editor.createNodeId(),
                text: AttributedText(text: ''),
              ),
            ],
          )
        : deserializeMarkdownToDocument(markdown);

    final editor = DocumentEditor(
      document: doc,
      composer: _composer,
    );

    if (!mounted) return;
    setState(() {
      _document = doc;
      _editor = editor;
      _loading = false;
    });
  }

  Future<void> _saveDocument() async {
    final doc = _document;
    if (doc == null) return;

    setState(() => _saving = true);

    // Turn the Super Editor document into a markdown string.
    final markdown = serializeDocumentToMarkdown(doc);

    await widget.storage.saveContent(widget.note.id, {
      'markdown': markdown,
    });

    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _editor == null) {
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
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.note.title,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Save',
            onPressed: _saving ? null : _saveDocument,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: SuperEditor(
          editor: _editor!,
          composer: _composer,
          // You can tweak styling later with stylesheet/componentBuilders etc.
        ),
      ),
    );
  }
}