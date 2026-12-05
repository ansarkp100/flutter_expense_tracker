
class TransactionModel {
  final int? id;
  final String title;
  final double amount;
  final String category;
  final DateTime date;

  TransactionModel({
    this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.date,
  });
}
