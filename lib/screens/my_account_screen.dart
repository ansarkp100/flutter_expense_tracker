
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';

class MyAccountScreen extends StatefulWidget {
  const MyAccountScreen({super.key});

  @override
  State<MyAccountScreen> createState() => _MyAccountScreenState();
}

class _MyAccountScreenState extends State<MyAccountScreen> {
  bool _isLoading = true;
  bool _isUploadingPhoto = false;
  bool _isSavingProfile = false;
  bool _isChangingPassword = false;

  String _name = '';
  String _email = '';
  String? _photoUrl;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final result = await ApiService.getProfile();

      if (!mounted) return;

      if (result['success'] == true) {
        final user = result['user'];

        setState(() {
          _name = user['name'] ?? '';
          _email = user['email'] ?? '';
          _photoUrl = user['profile_photo'];
          _isLoading = false;
        });
      } else {
        throw Exception(result['message'] ?? 'Unable to load profile.');
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);
      _showMessage('Unable to load profile: $e', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _editProfile() async {
    final nameController = TextEditingController(text: _name);
    final emailController = TextEditingController(text: _email);

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit Account Details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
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
              onPressed: () {
                final name = nameController.text.trim();
                final email = emailController.text.trim();

                if (name.isEmpty || email.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Name and email are required.'),
                    ),
                  );
                  return;
                }

                if (!email.contains('@') || !email.contains('.')) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Enter a valid email address.'),
                    ),
                  );
                  return;
                }

                Navigator.pop(dialogContext, {
                  'name': name,
                  'email': email,
                });
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    nameController.dispose();
    emailController.dispose();

    if (result == null || !mounted) return;

    setState(() => _isSavingProfile = true);

    try {
      final response = await ApiService.updateProfile(
        name: result['name'],
        email: result['email'],
      );

      if (!mounted) return;

      final user = response['user'];

      setState(() {
        _name = user['name'] ?? result['name']!;
        _email = user['email'] ?? result['email']!;
        _isSavingProfile = false;
      });

      _showMessage('Account details updated successfully.');
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSavingProfile = false);
      _showMessage('Profile update failed: $e', isError: true);
    }
  }

  Future<void> _pickProfilePhoto() async {
    try {
      final picker = ImagePicker();

      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1000,
        maxHeight: 1000,
      );

      if (image == null || !mounted) return;

      setState(() => _isUploadingPhoto = true);

      final response = await ApiService.uploadProfilePhoto(image);

      if (!mounted) return;

      setState(() {
        _photoUrl = response['profile_photo'];
        _isUploadingPhoto = false;
      });

      _showMessage('Profile photo updated successfully.');
    } catch (e) {
      if (!mounted) return;

      setState(() => _isUploadingPhoto = false);
      _showMessage('Photo upload failed: $e', isError: true);
    }
  }

  Future<void> _removeProfilePhoto() async {
    if (_photoUrl == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove Profile Photo'),
        content: const Text(
          'Are you sure you want to remove your profile photo?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await ApiService.deleteProfilePhoto();

      if (!mounted) return;

      setState(() => _photoUrl = null);
      _showMessage('Profile photo removed.');
    } catch (e) {
      _showMessage('Unable to remove photo: $e', isError: true);
    }
  }

  Future<void> _changePassword() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Change Password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Current Password',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Password',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm New Password',
                    border: OutlineInputBorder(),
                  ),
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
              onPressed: () {
                final current = currentController.text;
                final password = newController.text;
                final confirm = confirmController.text;

                if (current.isEmpty ||
                    password.isEmpty ||
                    confirm.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Complete all password fields.'),
                    ),
                  );
                  return;
                }

                if (password != confirm) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('New passwords do not match.'),
                    ),
                  );
                  return;
                }

                if (password.length < 8) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'New password must contain at least 8 characters.',
                      ),
                    ),
                  );
                  return;
                }

                Navigator.pop(dialogContext, {
                  'current': current,
                  'password': password,
                  'confirm': confirm,
                });
              },
              child: const Text('Update Password'),
            ),
          ],
        );
      },
    );

    currentController.dispose();
    newController.dispose();
    confirmController.dispose();

    if (result == null || !mounted) return;

    setState(() => _isChangingPassword = true);

    try {
      await ApiService.changePassword(
        currentPassword: result['current']!,
        newPassword: result['password']!,
        confirmPassword: result['confirm']!,
      );

      if (!mounted) return;

      setState(() => _isChangingPassword = false);

      _showMessage('Password changed. Please log in again.');

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login',
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isChangingPassword = false);
      _showMessage('Password change failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Account',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadProfile,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 55,
                          backgroundImage: _photoUrl != null
                              ? NetworkImage(_photoUrl!)
                              : null,
                          child: _photoUrl == null
                              ? const Icon(Icons.person, size: 55)
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _name.isEmpty ? 'Your Account' : _name,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _email,
                          style: const TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 15),
                        if (_isUploadingPhoto)
                          const CircularProgressIndicator()
                        else
                          Wrap(
                            spacing: 10,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _pickProfilePhoto,
                                icon: const Icon(Icons.photo_camera),
                                label: const Text('Change Photo'),
                              ),
                              if (_photoUrl != null)
                                TextButton.icon(
                                  onPressed: _removeProfilePhoto,
                                  icon: const Icon(Icons.delete_outline),
                                  label: const Text('Remove'),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),

                  const Text(
                    'Account Information',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.person_outline),
                          title: const Text('Full Name'),
                          subtitle: Text(_name),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.email_outlined),
                          title: const Text('Email Address'),
                          subtitle: Text(_email),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: const Text('Edit Account Details'),
                          subtitle: const Text('Update your name and email'),
                          trailing: _isSavingProfile
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.arrow_forward_ios, size: 16),
                          onTap: _isSavingProfile ? null : _editProfile,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  const Text(
                    'Security',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: const Text('Change Password'),
                      subtitle: const Text(
                        'Update your account password',
                      ),
                      trailing: _isChangingPassword
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.arrow_forward_ios, size: 16),
                      onTap: _isChangingPassword ? null : _changePassword,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
