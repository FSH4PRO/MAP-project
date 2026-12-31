import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:final_project/database/database_helper.dart';
import 'package:final_project/database/db_platform.dart';
import 'demo_data_seeder.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initDatabaseFactory();
  final database = DatabaseHelper.instance;

  try {
    const resetOnly = bool.fromEnvironment('RESET_DEMO');
    final seeder = DemoDataSeeder(database);
    final result = resetOnly
        ? await seeder.resetDemoData()
        : await seeder.seed();
    stdout.writeln(
      '${resetOnly ? 'Removed demo data' : 'Seeded demo data'}: $result',
    );
    await database.close();
    exit(0);
  } catch (error) {
    stderr.writeln('Demo data operation failed: $error');
    await database.close();
    exit(1);
  }
}
