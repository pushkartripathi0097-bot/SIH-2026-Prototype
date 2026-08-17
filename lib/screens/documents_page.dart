import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/document_service.dart';

class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key, required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My documents')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: DocumentService.instance.studentDocuments(userId),
          builder: (context, snapshot) {
            final uploaded = <String, Map<String, dynamic>>{
              for (final document in snapshot.data?.docs ?? [])
                document.data()['type'] as String: document.data(),
            };
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                    'Upload PDF, JPG or PNG files. Your documents are visible only to you and verified admins.',
                    style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 18),
                ...DocumentService.requiredTypes.map((type) => _DocumentTile(
                      type: type,
                      data: uploaded[type],
                      onUpload: () async {
                        try {
                          await DocumentService.instance.chooseAndUpload(
                              userId: userId, documentType: type);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Document uploaded for verification.')));
                          }
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Upload failed. Please try a smaller file.')));
                          }
                        }
                      },
                    )),
              ],
            );
          },
        ),
      );
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile(
      {required this.type, required this.data, required this.onUpload});
  final String type;
  final Map<String, dynamic>? data;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final status = data?['status'] as String?;
    final color = switch (status) {
      'approved' => Colors.green,
      'rejected' => Colors.red,
      'pending' => Colors.orange,
      _ => Colors.grey
    };
    return Card(
        child: ListTile(
      leading: Icon(
          data == null
              ? Icons.upload_file_outlined
              : Icons.description_outlined,
          color: color),
      title: Text(type, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(data == null
          ? 'Not uploaded'
          : '${data!['fileName']} • ${status ?? 'pending'}${data!['reviewNote'] == null ? '' : '\n${data!['reviewNote']}'}'),
      isThreeLine: data?['reviewNote'] != null,
      trailing: OutlinedButton(
          onPressed: onUpload,
          child: Text(data == null ? 'Upload' : 'Replace')),
    ));
  }
}
