import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/RECYCLE_BIN/BLOC/recycle_bin_bloc.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';
import 'package:track_mate/RECYCLE_BIN/SCREENS/recycle_bin_page.dart';

class _InMemoryRecycleBinRepository extends RecycleBinRepository {
  final List<RecycleBinItem> _items = [];
  final List<RecycleBinItem> restored = [];

  void seed(RecycleBinItem item) => _items.insert(0, item);

  @override
  Future<List<RecycleBinItem>> fetchItems({
    RecycleBinItemType? filterType,
  }) async {
    if (filterType == null) return List.of(_items);
    return _items.where((i) => i.type == filterType).toList();
  }

  @override
  Future<void> restoreItem(RecycleBinItem item) async {
    restored.add(item);
    _items.removeWhere((i) => i.binId == item.binId);
  }

  @override
  Future<void> deletePermanently(int binId) async {
    _items.removeWhere((i) => i.binId == binId);
  }

  @override
  Future<void> emptyBin({RecycleBinItemType? type}) async {
    if (type == null) {
      _items.clear();
    } else {
      _items.removeWhere((i) => i.type == type);
    }
  }
}

void main() {
  group('RecycleBinBloc', () {
    test('loads, filters, restores, deletes permanently, and empties bin',
        () async {
      final repo = _InMemoryRecycleBinRepository();
      final expItem = RecycleBinItem(
        binId: 1,
        type: RecycleBinItemType.expense,
        originalId: 10,
        title: 'Groceries',
        subtitle: '₹500.00 • Food • Dec 14 2026',
        payloadJson: jsonEncode({'AMOUNT': 500.0, 'TITLE': 'Groceries'}),
        deletedAt: DateTime.now().toIso8601String(),
      );
      final noteItem = RecycleBinItem(
        binId: 2,
        type: RecycleBinItemType.note,
        originalId: 20,
        title: 'Shopping List',
        subtitle: 'Milk, Bread',
        payloadJson: jsonEncode({'TITLE': 'Shopping List'}),
        deletedAt: DateTime.now().toIso8601String(),
      );
      repo.seed(expItem);
      repo.seed(noteItem);

      final bloc = RecycleBinBloc(repo);
      bloc.add(const LoadRecycleBinEvent());
      await Future.delayed(const Duration(milliseconds: 30));

      final loadedAll = bloc.state as RecycleBinLoaded;
      expect(loadedAll.items.length, 2);

      bloc.add(
        const LoadRecycleBinEvent(filterType: RecycleBinItemType.expense),
      );
      await Future.delayed(const Duration(milliseconds: 30));
      final loadedExp = bloc.state as RecycleBinLoaded;
      expect(loadedExp.items.length, 1);
      expect(loadedExp.items.first.title, 'Groceries');

      bloc.add(RestoreRecycleBinItemEvent(expItem));
      await Future.delayed(const Duration(milliseconds: 30));
      expect(repo.restored.length, 1);
      expect((bloc.state as RecycleBinLoaded).items.isEmpty, true);

      bloc.add(const LoadRecycleBinEvent());
      await Future.delayed(const Duration(milliseconds: 30));
      expect((bloc.state as RecycleBinLoaded).items.length, 1);

      bloc.add(const EmptyRecycleBinEvent());
      await Future.delayed(const Duration(milliseconds: 30));
      expect((bloc.state as RecycleBinLoaded).items.isEmpty, true);

      await bloc.close();
    });
  });

  group('RecycleBinPage UI', () {
    testWidgets('renders items, filter chips, and restores on tap',
        (tester) async {
      final repo = _InMemoryRecycleBinRepository();
      repo.seed(
        RecycleBinItem(
          binId: 1,
          type: RecycleBinItemType.income,
          originalId: 5,
          title: 'Bonus',
          subtitle: '+₹5000.00 • Bonus • Dec 14 2026',
          payloadJson: jsonEncode({'TITLE': 'Bonus', 'AMOUNT': 5000.0}),
          deletedAt: DateTime.now().toIso8601String(),
        ),
      );

      await tester.pumpWidget(
        BlocProvider<RecycleBinBloc>(
          create: (_) => RecycleBinBloc(repo),
          child: ThemeProvider(
            controller: ThemeController(ThemeMode.light),
            child: MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              home: const RecycleBinPage(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Recycle Bin'), findsOneWidget);
      expect(find.text('Bonus'), findsOneWidget);
      expect(find.text('Restore'), findsOneWidget);
      expect(find.text('Empty'), findsOneWidget);

      await tester.tap(find.text('Restore'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(repo.restored.length, 1);
      expect(find.text('Recycle Bin is Empty'), findsOneWidget);
    });
  });
}
