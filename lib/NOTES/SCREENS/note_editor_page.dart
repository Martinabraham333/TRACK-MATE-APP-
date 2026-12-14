import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';

class NoteEditorPage extends StatefulWidget {
  final NoteModel? existing;

  const NoteEditorPage({super.key, this.existing});

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  bool _savedExplicitly = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _titleController =
        TextEditingController(text: widget.existing?.title ?? '');
    _contentController =
        TextEditingController(text: widget.existing?.content ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  bool get _hasChanges {
    final title = _titleController.text.trim();
    final content = _contentController.text;
    if (!_isEdit) {
      return title.isNotEmpty || content.trim().isNotEmpty;
    }
    return title != widget.existing!.title.trim() ||
        content != widget.existing!.content;
  }

  void _saveNote({bool popAfter = true}) {
    final title = _titleController.text.trim();
    final content = _contentController.text;

    if (title.isEmpty && content.trim().isEmpty) {
      if (popAfter) {
        alertBoxMessage(context, 'Enter a title or note content to save.');
      }
      return;
    }

    final resolvedTitle = title.isEmpty ? 'Untitled Note' : title;
    _savedExplicitly = true;

    if (_isEdit) {
      context.read<NoteBloc>().add(
            UpdateNoteEvent(
              id: widget.existing!.id,
              title: resolvedTitle,
              content: content,
            ),
          );
    } else {
      context.read<NoteBloc>().add(
            AddNoteEvent(
              title: resolvedTitle,
              content: content,
            ),
          );
    }

    if (popAfter) {
      Navigator.pop(context);
    }
  }

  Future<void> _copyCurrentNote() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    final String text = (title.isNotEmpty && content.isNotEmpty)
        ? '$title\n\n$content'
        : (content.isNotEmpty ? content : title);
    if (text.isEmpty) {
      alertBoxMessage(context, 'Nothing to copy.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Note copied to clipboard')),
      );
  }

  String _formatDateTime(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('MMM dd, yyyy • hh:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.of(context).size.width;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_savedExplicitly && _hasChanges) {
          _saveNote(popAfter: false);
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
          ),
          title: Text(
            _isEdit ? "Edit Note" : "New Note",
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: [
            IconButton(
              tooltip: "Copy Note",
              onPressed: _copyCurrentNote,
              icon: Icon(Icons.copy_rounded, color: colors.textPrimary),
            ),
            if (_isEdit)
              IconButton(
                tooltip: "Delete Note",
                onPressed: () async {
                  final confirm = await yes_or_no_alert(
                    context,
                    "Delete Note",
                    "Are you sure you want to delete this note?",
                  );
                  if (confirm == true && context.mounted) {
                    _savedExplicitly = true;
                    context
                        .read<NoteBloc>()
                        .add(DeleteNoteEvent(widget.existing!.id));
                    Navigator.pop(context);
                  }
                },
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: colors.danger,
                ),
              ),
          ],
        ),
        body: ResponsiveBody(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(width * 0.045, 8, width * 0.045, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isEdit) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Created: ${_formatDateTime(widget.existing!.createdAt)}",
                        style: TextStyle(
                          color: colors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Last updated: ${_formatDateTime(widget.existing!.updatedAt)}",
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              FintechCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                      cursorColor: colors.accent,
                      decoration: InputDecoration(
                        hintText: "Note title",
                        hintStyle: TextStyle(color: colors.textMuted),
                        border: InputBorder.none,
                      ),
                    ),
                    Divider(color: colors.border, height: 14),
                    TextField(
                      controller: _contentController,
                      maxLines: null,
                      minLines: 10,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        height: 1.55,
                      ),
                      cursorColor: colors.accent,
                      decoration: InputDecoration(
                        hintText: "Write your note here...",
                        hintStyle: TextStyle(color: colors.textMuted),
                        border: InputBorder.none,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              CustomButton(
                title: _isEdit ? "Update Note" : "Save Note",
                width: double.infinity,
                ontap: () => _saveNote(popAfter: true),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}
