
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'add_expense_screen.dart';
import 'my_account_screen.dart';
import '../services/api_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<dynamic> transactions = [];
  List<dynamic> categories = [];

  double openingBalance = 0.0;

  bool isLoading = true;
  String? errorMessage;

  String? profilePhotoUrl;

  String money(double amount) {
    return NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 2,
    ).format(amount);
  }

  double get totalIncome {
    return transactions
        .where((t) => t['transaction_type'] == 'income')
        .fold(
          0.0,
          (sum, t) =>
              sum + (double.tryParse(t['amount'].toString()) ?? 0.0),
        );
  }

  double get totalExpenses {
    return transactions
        .where((t) => t['transaction_type'] == 'expense')
        .fold(
          0.0,
          (sum, t) =>
              sum + (double.tryParse(t['amount'].toString()) ?? 0.0),
        );
  }

  // Opening balance + income - expenses.
  double get totalBalance =>
      openingBalance + totalIncome - totalExpenses;

  @override
  void initState() {
    super.initState();
    loadDashboard();
    loadProfilePhoto();
  }

  // LOAD PROFILE PHOTO FROM DJANGO
  Future<void> loadProfilePhoto() async {
    try {
      final result = await ApiService.getProfile();

      if (!mounted || result['success'] != true) return;

      final user = result['user'];

      setState(() {
        profilePhotoUrl = user['profile_photo'];
      });
    } catch (e) {
      debugPrint('Profile photo loading failed: $e');
    }
  }

  // LOAD DASHBOARD DATA
  Future<void> loadDashboard() async {
    try {
      final results = await Future.wait<dynamic>([
        ApiService.getTransactions(),
        ApiService.getCategories(),
        ApiService.getFinancialSettings(),
      ]);

      if (!mounted) return;

      final financialSettings = results[2] as Map<String, dynamic>;

      setState(() {
        transactions = results[0] as List<dynamic>;
        categories = results[1] as List<dynamic>;

        openingBalance = double.tryParse(
              financialSettings['opening_balance'].toString(),
            ) ??
            0.0;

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

  // OPEN ADD INCOME OR EXPENSE SCREEN
  Future<void> openAddTransaction(String transactionType) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddExpenseScreen(
          transactionType: transactionType,
        ),
      ),
    );

    if (result == null || !mounted) return;

    try {
      final categoryName = result['category'] as String;

      final selectedCategory = categories.firstWhere(
        (category) =>
            category['name'].toString().toLowerCase() ==
                categoryName.toLowerCase() &&
            category['category_type'] == transactionType,
        orElse: () => throw Exception(
          'Category "$categoryName" was not found. '
          'Please check your available categories.',
        ),
      );

      await ApiService.createTransaction(
        transactionType: transactionType,
        categoryId: selectedCategory['id'] as int,
        amount: (result['amount'] as num).toDouble(),
        description: result['title'] as String,
        transactionDate: result['date'] as String,
      );

      await loadDashboard();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${transactionType == 'income' ? 'Income' : 'Expense'} added successfully!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  // OPEN MY ACCOUNT
  Future<void> openMyAccount() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const MyAccountScreen(),
      ),
    );

    // Refresh profile photo after returning.
    if (mounted) {
      loadProfilePhoto();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Expense Tracker',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFFF5F7FB),

        // PROFILE PHOTO - TOP RIGHT CORNER
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: IconButton(
              tooltip: 'My Account',
              onPressed: openMyAccount,
              icon: CircleAvatar(
                radius: 20,
                backgroundColor: Colors.blue.shade100,
                backgroundImage:
                    profilePhotoUrl != null &&
                            profilePhotoUrl!.isNotEmpty
                        ? NetworkImage(profilePhotoUrl!)
                        : null,
                child: profilePhotoUrl == null ||
                        profilePhotoUrl!.isEmpty
                    ? const Icon(
                        Icons.person,
                        color: Colors.blue,
                      )
                    : null,
              ),
            ),
          ),
        ],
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
                          onPressed: loadDashboard,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: loadDashboard,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Welcome back!',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Your Financial Overview',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // TOTAL BALANCE CARD
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Balance',
                                style: TextStyle(
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                money(totalBalance),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Divider(
                                color: Colors.white30,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Opening Balance',
                                style: TextStyle(
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                money(openingBalance),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Opening balance + income - expenses',
                                style: TextStyle(
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // INCOME AND EXPENSES
                        Row(
                          children: [
                            Expanded(
                              child: _summaryCard(
                                'Income',
                                money(totalIncome),
                                Icons.trending_up,
                                Colors.green,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _summaryCard(
                                'Expenses',
                                money(totalExpenses),
                                Icons.trending_down,
                                Colors.red,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 28),

                        const Text(
                          'Recent Transactions',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),

                        if (transactions.isEmpty)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(25),
                              child: Text(
                                'No transactions yet.\nAdd your first expense!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          )
                        else
                          ...transactions.take(5).map((transaction) {
                            final isIncome =
                                transaction['transaction_type'] == 'income';

                            final amount = double.tryParse(
                                  transaction['amount'].toString(),
                                ) ??
                                0.0;

                            final date = DateTime.tryParse(
                              transaction['transaction_date'].toString(),
                            );

                            final title =
                                transaction['description']?.toString() ??
                                    transaction['category_name']?.toString() ??
                                    'Transaction';

                            return _transactionTile(
                              title,
                              date == null
                                  ? ''
                                  : DateFormat('dd MMM yyyy').format(date),
                              '${isIncome ? '+' : '-'}${money(amount)}',
                              isIncome
                                  ? Icons.trending_up
                                  : Icons.receipt_long,
                              isIncome ? Colors.green : Colors.orange,
                              isIncome ? Colors.green : Colors.red,
                            );
                          }),
                      ],
                    ),
                  ),
                ),

      // ADD INCOME AND EXPENSE BUTTONS
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'add_income',
            onPressed: isLoading || errorMessage != null
                ? null
                : () => openAddTransaction('income'),
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Add Income'),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'add_expense',
            onPressed: isLoading || errorMessage != null
                ? null
                : () => openAddTransaction('expense'),
            icon: const Icon(Icons.add),
            label: const Text('Add Expense'),
          ),
        ],
      ),
    );
  }

  // SUMMARY CARD
  Widget _summaryCard(
    String title,
    String amount,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 19,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // TRANSACTION TILE
  Widget _transactionTile(
    String title,
    String date,
    String amount,
    IconData icon,
    Color iconColor,
    Color amountColor,
  ) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: iconColor.withValues(alpha: 0.12),
          child: Icon(icon, color: iconColor),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(date),
        trailing: Text(
          amount,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: amountColor,
          ),
        ),
      ),
    );
  }
}