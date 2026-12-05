
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';

class RecurringTransactionsScreen extends StatefulWidget {
  const RecurringTransactionsScreen({super.key});

  @override
  State<RecurringTransactionsScreen> createState() =>
      _RecurringTransactionsScreenState();
}

class _RecurringTransactionsScreenState
    extends State<RecurringTransactionsScreen> {
  List<dynamic> recurringTransactions = [];
  List<dynamic> categories = [];

  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() => isLoading = true);

    try {
      final results = await Future.wait([
        ApiService.getRecurringTransactions(),
        ApiService.getCategories(),
      ]);

      if (!mounted) return;

      setState(() {
        recurringTransactions = results[0];
        categories = results[1];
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

  String formatDate(dynamic value) {
    if (value == null || value.toString().isEmpty) return 'Not set';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return value.toString();

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<DateTime?> pickDate(DateTime? initialDate) async {
    return showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  Future<void> showRecurringDialog({
    Map<String, dynamic>? item,
  }) async {
    final isEditing = item != null;

    final amountController = TextEditingController(
      text: item?['amount']?.toString() ?? '',
    );

    final descriptionController = TextEditingController(
      text: item?['description']?.toString() ?? '',
    );

    String transactionType =
        item?['transaction_type']?.toString() ?? 'expense';

    String frequency =
        item?['frequency']?.toString() ?? 'monthly';

    int? selectedCategory = item == null
        ? null
        : int.tryParse(item['category'].toString());

    DateTime startDate = DateTime.tryParse(
          item?['start_date']?.toString() ?? '',
        ) ??
        DateTime.now();

    DateTime? endDate = DateTime.tryParse(
      item?['end_date']?.toString() ?? '',
    );

    final formKey = GlobalKey<FormState>();

    List<dynamic> filteredCategories() {
      return categories.where((category) {
        return category['category_type'] == transactionType;
      }).toList();
    }

    if (!isEditing && filteredCategories().isNotEmpty) {
      selectedCategory = int.tryParse(
        filteredCategories().first['id'].toString(),
      );
    }

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final availableCategories = filteredCategories();

            return AlertDialog(
              title: Text(
                isEditing
                    ? 'Edit Recurring Transaction'
                    : 'Add Recurring Transaction',
              ),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: transactionType,
                          decoration: const InputDecoration(
                            labelText: 'Transaction Type',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'expense',
                              child: Text('Expense'),
                            ),
                            DropdownMenuItem(
                              value: 'income',
                              child: Text('Income'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;

                            setDialogState(() {
                              transactionType = value;
                              selectedCategory =
                                  availableCategories.isEmpty
                                      ? null
                                      : int.tryParse(
                                          availableCategories.first['id']
                                              .toString(),
                                        );
                            });
                          },
                        ),
                        const SizedBox(height: 16),

                        DropdownButtonFormField<int>(
                          initialValue: selectedCategory,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                            border: OutlineInputBorder(),
                          ),
                          items: availableCategories.map((category) {
                            return DropdownMenuItem<int>(
                              value: int.parse(category['id'].toString()),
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
                          keyboardType:
                              const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Amount (₹)',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            final amount =
                                double.tryParse(value ?? '');

                            if (amount == null || amount <= 0) {
                              return 'Enter a valid amount';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        TextFormField(
                          controller: descriptionController,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),

                        DropdownButtonFormField<String>(
                          initialValue: frequency,
                          decoration: const InputDecoration(
                            labelText: 'Frequency',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'daily',
                              child: Text('Daily'),
                            ),
                            DropdownMenuItem(
                              value: 'weekly',
                              child: Text('Weekly'),
                            ),
                            DropdownMenuItem(
                              value: 'monthly',
                              child: Text('Monthly'),
                            ),
                            DropdownMenuItem(
                              value: 'yearly',
                              child: Text('Yearly'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() {
                                frequency = value;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 16),

                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Start Date'),
                          subtitle: Text(formatDate(
                            startDate.toIso8601String(),
                          )),
                          trailing: const Icon(Icons.calendar_month),
                          onTap: () async {
                            final date = await pickDate(startDate);

                            if (date != null) {
                              setDialogState(() {
                                startDate = date;
                              });
                            }
                          },
                        ),

                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('End Date (Optional)'),
                          subtitle: Text(
                            endDate == null
                                ? 'No end date'
                                : formatDate(
                                    endDate!.toIso8601String(),
                                  ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (endDate != null)
                                IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    setDialogState(() {
                                      endDate = null;
                                    });
                                  },
                                ),
                              const Icon(Icons.calendar_month),
                            ],
                          ),
                          onTap: () async {
                            final date = await pickDate(
                              endDate ?? startDate,
                            );

                            if (date != null) {
                              setDialogState(() {
                                endDate = date;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ),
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

                    if (endDate != null &&
                        endDate!.isBefore(startDate)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'End date cannot be before start date',
                          ),
                        ),
                      );
                      return;
                    }

                    final amount =
                        double.parse(amountController.text.trim());

                    final startDateString =
                        startDate.toIso8601String().split('T').first;

                    final endDateString =
                        endDate?.toIso8601String().split('T').first;

                    try {
                      if (isEditing) {
                        await ApiService.updateRecurringTransaction(
                          recurringId:
                              int.parse(item['id'].toString()),
                          updates: {
                            'transaction_type': transactionType,
                            'category': selectedCategory,
                            'amount': amount,
                            'description':
                                descriptionController.text.trim(),
                            'frequency': frequency,
                            'start_date': startDateString,
                            'end_date': endDateString,
                          },
                        );
                      } else {
                        await ApiService.createRecurringTransaction(
                          transactionType: transactionType,
                          categoryId: selectedCategory!,
                          amount: amount,
                          description:
                              descriptionController.text.trim(),
                          frequency: frequency,
                          startDate: startDateString,
                          endDate: endDateString,
                        );
                      }

                      if (!mounted) return;

                      Navigator.pop(dialogContext);
                      await loadData();
                    } catch (e) {
                      if (!mounted) return;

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
    descriptionController.dispose();
  }

  Future<void> toggleStatus(Map<String, dynamic> item) async {
    final id = int.parse(item['id'].toString());
    final isActive = item['is_active'] == true;

    try {
      await ApiService.updateRecurringTransaction(
        recurringId: id,
        updates: {'is_active': !isActive},
      );

      await loadData();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> deleteRecurringTransaction(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Recurring Transaction'),
        content: const Text(
          'Are you sure you want to delete this recurring transaction?',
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
      await ApiService.deleteRecurringTransaction(id);
      await loadData();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Widget buildRecurringCard(Map<String, dynamic> item) {
    final isActive = item['is_active'] == true;

    final amount =
        double.tryParse(item['amount'].toString()) ?? 0;

    final transactionType =
        item['transaction_type']?.toString() ?? 'expense';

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
                    item['category_name']?.toString() ?? 'Category',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => showRecurringDialog(item: item),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => deleteRecurringTransaction(
                    int.parse(item['id'].toString()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${transactionType == 'income' ? 'Income' : 'Expense'}'
              ' • ${item['frequency']}',
            ),
            const SizedBox(height: 6),
            Text(
              'Amount: ₹${amount.toStringAsFixed(2)}',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
            if ((item['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Description: ${item['description']}'),
            ],
            const SizedBox(height: 6),
            Text('Start Date: ${formatDate(item['start_date'])}'),
            Text('Next Due: ${formatDate(item['next_due_date'])}'),
            if (item['end_date'] != null)
              Text('End Date: ${formatDate(item['end_date'])}'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isActive ? 'Active' : 'Paused',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isActive ? Colors.green : Colors.orange,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => toggleStatus(item),
                  icon: Icon(
                    isActive ? Icons.pause : Icons.play_arrow,
                  ),
                  label: Text(isActive ? 'Pause' : 'Resume'),
                ),
              ],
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
        title: const Text('Recurring Transactions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: loadData,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: categories.isEmpty
            ? null
            : () => showRecurringDialog(),
        child: const Icon(Icons.add),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : recurringTransactions.isEmpty
              ? const Center(
                  child: Text(
                    'No recurring transactions yet.\nTap + to create one.',
                    textAlign: TextAlign.center,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: loadData,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: recurringTransactions.length,
                    itemBuilder: (context, index) {
                      return buildRecurringCard(
                        recurringTransactions[index]
                            as Map<String, dynamic>,
                      );
                    },
                  ),
                ),
    );
  }
}
