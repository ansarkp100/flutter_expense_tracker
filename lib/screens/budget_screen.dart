
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  List<dynamic> budgets = [];
  List<dynamic> categories = [];
  List<dynamic> transactions = [];

  bool isLoading = true;
  int selectedMonth = DateTime.now().month;
  int selectedYear = DateTime.now().year;

  final List<String> months = [
    'January', 'February', 'March', 'April',
    'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December'
  ];

  @override
  void initState() {
    super.initState();
    loadBudgetData();
  }

  Future<void> loadBudgetData() async {
    setState(() => isLoading = true);

    try {
      final results = await Future.wait([
        ApiService.getBudgets(
          month: selectedMonth,
          year: selectedYear,
        ),
        ApiService.getCategories(),
        ApiService.getTransactions(),
      ]);

      if (!mounted) return;

      setState(() {
        budgets = results[0];
        categories = results[1];
        transactions = results[2];
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  double getSpent(int categoryId) {
    double total = 0;

    for (final transaction in transactions) {
      final date = DateTime.tryParse(
        transaction['transaction_date'].toString(),
      );

      if (date == null) continue;

      final transactionCategory =
          int.tryParse(transaction['category'].toString());

      if (transaction['transaction_type'] == 'expense' &&
          transactionCategory == categoryId &&
          date.month == selectedMonth &&
          date.year == selectedYear) {
        total += double.tryParse(
              transaction['amount'].toString(),
            ) ??
            0;
      }
    }

    return total;
  }

  double get totalBudget {
    return budgets.fold<double>(
      0,
      (sum, item) =>
          sum + (double.tryParse(item['amount'].toString()) ?? 0),
    );
  }

  double get totalSpent {
    return budgets.fold<double>(
      0,
      (sum, item) =>
          sum + getSpent(int.parse(item['category'].toString())),
    );
  }

  Future<void> showBudgetDialog({Map<String, dynamic>? budget}) async {
    final amountController = TextEditingController(
      text: budget?['amount']?.toString() ?? '',
    );

    int? selectedCategory = budget == null
        ? null
        : int.tryParse(budget['category'].toString());

    final expenseCategories = categories.where(
      (category) => category['category_type'] == 'expense',
    ).toList();

    if (budget == null && expenseCategories.isNotEmpty) {
      selectedCategory = int.tryParse(
        expenseCategories.first['id'].toString(),
      );
    }

    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                budget == null ? 'Create Budget' : 'Edit Budget',
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (budget == null)
                      DropdownButtonFormField<int>(
                        initialValue: selectedCategory,
                        decoration: const InputDecoration(
                          labelText: 'Expense Category',
                          border: OutlineInputBorder(),
                        ),
                        items: expenseCategories.map((category) {
                          return DropdownMenuItem<int>(
                            value: int.parse(
                              category['id'].toString(),
                            ),
                            child: Text(category['name'].toString()),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedCategory = value;
                          });
                        },
                        validator: (value) =>
                            value == null ? 'Select a category' : null,
                      ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Monthly Budget Amount (₹)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final amount = double.tryParse(value ?? '');

                        if (amount == null || amount <= 0) {
                          return 'Enter a valid amount';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Period: ${months[selectedMonth - 1]} $selectedYear',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;

                    final amount = double.parse(
                      amountController.text.trim(),
                    );

                    try {
                      if (budget == null) {
                        await ApiService.createBudget(
                          categoryId: selectedCategory!,
                          amount: amount,
                          month: selectedMonth,
                          year: selectedYear,
                        );
                      } else {
                        await ApiService.updateBudget(
                          budgetId: int.parse(budget['id'].toString()),
                          amount: amount,
                        );
                      }

                      if (!mounted) return;

                      Navigator.pop(dialogContext);
                      await loadBudgetData();

                      if (!mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Budget saved successfully'),
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(e.toString())),
                      );
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    amountController.dispose();
  }

  Future<void> deleteBudget(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Budget'),
        content: const Text(
          'Are you sure you want to delete this budget?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiService.deleteBudget(id);
      await loadBudgetData();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Widget buildBudgetCard(Map<String, dynamic> budget) {
    final categoryId = int.parse(budget['category'].toString());
    final limit = double.tryParse(budget['amount'].toString()) ?? 0;
    final spent = getSpent(categoryId);
    final remaining = limit - spent;
    final progress = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;

    final isExceeded = spent >= limit;
    final isWarning = spent >= limit * 0.8;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    budget['category_name']?.toString() ?? 'Category',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => showBudgetDialog(budget: budget),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => deleteBudget(
                    int.parse(budget['id'].toString()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Spent: ₹${spent.toStringAsFixed(2)}'),
            const SizedBox(height: 4),
            Text('Budget: ₹${limit.toStringAsFixed(2)}'),
            const SizedBox(height: 4),
            Text(
              remaining >= 0
                  ? 'Remaining: ₹${remaining.toStringAsFixed(2)}'
                  : 'Exceeded by: ₹${remaining.abs().toStringAsFixed(2)}',
              style: TextStyle(
                color: remaining < 0 ? Colors.red : Colors.green,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              color: isExceeded
                  ? Colors.red
                  : isWarning
                      ? Colors.orange
                      : Colors.green,
              backgroundColor: Colors.grey.shade300,
            ),
            const SizedBox(height: 6),
            Text(
              '${(spent / (limit == 0 ? 1 : limit) * 100).toStringAsFixed(1)}% used',
              style: TextStyle(
                color: isExceeded
                    ? Colors.red
                    : isWarning
                        ? Colors.orange
                        : null,
              ),
            ),
            if (isWarning)
              Text(
                isExceeded
                    ? 'Budget limit exceeded!'
                    : 'Warning: You have used 80% or more of this budget.',
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly Budgets'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: loadBudgetData,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: categories.isEmpty
            ? null
            : () => showBudgetDialog(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: selectedMonth,
                    decoration: const InputDecoration(
                      labelText: 'Month',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(12, (index) {
                      return DropdownMenuItem(
                        value: index + 1,
                        child: Text(months[index]),
                      );
                    }),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => selectedMonth = value);
                      loadBudgetData();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: selectedYear,
                    decoration: const InputDecoration(
                      labelText: 'Year',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(6, (index) {
                      final year = DateTime.now().year - 2 + index;
                      return DropdownMenuItem(
                        value: year,
                        child: Text(year.toString()),
                      );
                    }),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => selectedYear = value);
                      loadBudgetData();
                    },
                  ),
                ),
              ],
            ),
          ),
          if (!isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Budget: ₹${totalBudget.toStringAsFixed(2)}'),
                      const SizedBox(height: 6),
                      Text('Total Spent: ₹${totalSpent.toStringAsFixed(2)}'),
                      const SizedBox(height: 6),
                      Text(
                        'Remaining: ₹${(totalBudget - totalSpent).toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : budgets.isEmpty
                    ? const Center(
                        child: Text(
                          'No budgets for this month.\nTap + to create one.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: loadBudgetData,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: budgets.length,
                          itemBuilder: (context, index) {
                            return buildBudgetCard(
                              budgets[index] as Map<String, dynamic>,
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
