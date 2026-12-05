
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import 'transaction_management_screen.dart';
import 'my_account_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoggingOut = false;
  bool _isLoadingBalance = true;
  bool _isSavingBalance = false;

  double _openingBalance = 0.0;

  @override
  void initState() {
    super.initState();
    _loadFinancialSettings();
  }

  Future<void> _loadFinancialSettings() async {
    try {
      final settings = await ApiService.getFinancialSettings();

      if (!mounted) return;

      setState(() {
        _openingBalance = double.tryParse(
              settings['opening_balance'].toString(),
            ) ??
            0.0;

        _isLoadingBalance = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingBalance = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load opening balance: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  
Future<void> _editOpeningBalance() async {
  final controller = TextEditingController(
    text: _openingBalance.toStringAsFixed(2),
  );

  String? validationError;

  final newBalance = await showDialog<double>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Update Opening Balance'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Opening Balance',
                    prefixText: '₹ ',
                    border: const OutlineInputBorder(),
                    errorText: validationError,
                  ),
                  onChanged: (_) {
                    if (validationError != null) {
                      setDialogState(() {
                        validationError = null;
                      });
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  final amount = double.tryParse(
                    controller.text.trim(),
                  );

                  if (amount == null || !amount.isFinite) {
                    setDialogState(() {
                      validationError = 'Enter a valid amount.';
                    });
                    return;
                  }

                  if (amount < 0) {
                    setDialogState(() {
                      validationError = 'Balance cannot be negative.';
                    });
                    return;
                  }

                  Navigator.pop(dialogContext, amount);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      );
    },
  );

  controller.dispose();

  if (newBalance == null || !mounted) return;

  setState(() => _isSavingBalance = true);

  try {
    await ApiService.updateOpeningBalance(newBalance);

    if (!mounted) return;

    setState(() {
      _openingBalance = newBalance;
      _isSavingBalance = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Opening balance updated successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  } catch (e) {
    if (!mounted) return;

    setState(() => _isSavingBalance = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Failed to update balance: $e'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text(
          'Are you sure you want to logout?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoggingOut = true);

    final result = await ApiService.logout();

    if (!mounted) return;

    setState(() => _isLoggingOut = false);

    if (result['success'] == true) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login',
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message'] ?? 'Unable to logout. Try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const CircleAvatar(
            radius: 40,
            child: Icon(
              Icons.person,
              size: 45,
            ),
          ),

          const SizedBox(height: 15),

          const Center(
            child: Text(
              'Account Settings',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(height: 30),

          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.person_outline),
              ),
              title: const Text('My Account'),
              subtitle: const Text(
                'Edit profile, upload photo and change password',
              ),
              trailing: const Icon(
                Icons.arrow_forward_ios,
                size: 16,
              ),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const MyAccountScreen(),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),


          // Opening balance management.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        color: Colors.blue,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Opening Balance',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 15),

                  if (_isLoadingBalance)
                    const Center(
                      child: CircularProgressIndicator(),
                    )
                  else
                    Text(
                      '₹${_openingBalance.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                  const SizedBox(height: 8),

                  const Text(
                    'Your starting balance used to calculate your total balance.',
                    style: TextStyle(color: Colors.grey),
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isLoadingBalance ||
                              _isSavingBalance
                          ? null
                          : _editOpeningBalance,
                      icon: _isSavingBalance
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.edit),
                      label: Text(
                        _isSavingBalance
                            ? 'Saving...'
                            : 'Edit Opening Balance',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          
      Card(
        child: ListTile(
          leading: const Icon(
            Icons.currency_exchange,
            color: Colors.green,
          ),
          title: const Text('Manage Income & Expenses'),
          subtitle: const Text(
            'View, edit and delete income and expense records',
          ),
          trailing: const Icon(
            Icons.arrow_forward_ios,
            size: 16,
          ),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    const TransactionManagementScreen(),
              ),
            );
          },
        ),
      ),

      const SizedBox(height: 12),


          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Appearance'),
              subtitle: const Text(
                'Dark and light themes coming soon',
              ),
            ),
          ),

          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('About Expense Tracker'),
              subtitle: const Text('Version 1.0.0'),
            ),
          ),

          const SizedBox(height: 30),

          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isLoggingOut ? null : _logout,
              icon: _isLoggingOut
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.logout),
              label: Text(
                _isLoggingOut ? 'Logging out...' : 'Logout',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}