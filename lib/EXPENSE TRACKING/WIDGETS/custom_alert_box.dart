import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/category_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

Future<void> showCategoryPickerSheet({
  required BuildContext context,
  required String title,
  required List dataList,
  required Function(dynamic) onSelected,
  String? selectedCategory,
  bool allowQuickAdd = true,
}) {
  final colors = context.appColors;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetCtx) {
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.78,
            ),
            child: _CategoryPickerContent(
              title: title,
              dataList: dataList,
              onTap: onSelected,
              selectedCategory: selectedCategory,
              allowQuickAdd: allowQuickAdd,
              isBottomSheet: true,
            ),
          ),
        ),
      );
    },
  );
}

class CustomAlertBox extends StatelessWidget {
  final String title;
  final List DataList;
  final Function(dynamic) ontap;
  final String? selectedCategory;
  final bool allowQuickAdd;

  const CustomAlertBox({
    super.key,
    required this.title,
    required this.DataList,
    required this.ontap,
    this.selectedCategory,
    this.allowQuickAdd = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final height = MediaQuery.sizeOf(context).height;

    return Dialog(
      backgroundColor: colors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.border),
      ),
      child: SizedBox(
        width: AppResponsive.dialogWidth(width),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height * 0.74),
          child: _CategoryPickerContent(
            title: title,
            dataList: DataList,
            onTap: ontap,
            selectedCategory: selectedCategory,
            allowQuickAdd: allowQuickAdd,
            isBottomSheet: false,
          ),
        ),
      ),
    );
  }
}

class _CategoryPickerContent extends StatefulWidget {
  final String title;
  final List dataList;
  final Function(dynamic) onTap;
  final String? selectedCategory;
  final bool allowQuickAdd;
  final bool isBottomSheet;

  const _CategoryPickerContent({
    required this.title,
    required this.dataList,
    required this.onTap,
    this.selectedCategory,
    this.allowQuickAdd = true,
    this.isBottomSheet = false,
  });

  @override
  State<_CategoryPickerContent> createState() => _CategoryPickerContentState();
}

class _CategoryPickerContentState extends State<_CategoryPickerContent> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _newCategoryController = TextEditingController();
  bool _showQuickAddForm = false;
  bool _savingCategory = false;
  String? _quickAddError;

  @override
  void dispose() {
    _searchController.dispose();
    _newCategoryController.dispose();
    super.dispose();
  }

  Future<void> _createAndSelectCategory(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) {
      setState(() => _quickAddError = 'Please enter a category name');
      return;
    }

    for (final item in widget.dataList) {
      if (item.val2.toString().trim().toLowerCase() == name.toLowerCase()) {
        widget.onTap(item);
        if (mounted) Navigator.pop(context);
        return;
      }
    }

    setState(() {
      _savingCategory = true;
      _quickAddError = null;
    });

    try {
      final repo = context.read<CategoryRepository>();
      final created = await repo.addCategory(name);
      if (!mounted) return;
      context.read<CategoryBloc>().add(const FetchCategory());
      widget.onTap(created);
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _savingCategory = false;
        _quickAddError = 'Could not add category. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final rawQuery = _searchController.text.trim();
    final query = rawQuery.toLowerCase();
    final filtered = query.isEmpty
        ? widget.dataList
        : widget.dataList
            .where((item) =>
                item.val2.toString().toLowerCase().contains(query))
            .toList();
    final hasExactMatch = query.isNotEmpty &&
        widget.dataList.any(
          (item) => item.val2.toString().trim().toLowerCase() == query,
        );
    final selectedLower = widget.selectedCategory?.trim().toLowerCase() ?? '';
    final previewNewName = _newCategoryController.text.trim();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        widget.isBottomSheet ? 10 : 18,
        18,
        16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.isBottomSheet) ...[
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.grid_view_rounded,
                  color: colors.accent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      "Pick one or add a new category",
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(
                  Icons.close_rounded,
                  color: colors.textSecondary,
                  size: 20,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: colors.surfaceElevated,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.border),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(color: colors.textPrimary, fontSize: 14),
                    cursorColor: colors.accent,
                    decoration: InputDecoration(
                      hintText: "Search or type new...",
                      hintStyle: TextStyle(
                        color: colors.textMuted,
                        fontSize: 13.5,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: colors.textSecondary,
                        size: 20,
                      ),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              icon: Icon(
                                Icons.clear_rounded,
                                color: colors.textSecondary,
                                size: 18,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ),
              if (widget.allowQuickAdd) ...[
                const SizedBox(width: 8),
                Material(
                  color: _showQuickAddForm
                      ? colors.surfaceElevated
                      : colors.accent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _savingCategory
                        ? null
                        : () {
                            setState(() {
                              _showQuickAddForm = !_showQuickAddForm;
                              _quickAddError = null;
                              if (_showQuickAddForm && rawQuery.isNotEmpty) {
                                _newCategoryController.text = rawQuery;
                              }
                            });
                          },
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: _showQuickAddForm
                            ? Border.all(color: colors.border)
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _showQuickAddForm
                                ? Icons.close_rounded
                                : Icons.add_rounded,
                            color: _showQuickAddForm
                                ? colors.textSecondary
                                : colors.onAccent,
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _showQuickAddForm ? "Cancel" : "New",
                            style: TextStyle(
                              color: _showQuickAddForm
                                  ? colors.textSecondary
                                  : colors.onAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (widget.allowQuickAdd && _showQuickAddForm) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      CategoryAvatar(
                        name: previewNewName.isEmpty
                            ? 'Category'
                            : previewNewName,
                        size: 38,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _newCategoryController,
                          autofocus: true,
                          textCapitalization: TextCapitalization.words,
                          enabled: !_savingCategory,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                          cursorColor: colors.accent,
                          onSubmitted: _createAndSelectCategory,
                          decoration: InputDecoration(
                            hintText: "Category name (e.g. Coffee, Fuel)",
                            hintStyle: TextStyle(
                              color: colors.textMuted,
                              fontSize: 13,
                            ),
                            filled: true,
                            fillColor: colors.surface,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: colors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: colors.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: colors.accent),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_quickAddError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _quickAddError!,
                      style: TextStyle(
                        color: colors.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _savingCategory
                        ? null
                        : () => _createAndSelectCategory(
                              _newCategoryController.text,
                            ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: colors.onAccent,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _savingCategory
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.onAccent,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _savingCategory ? "Saving..." : "Save & Select Category",
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (widget.allowQuickAdd &&
              rawQuery.isNotEmpty &&
              !hasExactMatch &&
              !_showQuickAddForm) ...[
            const SizedBox(height: 10),
            Material(
              color: colors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _savingCategory
                    ? null
                    : () => _createAndSelectCategory(rawQuery),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      CategoryAvatar(name: rawQuery, size: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Create "$rawQuery"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.accent,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              "Tap to add and select immediately",
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_savingCategory)
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.accent,
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colors.accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            color: colors.onAccent,
                            size: 16,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Flexible(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.category_outlined,
                          size: 36,
                          color: colors.textMuted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "No matching categories",
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.allowQuickAdd && rawQuery.isEmpty) ...[
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() => _showQuickAddForm = true);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.accent,
                              foregroundColor: colors.onAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text(
                              "Add New Category",
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final name = item.val2.toString();
                      final isSelected = selectedLower.isNotEmpty &&
                          name.trim().toLowerCase() == selectedLower;
                      return Material(
                        color: isSelected
                            ? colors.accent.withValues(alpha: 0.12)
                            : colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            widget.onTap(item);
                            Navigator.pop(context);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? colors.accent.withValues(alpha: 0.6)
                                    : colors.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                CategoryAvatar(name: name, size: 38),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: TextStyle(
                                      color: isSelected
                                          ? colors.accent
                                          : colors.textPrimary,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                                Icon(
                                  isSelected
                                      ? Icons.check_circle_rounded
                                      : Icons.chevron_right_rounded,
                                  color: isSelected
                                      ? colors.accent
                                      : colors.textMuted,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

Future<dynamic> alertBoxMessage(BuildContext context, String message) {
  return showDialog(
    context: context,
    builder: (context) {
      final colors = context.appColors;
      return Dialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.warning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.info_outline_rounded,
                      color: colors.warning,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Notice",
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                message,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    "Got it",
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
