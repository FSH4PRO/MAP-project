import 'package:final_project/widgets/app_text_field.dart';
import 'package:final_project/widgets/search_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shared text and search fields preserve Arabic and mixed text', (
    tester,
  ) async {
    final controller = TextEditingController();
    String? searched;
    final formKey = GlobalKey<FormState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Form(
              key: formKey,
              child: Column(
                children: [
                  AppTextField(
                    key: const ValueKey('general-text'),
                    label: 'الاسم والوصف',
                    controller: controller,
                    validator: (value) =>
                        value == null || value.trim().isEmpty ? 'مطلوب' : null,
                  ),
                  SearchField(onSearch: (value) => searched = value),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final generalField = find.byType(TextFormField);
    for (final sample in [
      'محمد أحمد',
      'Mohammad Ahmad',
      'محمد Ahmad',
      'تدريب الفريق الساعة 10',
    ]) {
      await tester.enterText(generalField, sample);
      expect(controller.text, sample);
      expect(formKey.currentState!.validate(), isTrue);
    }

    const searchText = 'كرة السلة Basketball';
    await tester.enterText(
      find.descendant(
        of: find.byType(SearchField),
        matching: find.byType(TextField),
      ),
      searchText,
    );
    await tester.pump(const Duration(milliseconds: 301));
    expect(searched, searchText);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
