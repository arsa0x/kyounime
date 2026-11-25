import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/extensions/extension_editor_service.dart';
import '../../core/extensions/extension_workspace.dart';

/// A small in-app text editor for files owned by one installed extension.
class ExtensionEditorPage extends StatefulWidget {
  const ExtensionEditorPage({required this.extensionId, super.key});

  final String extensionId;

  @override
  State<ExtensionEditorPage> createState() => _ExtensionEditorPageState();
}

class _ExtensionEditorPageState extends State<ExtensionEditorPage> {
  final _service = ExtensionEditorService();
  final _textController = TextEditingController();

  List<ExtensionFileEntry> _files = [];
  String? _selectedPath;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFiles());
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadFiles() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final files = await _service.listFiles(widget.extensionId);
      if (!mounted) return;
      setState(() {
        _files = files;
        _loading = false;
      });
      if (_selectedPath == null && files.isNotEmpty) {
        await _openFile(files.first.path, confirmDiscard: false);
      } else if (_selectedPath != null &&
          !files.any((file) => file.path == _selectedPath)) {
        setState(() {
          _selectedPath = null;
          _textController.clear();
          _dirty = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard unsaved changes?'),
        content: const Text('Your changes have not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  Future<void> _openFile(
    String path, {
    bool confirmDiscard = true,
  }) async {
    if (path == _selectedPath) return;
    if (confirmDiscard && !await _confirmDiscard()) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final contents = await _service.readFile(widget.extensionId, path);
      if (!mounted) return;
      setState(() {
        _selectedPath = path;
        _textController.text = contents;
        _dirty = false;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    final path = _selectedPath;
    if (path == null || !_dirty || _saving) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _service.writeFile(
        widget.extensionId,
        path,
        _textController.text,
      );
      if (!mounted) return;
      setState(() {
        _dirty = false;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Saved. Extension registry and JS runtimes reloaded.'),
        ),
      );
      await _loadFiles();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedPath;
    return Scaffold(
      appBar: AppBar(
        title: Text('Editor · ${widget.extensionId}'),
        actions: [
          IconButton(
            tooltip: 'Save changes',
            onPressed: _dirty && !_saving ? _save : null,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
          ),
        ],
      ),
      body: _loading && _files.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_error != null)
                  MaterialBanner(
                    content: Text(_error!),
                    actions: [
                      TextButton(
                        onPressed: _loadFiles,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                if (_files.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Text('No supported text files found.'),
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: DropdownButtonFormField<String>(
                      value: selected,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Extension file',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final file in _files)
                          DropdownMenuItem(
                            value: file.path,
                            child: Text(
                              '${file.path}${file.isEntryPoint ? '  (entry)' : ''}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _loading || _saving
                          ? null
                          : (path) {
                              if (path != null) _openFile(path);
                            },
                    ),
                  ),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : TextField(
                            controller: _textController,
                            expands: true,
                            minLines: null,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            textAlignVertical: TextAlignVertical.top,
                            autocorrect: false,
                            enableSuggestions: false,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Select a file to edit',
                              border: const OutlineInputBorder(),
                              contentPadding: const EdgeInsets.all(12),
                              suffixIcon: _dirty
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: Icon(
                                        Icons.circle,
                                        size: 8,
                                        color: Colors.orange,
                                      ),
                                    )
                                  : null,
                            ),
                            onChanged: (_) {
                              if (!_dirty) setState(() => _dirty = true);
                            },
                          ),
                  ),
                ],
              ],
            ),
    );
  }
}
