import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/document_service.dart';
import 'admin_scholarships_page.dart';

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Admin dashboard')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('ScholarSetu overview',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream:
                FirebaseFirestore.instance.collection('students').snapshots(),
            builder: (context, students) =>
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('applications')
                  .snapshots(),
              builder: (context, applications) {
                final totalApplications = applications.data?.docs.length ?? 0;
                final applied = applications.data?.docs
                        .where((item) => item.data()['status'] == 'applied')
                        .length ??
                    0;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  _StatCard(
                      label: 'Students',
                      value: '${students.data?.docs.length ?? 0}',
                      icon: Icons.people_outline),
                  _StatCard(
                      label: 'Applications',
                      value: '$totalApplications',
                      icon: Icons.assignment_outlined),
                  _StatCard(
                      label: 'Submitted',
                      value: '$applied',
                      icon: Icons.task_alt_outlined),
                ]);
              },
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AdminScholarshipsPage())),
              icon: const Icon(Icons.edit_note),
              label: const Text('Publish & manage scholarships')),
          const SizedBox(height: 28),
          const Text('Pending document verification',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: DocumentService.instance.pendingDocuments(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final documents = snapshot.data!.docs;
              if (documents.isEmpty) {
                return const Card(
                    child: ListTile(
                        title: Text('No documents awaiting verification.')));
              }
              return Column(
                  children: documents.map((document) {
                final data = document.data();
                return Card(
                    child: ListTile(
                  leading: const Icon(Icons.description_outlined,
                      color: Color(0xff075e54)),
                  title: Text(data['type'] as String? ?? 'Document'),
                  subtitle: Text(
                      'Student: ${data['studentId'] ?? 'Unknown'}\n${data['fileName'] ?? ''}'),
                  isThreeLine: true,
                  trailing: Wrap(spacing: 4, children: [
                    IconButton(
                        tooltip: 'Approve',
                        icon:
                            const Icon(Icons.check_circle, color: Colors.green),
                        onPressed: () => _review(context, data, 'approved')),
                    IconButton(
                        tooltip: 'Reject',
                        icon: const Icon(Icons.cancel, color: Colors.red),
                        onPressed: () => _review(context, data, 'rejected')),
                  ]),
                ));
              }).toList());
            },
          ),
        ]),
      );

  Future<void> _review(
      BuildContext context, Map<String, dynamic> data, String status) async {
    await DocumentService.instance.reviewDocument(
      studentId: data['studentId'] as String,
      documentType: data['type'] as String,
      status: status,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Document $status.')));
    }
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: 155,
      child: Card(
          child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: const Color(0xff075e54)),
                    const SizedBox(height: 10),
                    Text(value,
                        style: const TextStyle(
                            fontSize: 25, fontWeight: FontWeight.w800)),
                    Text(label, style: const TextStyle(color: Colors.black54))
                  ]))));
}
