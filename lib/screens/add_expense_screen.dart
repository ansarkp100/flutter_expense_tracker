
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

class AddExpenseScreen extends StatefulWidget {
  final String transactionType;

  const AddExpenseScreen({
    super.key,
    this.transactionType = 'expense',
  });

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();

  late String category;
  DateTime selectedDate = DateTime.now();

  bool get isIncome => widget.transactionType == 'income';

  List<String> get categories {
    if (isIncome) {
      return [
        'Salary',
        'Freelance',
        'Investment',
        'Other',
      ];
    }

    return [
      'Food',
      'Transport',
      'Shopping',
      'Bills',
      'Health',
      'Education',
      'Entertainment',
      'Other',
    ];
  }
  @override
  void initState() {
    super.initState();
    category = categories.first;
  }

  Future<void> pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (date != null) {
      setState(() {
        selectedDate = date;
      });
    }
  }

  void saveTransaction() {
    if (!_formKey.currentState!.validate()) return;

    final transaction = {
      'title': _titleController.text.trim(),
      'amount': double.parse(_amountController.text.trim()),
      'category': category,
      'transaction_type': widget.transactionType,
      'date': DateFormat('yyyy-MM-dd').format(selectedDate),
    };

    Navigator.pop(context, transaction);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = isIncome ? 'Add Income' : 'Add Expense';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$title Details',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 25),

              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: isIncome ? 'Income Title' : 'Expense Title',
                  hintText: isIncome
                      ? 'e.g. Monthly Salary'
                      : 'e.g. Grocery Shopping',
                  prefixIcon: const Icon(Icons.edit),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a title';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 20),

              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  prefixText: '₹ ',
                  prefixIcon: Icon(Icons.currency_rupee),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final amount = double.tryParse(value?.trim() ?? '');

                  if (amount == null ||
                      !amount.isFinite ||
                      amount <= 0) {
                    return 'Enter a valid amount greater than zero';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 20),

              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category),
                  border: OutlineInputBorder(),
                ),
                items: categories.map((item) {
                  return DropdownMenuItem<String>(
                    value: item,
                    child: Text(item),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      category = value;
                    });
                  }
                },
              ),

              const SizedBox(height: 20),

              InkWell(
                onTap: pickDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: isIncome ? 'Income Date' : 'Expense Date',
                    prefixIcon: const Icon(Icons.calendar_month),
                    border: const OutlineInputBorder(),
                  ),
                  child: Text(
                    DateFormat('dd MMM yyyy').format(selectedDate),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: saveTransaction,
                  icon: const Icon(Icons.save),
                  label: Text(
                    isIncome ? 'Save Income' : 'Save Expense',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isIncome ? Colors.green : null,
                    foregroundColor:
                        isIncome ? Colors.white : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
