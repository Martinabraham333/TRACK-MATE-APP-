import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/category_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_textfield.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_appbar.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/drawer_widget.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

class CreateCategory extends StatefulWidget {
  const CreateCategory({super.key});

  @override
  State<CreateCategory> createState() => _CreateCategoryState();
}

class _CreateCategoryState extends State<CreateCategory> {
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  List<CategoryModel> CategoryList = [];

  @override
  void initState() {
    super.initState();
    BlocProvider.of<CategoryBloc>(context).add(const FetchCategory());
  }

  @override
  void dispose() {
    _categoryController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _openCategorySheet({CategoryModel? existing}) {
    final bool isEdit = existing != null;
    _categoryController.text = isEdit ? existing.val2 : '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surface,
      builder: (BuildContext sheetContext) {
        final width = MediaQuery.of(sheetContext).size.width;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(
                title: isEdit ? "Edit Category" : "New Category",
                subtitle: isEdit
                    ? "Rename this category across your expenses and budgets"
                    : "Create a category to organize your spending",
              ),
              CustomTextField(
                controller: _categoryController,
                hintText: "e.g., Groceries, Coffee, Utilities",
                widthSize: double.infinity,
                icon: Icons.grid_view_rounded,
              ),
              const SizedBox(height: 22),
              CustomButton(
                title: isEdit ? "Update Category" : "Save Category",
                width: width,
                ontap: () {
                  final name = _categoryController.text.trim();
                  if (name.isEmpty) {
                    alertBoxMessage(sheetContext, 'Enter Category Name ...!');
                    return;
                  }
                  if (isEdit) {
                    BlocProvider.of<CategoryBloc>(context).add(
                      UpdateCategory(existing.val1, name),
                    );
                  } else {
                    BlocProvider.of<CategoryBloc>(context).add(
                      AddCategory(name),
                    );
                  }
                  _categoryController.clear();
                  Navigator.pop(sheetContext);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.background,
      drawer: const DrawerWidget(),
      body: Builder(
        builder: (context) {
          return SafeArea(
            child: Column(
              children: [
                CustomeAppBar(
                  title: 'Category',
                  menuOntap: () => Scaffold.of(context).openDrawer(),
                ),
                Expanded(
                  child: ResponsiveBody(
                    child: BlocListener<CategoryBloc, CategoryState>(
                    listener: (context, state) {
                      state.whenOrNull(
                        loaded: (_, msg) {
                          if (msg.trim().isNotEmpty) {
                            showActionSnackBar(context, msg);
                            _categoryController.clear();
                            _searchController.clear();
                            BlocProvider.of<CategoryBloc>(context)
                                .add(const FetchCategory());
                          }
                        },
                        error: (msg) {
                          showActionSnackBar(
                            context,
                            msg.toString(),
                            isError: true,
                          );
                        },
                      );
                    },
                    child: BlocBuilder<CategoryBloc, CategoryState>(
                      builder: (context, state) {
                        return state.when(
                          loaded: (List<CategoryModel> category, String msg) {
                            CategoryList = category;
                            return _buildCreateCategoryUi(context, category);
                          },
                          loading: () => const AppShimmerList(),
                          initial: () => const AppShimmerList(),
                          error: (msg) => EmptyStateCard(
                            icon: Icons.error_outline_rounded,
                            title: "Unable to Load Categories",
                            subtitle: msg.toString(),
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
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: colors.accent,
        foregroundColor: colors.onAccent,
        elevation: 6,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          "Add Category",
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        onPressed: () => _openCategorySheet(),
      ),
    );
  }

  Widget _buildCreateCategoryUi(
    BuildContext context,
    List<CategoryModel> category,
  ) {
    final width = MediaQuery.of(context).size.width;
    final colors = context.appColors;
    final bool hasQuery = _searchController.text.trim().isNotEmpty;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(width * 0.04, 14, width * 0.04, 10),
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
                BlocProvider.of<CategoryBloc>(context)
                    .add(CategoryEvent.searchCategory(value));
              },
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              cursorColor: colors.accent,
              decoration: InputDecoration(
                hintText: "Search categories",
                hintStyle: TextStyle(
                  color: colors.textMuted,
                  fontSize: 14,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: colors.textSecondary,
                  size: 20,
                ),
                suffixIcon: hasQuery
                    ? IconButton(
                        icon: Icon(
                          Icons.clear_rounded,
                          color: colors.textSecondary,
                          size: 18,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                          BlocProvider.of<CategoryBloc>(context)
                              .add(const CategoryEvent.searchCategory(''));
                        },
                      )
                    : null,
                border: InputBorder.none,
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(width * 0.04, 4, width * 0.04, 10),
          child: Row(
            children: [
              Text(
                "All Categories",
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  "${category.length} total",
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: category.isEmpty
              ? EmptyStateCard(
                  icon: hasQuery
                      ? Icons.search_off_rounded
                      : Icons.grid_view_rounded,
                  title: hasQuery
                      ? "No Matching Categories"
                      : "No Category Added",
                  subtitle: hasQuery
                      ? "Try a different search keyword."
                      : "Tap Add Category below to create your first spending category.",
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    width * 0.04,
                    2,
                    width * 0.04,
                    92,
                  ),
                  itemCount: category.length,
                  itemBuilder: (context, index) {
                    final item = category[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: FintechCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        borderRadius: 18,
                        child: Row(
                          children: [
                            CategoryAvatar(name: item.val2, size: 42),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                item.val2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _CategoryActionBtn(
                              icon: Icons.edit_outlined,
                              color: colors.accentCyan,
                              onTap: () => _openCategorySheet(existing: item),
                            ),
                            const SizedBox(width: 6),
                            _CategoryActionBtn(
                              icon: Icons.delete_outline_rounded,
                              color: colors.danger,
                              onTap: () async {
                                bool? yesOrNo = await yes_or_no_alert(
                                  context,
                                  "Delete Category",
                                  "Are you sure you want to delete '${item.val2}' and its linked records?",
                                );
                                if (yesOrNo == true && context.mounted) {
                                  BlocProvider.of<CategoryBloc>(context)
                                      .add(DeleteCategory(item.val1));
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CategoryActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CategoryActionBtn({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }
}
