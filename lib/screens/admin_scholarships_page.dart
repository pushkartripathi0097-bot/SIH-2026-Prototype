import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/firestore_service.dart';

class AdminScholarshipsPage extends StatelessWidget {
  const AdminScholarshipsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Admin • Scholarships')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(context),
          icon: const Icon(Icons.add),
          label: const Text('Add scholarship'),
        ),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirestoreService.instance.allScholarships(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('Unable to load scholarships.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snapshot.data!.docs;
            if (items.isEmpty) {
              return const Center(
                  child: Text('No scholarships yet. Add your first scheme.'));
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final document = items[index];
                final data = document.data();
                final isActive = data['isActive'] == true;
                return Card(
                  child: ListTile(
                    title: Text(data['title'] as String? ?? 'Untitled scheme'),
                    subtitle: Text(
                        '${data['provider'] ?? 'Provider'} • Deadline: ${data['deadline'] ?? 'Not set'}'),
                    leading: Icon(isActive ? Icons.check_circle : Icons.cancel,
                        color: isActive ? Colors.green : Colors.grey),
                    onTap: () => _edit(context, id: document.id, data: data),
                    trailing: Switch(
                      value: isActive,
                      onChanged: (value) => FirestoreService.instance
                          .setScholarshipActive(document.id, value),
                    ),
                  ),
                );
              },
            );
          },
        ),
      );

  Future<void> _edit(BuildContext context,
      {String? id, Map<String, dynamic>? data}) async {
    final title = TextEditingController(text: data?['title'] as String? ?? '');
    final provider =
        TextEditingController(text: data?['provider'] as String? ?? '');
    final amount =
        TextEditingController(text: data?['amount'] as String? ?? '');
    final deadline =
        TextEditingController(text: data?['deadline'] as String? ?? '');
    final courses = TextEditingController(
        text: (data?['eligibleCourses'] as List? ?? []).join(', '));
    final states = TextEditingController(
        text: (data?['eligibleStates'] as List? ?? []).join(', '));
    final income =
        TextEditingController(text: data?['maxAnnualIncome']?.toString() ?? '');
    final marks =
        TextEditingController(text: data?['minimumMarks']?.toString() ?? '');
    var active = data?['isActive'] != false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
                title:
                    Text(id == null ? 'Add scholarship' : 'Edit scholarship'),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: title,
                      decoration: const InputDecoration(
                          labelText: 'Scholarship title')),
                  TextField(
                      controller: provider,
                      decoration: const InputDecoration(
                          labelText: 'Provider / organisation')),
                  TextField(
                      controller: amount,
                      decoration: const InputDecoration(
                          labelText: 'Support amount (example: ₹50,000/year)')),
                  TextField(
                      controller: deadline,
                      decoration: const InputDecoration(
                          labelText: 'Deadline (example: 30 Sep 2026)')),
                  TextField(
                      controller: courses,
                      decoration: const InputDecoration(
                          labelText: 'Eligible courses (comma separated)')),
                  TextField(
                      controller: states,
                      decoration: const InputDecoration(
                          labelText: 'Eligible states (comma separated)')),
                  TextField(
                      controller: income,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Maximum annual income')),
                  TextField(
                      controller: marks,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Minimum marks (%)')),
                  SwitchListTile(
                      value: active,
                      onChanged: (value) =>
                          setDialogState(() => active = value),
                      title: const Text('Visible to students')),
                ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () async {
                        if (title.text.trim().isEmpty) return;
                        await FirestoreService.instance
                            .saveScholarship(id: id, data: {
                          'title': title.text.trim(),
                          'provider': provider.text.trim(),
                          'amount': amount.text.trim(),
                          'deadline': deadline.text.trim(),
                          'eligibleCourses': _csv(courses.text),
                          'eligibleStates': _csv(states.text),
                          'maxAnnualIncome': int.tryParse(income.text.trim()),
                          'minimumMarks': double.tryParse(marks.text.trim()),
                          'isActive': active,
                        });
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                      },
                      child: const Text('Save')),
                ],
              )),
    );
    for (final controller in [
      title,
      provider,
      amount,
      deadline,
      courses,
      states,
      income,
      marks
    ]) {
      controller.dispose();
    }
  }

  static List<String> _csv(String value) => value
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();
}
