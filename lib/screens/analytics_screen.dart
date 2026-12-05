
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  List<dynamic> transactions = [];

  bool isLoading = true;
  String? errorMessage;
  String selectedPeriod = 'All Time';

  final List<String> periods = [
    'All Time',
    'This Month',
    'Last 7 Days',
  ];

  final List<Color> chartColors = [
    const Color(0xFF2563EB),
    const Color(0xFF16A34A),
    const Color(0xFFF59E0B),
    const Color(0xFFDC2626),
    const Color(0xFF9333EA),
    const Color(0xFF0891B2),
    const Color(0xFFEA580C),
    const Color(0xFF64748B),
  ];

  String money(double amount) {
    return NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    ).format(amount);
  }

  double amountOf(dynamic transaction) {
    return double.tryParse(
          transaction['amount'].toString(),
        ) ??
        0.0;
  }

  DateTime? dateOf(dynamic transaction) {
    return DateTime.tryParse(
      transaction['transaction_date'].toString(),
    );
  }

  @override
  void initState() {
    super.initState();
    loadAnalytics();
  }

  Future<void> loadAnalytics() async {
    try {
      final result = await ApiService.getTransactions();

      if (!mounted) return;

      setState(() {
        transactions = result;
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
    final now = DateTime.now();

    return transactions.where((transaction) {
      final date = dateOf(transaction);

      if (date == null) return false;

      if (selectedPeriod == 'This Month') {
        return date.year == now.year && date.month == now.month;
      }

      if (selectedPeriod == 'Last 7 Days') {
        final today = DateTime(now.year, now.month, now.day);
        final start = today.subtract(const Duration(days: 6));

        return !date.isBefore(start) &&
            !date.isAfter(today);
      }

      return true;
    }).toList();
  }

  double get totalIncome {
    return filteredTransactions
        .where((t) => t['transaction_type'] == 'income')
        .fold(0.0, (sum, t) => sum + amountOf(t));
  }

  double get totalExpenses {
    return filteredTransactions
        .where((t) => t['transaction_type'] == 'expense')
        .fold(0.0, (sum, t) => sum + amountOf(t));
  }

  double get netSavings => totalIncome - totalExpenses;

  double get savingsRate {
    if (totalIncome <= 0) return 0;
    return (netSavings / totalIncome) * 100;
  }

  double get averageDailyExpenses {
    final now = DateTime.now();
    final dates = filteredTransactions
        .where((t) => t['transaction_type'] == 'expense')
        .map(dateOf)
        .whereType<DateTime>()
        .toList();

    if (dates.isEmpty) return 0;

    int days;

    if (selectedPeriod == 'This Month') {
      days = now.day;
    } else if (selectedPeriod == 'Last 7 Days') {
      days = 7;
    } else {
      final firstDate = dates.reduce(
        (a, b) => a.isBefore(b) ? a : b,
      );

      days = now.difference(firstDate).inDays + 1;
    }

    return totalExpenses / math.max(days, 1);
  }

  Map<String, double> get categoryExpenses {
    final Map<String, double> result = {};

    for (final transaction in filteredTransactions) {
      if (transaction['transaction_type'] != 'expense') {
        continue;
      }

      final category =
          transaction['category_name']?.toString() ?? 'Other';

      result[category] =
          (result[category] ?? 0) + amountOf(transaction);
    }

    return result;
  }

  Map<String, double> get monthlyIncome {
    return _monthlyTotals('income');
  }

  Map<String, double> get monthlyExpenses {
    return _monthlyTotals('expense');
  }

  Map<String, double> _monthlyTotals(String type) {
    final result = <String, double>{};
    final now = DateTime.now();

    for (int i = 5; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      final key = DateFormat('MMM').format(date);
      result[key] = 0;
    }

    for (final transaction in transactions) {
      if (transaction['transaction_type'] != type) continue;

      final date = dateOf(transaction);
      if (date == null) continue;

      final key = DateFormat('MMM').format(date);
      final month = DateTime(date.year, date.month);

      final validMonths = List.generate(
        6,
        (i) => DateTime(now.year, now.month - i),
      );

      if (validMonths.contains(month)) {
        result[key] = (result[key] ?? 0) + amountOf(transaction);
      }
    }

    return result;
  }

  String get highestCategory {
    final entries = categoryExpenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (entries.isEmpty) return 'No expenses';

    return entries.first.key;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Analytics',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: isLoading ? null : loadAnalytics,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh analytics',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
              ? _errorView()
              : RefreshIndicator(
                  onRefresh: loadAnalytics,
                  child: _analyticsContent(),
                ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.red,
              size: 45,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load analytics',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              errorMessage!,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  isLoading = true;
                  errorMessage = null;
                });
                loadAnalytics();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _analyticsContent() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Financial Insights',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Track your financial performance and spending habits.',
            style: TextStyle(color: Colors.grey),
          ),

          const SizedBox(height: 22),

          DropdownButtonFormField<String>(
            initialValue: selectedPeriod,
            decoration: const InputDecoration(
              labelText: 'Analysis Period',
              prefixIcon: Icon(Icons.calendar_month),
              border: OutlineInputBorder(),
            ),
            items: periods.map((period) {
              return DropdownMenuItem(
                value: period,
                child: Text(period),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() => selectedPeriod = value);
              }
            },
          ),

          const SizedBox(height: 22),

          // Financial summary.
          const Text(
            'Financial Summary',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              _metricCard(
                'Total Income',
                money(totalIncome),
                Icons.trending_up,
                Colors.green,
              ),
              _metricCard(
                'Total Expenses',
                money(totalExpenses),
                Icons.trending_down,
                Colors.red,
              ),
              _metricCard(
                'Net Savings',
                money(netSavings),
                Icons.account_balance_wallet_outlined,
                Colors.blue,
              ),
              _metricCard(
                'Savings Rate',
                '${savingsRate.toStringAsFixed(1)}%',
                Icons.savings_outlined,
                Colors.purple,
              ),
            ],
          ),

          const SizedBox(height: 28),

          _sectionTitle(
            'Monthly Financial Trend',
            'Income and expenses over the last 6 months',
          ),
          const SizedBox(height: 15),
          _chartCard(_monthlyTrendChart()),

          const SizedBox(height: 28),

          _sectionTitle(
            'Income vs Expenses',
            'Monthly comparison',
          ),
          const SizedBox(height: 15),
          _chartCard(_monthlyBarChart()),

          const SizedBox(height: 28),

          _sectionTitle(
            'Expense Categories',
            'Where your money is going',
          ),
          const SizedBox(height: 15),
          _chartCard(_categoryDonutChart()),

          const SizedBox(height: 28),

          _sectionTitle(
            'Spending Insights',
            'Your selected period',
          ),
          const SizedBox(height: 15),

          _insightCard(
            'Average Daily Expenses',
            money(averageDailyExpenses),
            Icons.calendar_today_outlined,
            Colors.orange,
          ),
          const SizedBox(height: 10),
          _insightCard(
            'Highest Spending Category',
            highestCategory,
            Icons.category_outlined,
            Colors.purple,
          ),
          const SizedBox(height: 10),
          _insightCard(
            'Total Transactions',
            filteredTransactions.length.toString(),
            Icons.receipt_long_outlined,
            Colors.blue,
          ),

          const SizedBox(height: 24),
          Center(
            child: Text(
              '${filteredTransactions.length} transactions analyzed',
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  Widget _metricCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chartCard(Widget chart) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: chart,
    );
  }

  Widget _legend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  // Monthly income and expense line chart.
  Widget _monthlyTrendChart() {
    final income = monthlyIncome;
    final expenses = monthlyExpenses;
    final months = income.keys.toList();

    final incomeValues = income.values.toList();
    final expenseValues = expenses.values.toList();

    final maximum = [
      ...incomeValues,
      ...expenseValues,
    ].fold(0.0, (a, b) => math.max(a, b));

    return Column(
      children: [
        Row(
          children: [
            _legend(Colors.blue, 'Income'),
            const SizedBox(width: 18),
            _legend(Colors.red, 'Expenses'),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 230,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: maximum > 0 ? maximum * 1.25 : 100,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
              ),
              borderData: FlBorderData(show: false),
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (spots) {
                    return spots.map((spot) {
                      return LineTooltipItem(
                        money(spot.y),
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    getTitlesWidget: (value, meta) {
                      return Text(
                        NumberFormat.compact().format(value),
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();

                      if (index < 0 || index >= months.length) {
                        return const SizedBox.shrink();
                      }

                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          months[index],
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineBarsData: [
                _lineData(incomeValues, Colors.blue),
                _lineData(expenseValues, Colors.red),
              ],
            ),
          ),
        ),
      ],
    );
  }

  LineChartBarData _lineData(
    List<double> values,
    Color color,
  ) {
    return LineChartBarData(
      spots: List.generate(
        values.length,
        (index) => FlSpot(index.toDouble(), values[index]),
      ),
      isCurved: true,
      color: color,
      barWidth: 3,
      dotData: const FlDotData(show: true),
      belowBarData: BarAreaData(
        show: true,
        color: color.withValues(alpha: 0.10),
      ),
    );
  }

  // Monthly grouped bar chart.
  Widget _monthlyBarChart() {
    final income = monthlyIncome;
    final expenses = monthlyExpenses;
    final months = income.keys.toList();

    final maximum = [
      ...income.values,
      ...expenses.values,
    ].fold(0.0, (a, b) => math.max(a, b));

    return Column(
      children: [
        Row(
          children: [
            _legend(Colors.green, 'Income'),
            const SizedBox(width: 18),
            _legend(Colors.orange, 'Expenses'),
          ],
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 230,
          child: BarChart(
            BarChartData(
              maxY: maximum > 0 ? maximum * 1.25 : 100,
              minY: 0,
              alignment: BarChartAlignment.spaceAround,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(enabled: true),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    getTitlesWidget: (value, meta) {
                      return Text(
                        NumberFormat.compact().format(value),
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();

                      if (index < 0 || index >= months.length) {
                        return const SizedBox.shrink();
                      }

                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          months[index],
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: List.generate(months.length, (index) {
                return BarChartGroupData(
                  x: index,
                  barsSpace: 4,
                  barRods: [
                    BarChartRodData(
                      toY: income.values.elementAt(index),
                      color: Colors.green,
                      width: 9,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    BarChartRodData(
                      toY: expenses.values.elementAt(index),
                      color: Colors.orange,
                      width: 9,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  // Expense category donut chart.
  Widget _categoryDonutChart() {
    final entries = categoryExpenses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(25),
        child: Column(
          children: [
            Icon(
              Icons.pie_chart_outline,
              size: 50,
              color: Colors.grey,
            ),
            SizedBox(height: 12),
            Text(
              'No expense data available for this period.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 230,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 48,
              sectionsSpace: 3,
              sections: List.generate(entries.length, (index) {
                final entry = entries[index];
                final percentage =
                    totalExpenses > 0
                        ? entry.value / totalExpenses * 100
                        : 0.0;

                return PieChartSectionData(
                  value: entry.value,
                  color: chartColors[index % chartColors.length],
                  radius: 65,
                  title: '${percentage.round()}%',
                  titleStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 18),
        ...List.generate(entries.length, (index) {
          final entry = entries[index];

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: chartColors[index % chartColors.length],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.key,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                Text(
                  money(entry.value),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _insightCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 13,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
