import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/app_contact.dart';

Future<void> openCustomerService(BuildContext context, String message) async {
  final number = AppContact.customerServiceWhatsApp;
  if (!RegExp(r'^628[0-9]{7,12}$').hasMatch(number)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nomor CS belum dikonfigurasi.')),
    );
    return;
  }
  final uri = Uri.parse(
    'https://wa.me/$number?text=${Uri.encodeComponent(message)}',
  );
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {
    // Show a useful failure message below.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('WhatsApp tidak dapat dibuka. Coba lagi.')),
    );
  }
}

class CustomerServiceBanner extends StatelessWidget {
  final String message;
  const CustomerServiceBanner({super.key, required this.message});
  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFE2EFDE),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(
                Icons.headset_mic_outlined,
                color: Color(0xFF315E3B),
                size: 36,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Butuh Bantuan?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Hubungi Customer Service Pojok Kantin untuk bantuan pengelolaan kantinmu.',
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF247D43),
              foregroundColor: Colors.white,
            ),
            onPressed: () => openCustomerService(context, message),
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Hubungi Customer Service'),
          ),
        ],
      ),
    ),
  );
}
