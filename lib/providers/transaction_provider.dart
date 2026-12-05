
import 'package:flutter/foundation.dart';
import 'package:drift/drift.dart';

import '../models/transaction_model.dart';
import '../services/database.dart';

class TransactionProvider extends ChangeNotifier {
  final AppDatabase _database;

  List<TransactionModel> _transactions = [];

  TransactionProvider(this._database) {
    loadExpenses();
  }

  List<TransactionModel> get transactions => _transactions;

  double get totalExpenses => _transactions.fold(
        0,
        (total, transaction) => total + transaction.amount,
      );

  // Load expenses from database
  Future<void> loadExpenses() async {
    final expenses = await _database.getAllExpenses();

    _transactions = expenses.map((expense) {
      return TransactionModel(
        id: expense.id,
        title: expense.title,
        amount: expense.amount,
        category: expense.category,
        date: expense.date,
      );
    }).toList();

    notifyListeners();
  }

  // Add expense
  Future<void> addExpense(TransactionModel transaction) async {
    await _database.insertExpense(
      ExpensesCompanion.insert(
        title: transaction.title,
        amount: transaction.amount,
        category: transaction.category,
        date: transaction.date,
      ),
    );

    await loadExpenses();
  }

  // Update expense
  Future<void> updateExpense(
    int index,
    TransactionModel transaction,
  ) async {
    final existing = _transactions[index];

    await (_database.update(_database.expenses)
          ..where((tbl) => tbl.id.equals(existing.id!)))
        .write(
      ExpensesCompanion(
        title: Value(transaction.title),
        amount: Value(transaction.amount),
        category: Value(transaction.category),
        date: Value(transaction.date),
      ),
    );

    await loadExpenses();
  }

  // Delete expense
  Future<void> deleteExpense(int index) async {
    final existing = _transactions[index];

    await _database.deleteExpense(existing.id!);

    await loadExpenses();
  }
}
