import 'package:flutter/material.dart';

import 'note_making.dart';
import 'main.dart';

import 'package:super_editor/super_editor.dart';
import 'package:super_editor_markdown/super_editor_markdown.dart' as semd;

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

  /// Super Editor's logical editor (document + composer + pipeline).
  Editor? _editor;

  @override
  void initState() {
    super.initState();
    _loadDocument();
  }

  @override
  void dispose() {
    _editor?.dispose();
    super.dispose();
  }

  Future<void> _loadDocument() async {
    final content = await widget.storage.loadContent(widget.note.id);
    final markdown = (content['markdown'] as String?) ?? '';

    final MutableDocument document = markdown.trim().isEmpty
        ? MutableDocument.empty()
        : semd.deserializeMarkdownToDocument(markdown);

    final editor = createDefaultDocumentEditor(
      document: document,
      composer: MutableDocumentComposer(),
    );

    if (!mounted) return;
    setState(() {
      _editor = editor;
      _loading = false;
    });
  }

  Future<void> _saveDocument() async {
    final editor = _editor;
    if (editor == null) return;

    setState(() => _saving = true);

    final markdown = semd.serializeDocumentToMarkdown(editor.document);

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
        ),
      ),
    );
  }
}