import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/category_model.dart';

class CategoryRepository {
  final _db = FirebaseDatabaseService.instance;

  Future<CategoryModel> addCategory(dynamic categoryName) async {
    final trimmed = categoryName.toString().trim();
    final id = await _db.nextId('CATEGORY');
    await _db.collection('CATEGORY').doc(id.toString()).set({
      'CATEG_ID': id,
      'CATEG_NAME': trimmed,
    });
    return CategoryModel(val1: id.toString(), val2: trimmed);
  }

  Future<List<CategoryModel>> fetchCategory() async {
    final snap = await _db.collection('CATEGORY').orderBy('CATEG_ID').get();
    return snap.docs.map((doc) => CategoryModel.fromMap(doc.data())).toList();
  }

  Future<void> deleteCategory(dynamic categoryId) async {
    final id = int.tryParse(categoryId.toString());
    if (id == null) return;

    final batch = _db.firestore.batch();
    batch.delete(_db.collection('CATEGORY').doc(id.toString()));

    final expenses = await _db
        .collection('EXPENSE')
        .where('CATEG_ID', isEqualTo: id)
        .get();
    for (final doc in expenses.docs) {
      batch.delete(doc.reference);
    }

    final budgets = await _db
        .collection('BUDGET')
        .where('CATEG_ID', isEqualTo: id)
        .get();
    for (final doc in budgets.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();
  }

  Future<void> updateCategory(dynamic categoryId, dynamic categoryName) async {
    final id = int.tryParse(categoryId.toString());
    if (id == null) return;
    await _db.collection('CATEGORY').doc(id.toString()).update({
      'CATEG_NAME': categoryName.toString(),
    });
  }
}
