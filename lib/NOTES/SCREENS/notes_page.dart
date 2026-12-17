import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/NOTES/SCREENS/note_editor_page.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<NoteBloc>().add(const LoadNotesEvent());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatUpdated(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('MMM dd, yyyy • hh:mm a').format(dt);
  }

  Future<void> _copyNote(NoteModel note) async {
    final title = note.title.trim();
    final content = note.content.trim();
    final String text = (title.isNotEmpty && content.isNotEmpty)
        ? '$title\n\n$content'
        : (content.isNotEmpty ? content : title);
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Note copied to clipboard')),
      );
  }

  void _openEditor({NoteModel? note}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NoteEditorPage(existing: note),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        ),
        title: Text(
          "Quick Notes",
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          BlocBuilder<NoteBloc, NoteState>(
            builder: (context, state) {
              if (state is! NoteLoaded) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      "${state.allNotes.length} notes",
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: ResponsiveBody(
        child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(width * 0.04, 8, width * 0.04, 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() {});
                  context.read<NoteBloc>().add(SearchNotesEvent(value));
                },
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                cursorColor: colors.accent,
                decoration: InputDecoration(
                  hintText: "Search notes by title or content",
                  hintStyle: TextStyle(color: colors.textMuted, fontSize: 14),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: colors.textSecondary,
                    size: 20,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear_rounded,
                            color: colors.textSecondary,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                            context
                                .read<NoteBloc>()
                                .add(const SearchNotesEvent(''));
                          },
                        )
                      : null,
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: BlocBuilder<NoteBloc, NoteState>(
              builder: (context, state) {
                if (state is NoteLoading || state is NoteInitial) {
                  return const AppShimmerList();
                }
                if (state is NoteError) {
                  return EmptyStateCard(
                    icon: Icons.error_outline_rounded,
                    title: "Unable to Load Notes",
                    subtitle: state.message,
                  );
                }
                final loaded = state as NoteLoaded;
                final notes = loaded.filteredNotes;
                return Column(
                  children: [
                    AppProcessingBar(isProcessing: loaded.isProcessing),
                    Expanded(
                      child: notes.isEmpty
                          ? EmptyStateCard(
                              icon: loaded.searchQuery.trim().isNotEmpty
                                  ? Icons.search_off_rounded
                                  : Icons.sticky_note_2_outlined,
                              title: loaded.searchQuery.trim().isNotEmpty
                                  ? "No Matching Notes"
                                  : "No Notes Yet",
                              subtitle: loaded.searchQuery.trim().isNotEmpty
                                  ? "Try a different title or keyword."
                                  : "Tap Add Note below to jot down a quick idea or reminder.",
                            )
                          : AppResponsive.isTablet(width)
                              ? RefreshIndicator(
                                  color: colors.accent,
                                  onRefresh: () async {
                                    context
                                        .read<NoteBloc>()
                                        .add(const LoadNotesEvent());
                                    await Future.delayed(
                                      const Duration(milliseconds: 350),
                                    );
                                  },
                                  child: GridView.builder(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.fromLTRB(
                                      AppResponsive.horizontalPadding(width),
                                      4,
                                      AppResponsive.horizontalPadding(width),
                                      92,
                                    ),
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: 1.55,
                                    ),
                                    itemCount: notes.length,
                                    itemBuilder: (context, index) =>
                                        _buildNoteCard(
                                            context, notes[index], colors),
                                  ),
                                )
                              : RefreshIndicator(
                                  color: colors.accent,
                                  onRefresh: () async {
                                    context
                                        .read<NoteBloc>()
                                        .add(const LoadNotesEvent());
                                    await Future.delayed(
                                      const Duration(milliseconds: 350),
                                    );
                                  },
                                  child: ListView.builder(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.fromLTRB(
                                      AppResponsive.horizontalPadding(width),
                                      4,
                                      AppResponsive.horizontalPadding(width),
                                      92,
                                    ),
                                    itemCount: notes.length,
                                    itemBuilder: (context, index) => Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: _buildNoteCard(
                                          context, notes[index], colors),
                                    ),
                                  ),
                                ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: colors.accent,
        foregroundColor: colors.onAccent,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          "Add Note",
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        onPressed: () => _openEditor(),
      ),
    );
  }

  Widget _buildNoteCard(
    BuildContext context,
    NoteModel note,
    AppThemeColors colors,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openEditor(note: note),
      child: FintechCard(
        padding: const EdgeInsets.all(16),
        borderRadius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.warning.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.sticky_note_2_rounded,
                    color: colors.warning,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    note.title.isEmpty ? "Untitled Note" : note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: "Copy Note",
                  onPressed: () => _copyNote(note),
                  icon: Icon(
                    Icons.copy_rounded,
                    color: colors.textSecondary,
                    size: 18,
                  ),
                ),
                IconButton(
                  tooltip: "Delete Note",
                  onPressed: () async {
                    final confirm = await yes_or_no_alert(
                      context,
                      "Delete Note",
                      "Are you sure you want to delete '${note.title}'?",
                    );
                    if (confirm == true && context.mounted) {
                      context.read<NoteBloc>().add(DeleteNoteEvent(note.id));
                    }
                  },
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: colors.danger,
                    size: 19,
                  ),
                ),
              ],
            ),
            if (note.content.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                note.content.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              "Updated ${_formatUpdated(note.updatedAt)}",
              style: TextStyle(
                color: colors.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
