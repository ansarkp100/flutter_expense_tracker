
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class ApiService {
  // Django backend URL
  // Windows desktop: 127.0.0.1
  // Android emulator: 10.0.2.2
  static const String baseUrl = 'http://127.0.0.1:8000/api/';

  static const FlutterSecureStorage _storage =
      FlutterSecureStorage();

  static const String _accessKey = 'access_token';
  static const String _refreshKey = 'refresh_token';

  // Common headers
  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  // Error message handler
  static String _getErrorMessage(dynamic data) {
    if (data is Map) {
      if (data['error'] != null) {
        return data['error'].toString();
      }

      if (data['detail'] != null) {
        return data['detail'].toString();
      }

      return data.entries.map((entry) {
        final value = entry.value;

        if (value is List) {
          return value.join(', ');
        }

        return '${entry.key}: $value';
      }).join('\n');
    }

    return data.toString();
  }

  // USER REGISTRATION
  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirm,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('${baseUrl}register/'),
        headers: _headers,
        body: jsonEncode({
          'name': name,
          'email': email,
          'password': password,
          'password_confirm': passwordConfirm,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 201) {
        return {
          'success': true,
          'message': data['message'],
          'user': data['user'],
        };
      }

      return {
        'success': false,
        'message': _getErrorMessage(data),
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection failed: $e',
      };
    }
  }

  // USER LOGIN
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('${baseUrl}login/'),
        headers: _headers,
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        await _storage.write(
          key: _accessKey,
          value: data['access'],
        );

        await _storage.write(
          key: _refreshKey,
          value: data['refresh'],
        );

        return {
          'success': true,
          'message': data['message'],
          'user': data['user'],
        };
      }

      return {
        'success': false,
        'message': _getErrorMessage(data),
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection failed: $e',
      };
    }
  }

  // GET ACCESS TOKEN
  static Future<String?> getAccessToken() async {
    return await _storage.read(key: _accessKey);
  }

  // GET REFRESH TOKEN
  static Future<String?> getRefreshToken() async {
    return await _storage.read(key: _refreshKey);
  }

  // CHECK LOGIN STATUS
  static Future<bool> isLoggedIn() async {
    final token = await getAccessToken();
    final refresh = await getRefreshToken();

    return token != null && refresh != null;
  }

  // REFRESH ACCESS TOKEN
  static Future<bool> refreshAccessToken() async {
    try {
      final refresh = await getRefreshToken();

      if (refresh == null) {
        return false;
      }

      final response = await http.post(
        Uri.parse('${baseUrl}token/refresh/'),
        headers: _headers,
        body: jsonEncode({
          'refresh': refresh,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        await _storage.write(
          key: _accessKey,
          value: data['access'],
        );

        // SimpleJWT may rotate the refresh token.
        if (data['refresh'] != null) {
          await _storage.write(
            key: _refreshKey,
            value: data['refresh'],
          );
        }

        return true;
      }

      await clearTokens();
      return false;
    } catch (e) {
      return false;
    }
  }

  // GET AUTHENTICATED USER PROFILE
  static Future<Map<String, dynamic>> getProfile() async {
    try {
      String? access = await getAccessToken();

      if (access == null) {
        return {
          'success': false,
          'message': 'Please login first.',
        };
      }

      var response = await http.get(
        Uri.parse('${baseUrl}profile/'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $access',
        },
      );

      // Refresh token if access token expired.
      if (response.statusCode == 401) {
        final refreshed = await refreshAccessToken();

        if (!refreshed) {
          return {
            'success': false,
            'message': 'Session expired. Please login again.',
          };
        }

        access = await getAccessToken();

        response = await http.get(
          Uri.parse('${baseUrl}profile/'),
          headers: {
            ..._headers,
            'Authorization': 'Bearer $access',
          },
        );
      }

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'user': data,
        };
      }

      return {
        'success': false,
        'message': _getErrorMessage(data),
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection failed: $e',
      };
    }
  }

  // USER LOGOUT
  static Future<Map<String, dynamic>> logout() async {
    try {
      final access = await getAccessToken();
      final refresh = await getRefreshToken();

      if (access == null || refresh == null) {
        await clearTokens();

        return {
          'success': true,
          'message': 'Logged out successfully.',
        };
      }

      final response = await http.post(
        Uri.parse('${baseUrl}logout/'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $access',
        },
        body: jsonEncode({
          'refresh': refresh,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        await clearTokens();

        return {
          'success': true,
          'message': data['message'],
        };
      }

      return {
        'success': false,
        'message': _getErrorMessage(data),
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Logout connection failed: $e',
      };
    }
  }

  // CLEAR SAVED TOKENS
  static Future<void> clearTokens() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }


  
static Future<List<dynamic>> getCategories() async {
  var token = await getAccessToken();

  if (token == null) {
    throw Exception('Please log in again.');
  }

  var response = await http.get(
    Uri.parse('${baseUrl}categories/'),
    headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    },
  );

  if (response.statusCode == 401) {
    final refreshed = await refreshAccessToken();

    if (!refreshed) {
      throw Exception('Session expired. Please log in again.');
    }

    token = await getAccessToken();

    response = await http.get(
      Uri.parse('${baseUrl}categories/'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );
  }

  if (response.statusCode == 200) {
    return jsonDecode(response.body) as List<dynamic>;
  }

  throw Exception('Failed to load categories: ${response.body}');
}

static Future<List<dynamic>> getTransactions({
  String? type,
}) async {
  var token = await getAccessToken();

  if (token == null) {
    throw Exception('Please log in again.');
  }

  final uri = Uri.parse('${baseUrl}transactions/').replace(
    queryParameters: type == null ? null : {'type': type},
  );

  var response = await http.get(
    uri,
    headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    },
  );

  if (response.statusCode == 401) {
    final refreshed = await refreshAccessToken();

    if (!refreshed) {
      throw Exception('Session expired. Please log in again.');
    }

    token = await getAccessToken();

    response = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );
  }

  if (response.statusCode == 200) {
    return jsonDecode(response.body) as List<dynamic>;
  }

  throw Exception('Failed to load transactions: ${response.body}');
}


  static Future<Map<String, dynamic>> createTransaction({
    required String transactionType,
    required int categoryId,
    required double amount,
    required String description,
    required String transactionDate,
  }) async {
    final token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final response = await http.post(
      Uri.parse('${baseUrl}transactions/'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'transaction_type': transactionType,
        'category': categoryId,
        'amount': amount.toStringAsFixed(2),
        'description': description,
        'transaction_date': transactionDate,
      }),
    );

    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception('Failed to create transaction: ${response.body}');
  }


  static Future<Map<String, dynamic>> getFinancialSettings() async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    var response = await http.get(
      Uri.parse('${baseUrl}financial-settings/'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.get(
        Uri.parse('${baseUrl}financial-settings/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
    }

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception('Failed to load financial settings: ${response.body}');
  }

  static Future<bool> updateOpeningBalance(double amount) async {
    if (amount < 0) {
      throw Exception('Opening balance cannot be negative.');
    }

    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    var response = await http.put(
      Uri.parse('${baseUrl}financial-settings/'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'opening_balance': amount.toStringAsFixed(2),
      }),
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.put(
        Uri.parse('${baseUrl}financial-settings/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'opening_balance': amount.toStringAsFixed(2),
        }),
      );
    }

    if (response.statusCode == 200) {
      return true;
    }

    throw Exception('Failed to save opening balance: ${response.body}');
  }


  // UPDATE AN EXISTING INCOME OR EXPENSE
  static Future<Map<String, dynamic>> updateTransaction({
    required int transactionId,
    String? transactionType,
    int? categoryId,
    double? amount,
    String? description,
    String? transactionDate,
  }) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final Map<String, dynamic> body = {};

    if (transactionType != null) {
      body['transaction_type'] = transactionType;
    }

    if (categoryId != null) {
      body['category'] = categoryId;
    }

    if (amount != null) {
      if (amount <= 0) {
        throw Exception('Amount must be greater than zero.');
      }
      body['amount'] = amount.toStringAsFixed(2);
    }

    if (description != null) {
      body['description'] = description;
    }

    if (transactionDate != null) {
      body['transaction_date'] = transactionDate;
    }

    final uri = Uri.parse(
      '${baseUrl}transactions/$transactionId/',
    );

    var response = await http.patch(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.patch(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
    }

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(
      'Failed to update transaction: ${response.body}',
    );
  }

  // DELETE AN EXISTING INCOME OR EXPENSE
  static Future<bool> deleteTransaction(int transactionId) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse(
      '${baseUrl}transactions/$transactionId/',
    );

    var response = await http.delete(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.delete(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
    }

    if (response.statusCode == 204 ||
        response.statusCode == 200) {
      return true;
    }

    throw Exception(
      'Failed to delete transaction: ${response.body}',
    );
  }

  
  // UPDATE ACCOUNT NAME AND EMAIL
  static Future<Map<String, dynamic>> updateProfile({
    String? name,
    String? email,
  }) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final Map<String, dynamic> body = {};

    if (name != null) body['name'] = name;
    if (email != null) body['email'] = email;

    final uri = Uri.parse('${baseUrl}profile/');

    var response = await http.patch(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.patch(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
    }

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data as Map<String, dynamic>;
    }

    throw Exception('Profile update failed: ${_getErrorMessage(data)}');
  }


  // UPLOAD OR REPLACE PROFILE PHOTO
  
  // UPLOAD OR REPLACE PROFILE PHOTO
  static Future<Map<String, dynamic>> uploadProfilePhoto(
    XFile image,
  ) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse('${baseUrl}profile/photo/');

    Future<http.Response> sendUpload(String accessToken) async {
      final request = http.MultipartRequest('POST', uri);

      request.headers['Authorization'] = 'Bearer $accessToken';

      request.files.add(
        http.MultipartFile.fromBytes(
          'profile_photo',
          await image.readAsBytes(),
          filename: image.name,
        ),
      );

      final streamedResponse = await request.send();
      return http.Response.fromStream(streamedResponse);
    }

    var response = await sendUpload(token);

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      if (token == null) {
        throw Exception('Please log in again.');
      }

      response = await sendUpload(token);
    }

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data as Map<String, dynamic>;
    }

    throw Exception('Photo upload failed: ${_getErrorMessage(data)}');
  }

  // DELETE PROFILE PHOTO
  static Future<bool> deleteProfilePhoto() async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse('${baseUrl}profile/photo/');

    var response = await http.delete(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.delete(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
    }

    if (response.statusCode == 200) {
      return true;
    }

    throw Exception('Photo removal failed: ${response.body}');
  }


  // CHANGE ACCOUNT PASSWORD
  static Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse('${baseUrl}change-password/');

    var response = await http.post(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'current_password': currentPassword,
        'new_password': newPassword,
        'confirm_password': confirmPassword,
      }),
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.post(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'current_password': currentPassword,
          'new_password': newPassword,
          'confirm_password': confirmPassword,
        }),
      );
    }

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      await clearTokens();
      return true;
    }

    throw Exception('Password change failed: ${_getErrorMessage(data)}');
  }


  // ==========================================
  // BUDGET API METHODS
  // ==========================================

  // GET BUDGETS FOR A SELECTED MONTH
  static Future<List<dynamic>> getBudgets({
    required int month,
    required int year,
  }) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse('${baseUrl}budgets/').replace(
      queryParameters: {
        'month': month.toString(),
        'year': year.toString(),
      },
    );

    var response = await http.get(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.get(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
    }

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }

    throw Exception('Failed to load budgets: ${response.body}');
  }

  // CREATE A NEW BUDGET
  static Future<Map<String, dynamic>> createBudget({
    required int categoryId,
    required double amount,
    required int month,
    required int year,
  }) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    var response = await http.post(
      Uri.parse('${baseUrl}budgets/'),
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'category': categoryId,
        'amount': amount.toStringAsFixed(2),
        'month': month,
        'year': year,
      }),
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.post(
        Uri.parse('${baseUrl}budgets/'),
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'category': categoryId,
          'amount': amount.toStringAsFixed(2),
          'month': month,
          'year': year,
        }),
      );
    }

    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception('Failed to create budget: ${response.body}');
  }

  // UPDATE AN EXISTING BUDGET
  static Future<Map<String, dynamic>> updateBudget({
    required int budgetId,
    required double amount,
  }) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse('${baseUrl}budgets/$budgetId/');

    var response = await http.patch(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'amount': amount.toStringAsFixed(2),
      }),
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.patch(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'amount': amount.toStringAsFixed(2),
        }),
      );
    }

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception('Failed to update budget: ${response.body}');
  }

  // DELETE AN EXISTING BUDGET
  static Future<bool> deleteBudget(int budgetId) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse('${baseUrl}budgets/$budgetId/');

    var response = await http.delete(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.delete(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
    }

    if (response.statusCode == 204 || response.statusCode == 200) {
      return true;
    }

    throw Exception('Failed to delete budget: ${response.body}');
  }


  // ==========================================
  // RECURRING TRANSACTION API METHODS
  // ==========================================

  // GET ALL RECURRING TRANSACTIONS
  static Future<List<dynamic>> getRecurringTransactions() async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse('${baseUrl}recurring-transactions/');

    var response = await http.get(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.get(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
    }

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    }

    throw Exception(
      'Failed to load recurring transactions: ${response.body}',
    );
  }

  // CREATE RECURRING TRANSACTION
  static Future<Map<String, dynamic>> createRecurringTransaction({
    required String transactionType,
    required int categoryId,
    required double amount,
    required String description,
    required String frequency,
    required String startDate,
    String? endDate,
  }) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse('${baseUrl}recurring-transactions/');

    final body = {
      'transaction_type': transactionType,
      'category': categoryId,
      'amount': amount.toStringAsFixed(2),
      'description': description,
      'frequency': frequency,
      'start_date': startDate,
      'end_date': endDate,
    };

    var response = await http.post(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.post(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
    }

    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(
      'Failed to create recurring transaction: ${response.body}',
    );
  }

  // UPDATE RECURRING TRANSACTION
  static Future<Map<String, dynamic>> updateRecurringTransaction({
    required int recurringId,
    Map<String, dynamic>? updates,
  }) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    if (updates == null || updates.isEmpty) {
      throw Exception('Please provide at least one field to update.');
    }

    final uri = Uri.parse(
      '${baseUrl}recurring-transactions/$recurringId/',
    );

    var response = await http.patch(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(updates),
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.patch(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(updates),
      );
    }

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw Exception(
      'Failed to update recurring transaction: ${response.body}',
    );
  }

  // DELETE RECURRING TRANSACTION
  static Future<bool> deleteRecurringTransaction(int recurringId) async {
    String? token = await getAccessToken();

    if (token == null) {
      throw Exception('Please log in again.');
    }

    final uri = Uri.parse(
      '${baseUrl}recurring-transactions/$recurringId/',
    );

    var response = await http.delete(
      uri,
      headers: {
        ..._headers,
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please log in again.');
      }

      token = await getAccessToken();

      response = await http.delete(
        uri,
        headers: {
          ..._headers,
          'Authorization': 'Bearer $token',
        },
      );
    }

    if (response.statusCode == 204 || response.statusCode == 200) {
      return true;
    }

    throw Exception(
      'Failed to delete recurring transaction: ${response.body}',
    );
  }




}
