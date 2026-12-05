
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';

class TransactionManagementScreen extends StatefulWidget {
  const TransactionManagementScreen({super.key});

  @override
  State<TransactionManagementScreen> createState() =>
      _TransactionManagementScreenState();
}

class _TransactionManagementScreenState
    extends State<TransactionManagementScreen> {
  List<dynamic> transactions = [];
  List<dynamic> categories = [];

  bool isLoading = true;
  String? errorMessage;
  String selectedType = 'all';

  String money(double amount) {
    return NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 2,
    ).format(amount);
  }

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    try {
      final results = await Future.wait([
        ApiService.getTransactions(),
        ApiService.getCategories(),
      ]);

      if (!mounted) return;

      setState(() {
        transactions = results[0];
        categories = results[1];
        isLoading = false;
        errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString();
      });
    }
  }

  List<dynamic> get filteredTransactions {
    if (selectedType == 'all') return transactions;

    return transactions
        .where((t) => t['transaction_type'] == selectedType)
        .toList();
  }

  Future<void> editTransaction(dynamic transaction) async {
    final id = transaction['id'] as int;
    final type = transaction['transaction_type'].toString();

    final titleController = TextEditingController(
      text: transaction['description']?.toString() ?? '',
    );

    final amountController = TextEditingController(
      text: transaction['amount'].toString(),
    );

    String categoryName =
        transaction['category_name']?.toString() ?? '';

    final availableCategories = categories
        .where((c) => c['category_type'] == type)
        .toList();

    if (!availableCategories.any(
      (c) => c['name'].toString() == categoryName,
    )) {
      categoryName = availableCategories.isNotEmpty
          ? availableCategories.first['name'].toString()
          : '';
    }

    DateTime selectedDate = DateTime.tryParse(
          transaction['transaction_date'].toString(),
        ) ??
        DateTime.now();

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                type == 'income' ? 'Edit Income' : 'Edit Expense',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: titleController,
                        decoration: const InputDecoration(
                          labelText: 'Title',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter a title';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: amountController,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Amount',
                          prefixText: '₹ ',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final amount = double.tryParse(
                            value?.trim() ?? '',
                          );

                          if (amount == null ||
                              !amount.isFinite ||
                              amount <= 0) {
                            return 'Enter a valid amount';
                          }

                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: categoryName.isEmpty
                            ? null
                            : categoryName,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          border: OutlineInputBorder(),
                        ),
                        items: availableCategories.map((c) {
                          final name = c['name'].toString();
                          return DropdownMenuItem(
                            value: name,
                            child: Text(name),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() {
                              categoryName = value;
                            });
                          }
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Select a category';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.calendar_month),
                        title: const Text('Transaction Date'),
                        subtitle: Text(
                          DateFormat('dd MMM yyyy').format(selectedDate),
                        ),
                        trailing: const Icon(Icons.edit_calendar),
                        onTap: () async {
                          final date = await showDatePicker(
                            context: dialogContext,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );

                          if (date != null) {
                            setDialogState(() {
                              selectedDate = date;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(dialogContext, true);
                    }
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != true || !mounted) {
      titleController.dispose();
      amountController.dispose();
      return;
    }

    try {
      await ApiService.updateTransaction(
        transactionId: id,
        categoryId: availableCategories.firstWhere(
          (c) => c['name'].toString() == categoryName,
        )['id'] as int,
        amount: double.parse(amountController.text.trim()),
        description: titleController.text.trim(),
        transactionDate: DateFormat('yyyy-MM-dd').format(selectedDate),
      );

      if (!mounted) return;

      await loadData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaction updated successfully.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      titleController.dispose();
      amountController.dispose();
    }
  }

  Future<void> deleteTransaction(dynamic transaction) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Transaction'),
        content: Text(
          'Delete "${transaction['description']}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await ApiService.deleteTransaction(
        transaction['id'] as int,
      );

      await loadData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Transaction deleted successfully.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Income & Expense Management'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(errorMessage!),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () {
                          setState(() => isLoading = true);
                          loadData();
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: loadData,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'all',
                              label: Text('All'),
                            ),
                            ButtonSegment(
                              value: 'income',
                              label: Text('Income'),
                            ),
                            ButtonSegment(
                              value: 'expense',
                              label: Text('Expenses'),
                            ),
                          ],
                          selected: {selectedType},
                          onSelectionChanged: (selection) {
                            setState(() {
                              selectedType = selection.first;
                            });
                          },
                        ),
                      ),
                      Expanded(
                        child: filteredTransactions.isEmpty
                            ? const Center(
                                child: Text('No transactions found.'),
                              )
                            : ListView.builder(
                                physics:
                                    const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                itemCount: filteredTransactions.length,
                                itemBuilder: (context, index) {
                                  final transaction =
                                      filteredTransactions[index];

                                  final isIncome =
                                      transaction['transaction_type'] ==
                                          'income';

                                  final amount = double.tryParse(
                                        transaction['amount'].toString(),
                                      ) ??
                                      0.0;

                                  final date = DateTime.tryParse(
                                    transaction['transaction_date']
                                        .toString(),
                                  );

                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: isIncome
                                            ? Colors.green.withValues(
                                                alpha: 0.12,
                                              )
                                            : Colors.red.withValues(
                                                alpha: 0.12,
                                              ),
                                        child: Icon(
                                          isIncome
                                              ? Icons.trending_up
                                              : Icons.trending_down,
                                          color: isIncome
                                              ? Colors.green
                                              : Colors.red,
                                        ),
                                      ),
                                      title: Text(
                                        transaction['description']
                                                ?.toString() ??
                                            'Transaction',
                                      ),
                                      subtitle: Text(
                                        '${transaction['category_name']} • '
                                        '${date == null ? '' : DateFormat('dd MMM yyyy').format(date)}',
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${isIncome ? '+' : '-'}${money(amount)}',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: isIncome
                                                  ? Colors.green
                                                  : Colors.red,
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            onSelected: (value) {
                                              if (value == 'edit') {
                                                editTransaction(transaction);
                                              } else if (value == 'delete') {
                                                deleteTransaction(transaction);
                                              }
                                            },
                                            itemBuilder: (context) => const [
                                              PopupMenuItem(
                                                value: 'edit',
                                                child: Text('Edit'),
                                              ),
                                              PopupMenuItem(
                                                value: 'delete',
                                                child: Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
