
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() =>
      _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final TextEditingController searchController =
      TextEditingController();

  List<dynamic> transactions = [];

  bool isLoading = true;
  String? errorMessage;

  String selectedCategory = 'All';
  String selectedType = 'All';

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
    loadTransactions();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadTransactions() async {
    try {
      final data = await ApiService.getTransactions();

      if (!mounted) return;

      setState(() {
        transactions = data;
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

  double get totalExpenses {
    return transactions
        .where((t) => t['transaction_type'] == 'expense')
        .fold(
          0.0,
          (sum, t) =>
              sum +
              (double.tryParse(t['amount'].toString()) ?? 0.0),
        );
  }

  List<String> get availableCategories {
    final names = transactions
        .map((t) => t['category_name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();

    names.sort();

    return ['All', ...names];
  }

  List<dynamic> get filteredTransactions {
    final search = searchController.text.toLowerCase();

    return transactions.where((transaction) {
      final title =
          transaction['description']?.toString().toLowerCase() ?? '';

      final category =
          transaction['category_name']?.toString() ?? '';

      final type =
          transaction['transaction_type']?.toString() ?? '';

      final matchesSearch =
          title.contains(search) ||
          category.toLowerCase().contains(search);

      final matchesCategory =
          selectedCategory == 'All' ||
          category == selectedCategory;

      final matchesType =
          selectedType == 'All' ||
          type == selectedType.toLowerCase();

      return matchesSearch && matchesCategory && matchesType;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 2,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Transactions',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 40,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          errorMessage!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: loadTransactions,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: loadTransactions,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // Total expenses card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Expenses',
                                style: TextStyle(
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                formatter.format(totalExpenses),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${transactions.length} transactions',
                                style: const TextStyle(
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Search
                        TextField(
                          controller: searchController,
                          decoration: InputDecoration(
                            hintText: 'Search transactions...',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                searchController.clear();
                                setState(() {});
                              },
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onChanged: (value) {
                            setState(() {});
                          },
                        ),

                        const SizedBox(height: 12),

                        // Category filter
                        DropdownButtonFormField<String>(
                          initialValue: selectedCategory,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Filter by category',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: availableCategories.map((category) {
                            return DropdownMenuItem<String>(
                              value: category,
                              child: Text(category),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() {
                                selectedCategory = value;
                              });
                            }
                          },
                        ),

                        const SizedBox(height: 12),

                        // Income / Expense filter
                        DropdownButtonFormField<String>(
                          initialValue: selectedType,
                          decoration: InputDecoration(
                            labelText: 'Transaction type',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'All',
                              child: Text('All transactions'),
                            ),
                            DropdownMenuItem(
                              value: 'Income',
                              child: Text('Income'),
                            ),
                            DropdownMenuItem(
                              value: 'Expense',
                              child: Text('Expenses'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() {
                                selectedType = value;
                              });
                            }
                          },
                        ),

                        const SizedBox(height: 15),

                        // Transactions list
                        Expanded(
                          child: filteredTransactions.isEmpty
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  children: const [
                                    SizedBox(height: 80),
                                    Center(
                                      child: Text(
                                        'No transactions found',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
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

                                    final title =
                                        transaction['description']
                                                ?.toString()
                                                .isNotEmpty ==
                                            true
                                        ? transaction['description'].toString()
                                        : transaction['category_name']
                                                ?.toString() ??
                                            'Transaction';

                                    final category =
                                        transaction['category_name']
                                                ?.toString() ??
                                            'Uncategorized';

                                    return Card(
                                      color: Colors.white,
                                      elevation: 0,
                                      margin: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor:
                                              (isIncome
                                                      ? Colors.green
                                                      : Colors.orange)
                                                  .withValues(alpha: 0.12),
                                          child: Icon(
                                            isIncome
                                                ? Icons.trending_up
                                                : Icons.receipt_long,
                                            color: isIncome
                                                ? Colors.green
                                                : Colors.orange,
                                          ),
                                        ),
                                        title: Text(
                                          title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '$category • ${date == null ? '' : DateFormat('dd MMM yyyy').format(date)}',
                                        ),
                                        trailing: Text(
                                          '${isIncome ? '+' : '-'}${formatter.format(amount)}',
                                          style: TextStyle(
                                            color: isIncome
                                                ? Colors.green
                                                : Colors.red,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
