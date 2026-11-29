import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class CashierStandbyPage extends StatelessWidget {
  const CashierStandbyPage({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FaIcon(FontAwesomeIcons.cashRegister, size: 48),
          const SizedBox(height: 16),
          Text('Rest / Standby', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Kasir siap. Aktifkan shift untuk melanjutkan.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
