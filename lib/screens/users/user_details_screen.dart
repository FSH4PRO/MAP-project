import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../config/app_routes.dart';
import '../../models/user.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_strings.dart';
import '../../utils/constants.dart';

/// Read-only data of one user. Route argument = the user's id.
class UserDetailsScreen extends StatelessWidget {
  const UserDetailsScreen({super.key});

  /// SQLite CURRENT_TIMESTAMP is UTC; show it in local time.
  String _formatDate(String? raw) {
    final date = raw == null ? null : DateTime.tryParse('${raw}Z');
    if (date == null) return '-';
    return DateFormat('yyyy-MM-dd HH:mm').format(date.toLocal());
  }

  Widget _row(IconData icon, String label, String value) =>
      ListTile(leading: Icon(icon), title: Text(label), subtitle: Text(value));

  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)?.settings.arguments as int?;
    // Look the user up on every rebuild so edits show immediately.
    User? user;
    for (final u in context.watch<UserProvider>().users) {
      if (u.id == id) user = u;
    }
    final current = user;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.userDetails),
        actions: [
          if (current != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: AppStrings.editUser,
              onPressed: () => Navigator.of(
                context,
              ).pushNamed(AppRoutes.addUser, arguments: current),
            ),
        ],
      ),
      body: current == null
          ? const Center(child: Text(AppStrings.noData))
          : ListView(
              padding: const EdgeInsets.all(AppConstants.pagePadding),
              children: [
                _row(
                  Icons.badge_outlined,
                  AppStrings.fullName,
                  current.fullName,
                ),
                _row(
                  Icons.person_outline,
                  AppStrings.username,
                  current.username,
                ),
                _row(
                  Icons.email_outlined,
                  AppStrings.emailLabel,
                  current.email ?? '-',
                ),
                _row(Icons.security, AppStrings.role, current.role.arabicLabel),
                _row(
                  Icons.toggle_on_outlined,
                  AppStrings.status,
                  current.isActive ? AppStrings.active : AppStrings.inactive,
                ),
                _row(
                  Icons.calendar_today_outlined,
                  AppStrings.createdAt,
                  _formatDate(current.createdAt),
                ),
              ],
            ),
    );
  }
}
