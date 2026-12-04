import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/form_dialog.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/features/tables/application/guest_wifi_controller.dart';
import 'package:furaha_restaurant/features/tables/data/tables_repository.dart';
import 'package:furaha_restaurant/features/tables/domain/guest_wifi.dart';
import 'package:furaha_restaurant/features/tables/domain/qr_link_check.dart';
import 'package:material_ui/material_ui.dart';

/// Prévient l'admin, au-dessus des cartes, si les QR codes mènent à une
/// adresse que les téléphones des clients ne pourront pas ouvrir
/// (localhost, 127.0.0.1…). Rien ne s'affiche si tout va bien.
///
/// Avec [tableId], seule cette table est vérifiée.
class QrLinkNotice extends ConsumerWidget {
  const QrLinkNotice({super.key, this.tableId});

  final int? tableId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tables = ref.watch(tablesProvider).value;
    if (tables == null) {
      return const SizedBox.shrink();
    }
    final url = firstLocalOnlyQrUrl([
      for (final table in tables)
        if (tableId == null || table.id == tableId) table,
    ]);
    if (url == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final color = theme.colorScheme.onErrorContainer;
    return Material(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ces QR codes ne s’ouvriront pas chez les clients',
                    style: theme.textTheme.titleSmall?.copyWith(color: color),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ils mènent à ${quoted(Uri.parse(url).host)}, une '
                    'adresse qui ne fonctionne que sur l’ordinateur du '
                    'backend. Dans le fichier .env du backend, mettez dans '
                    'APP_URL l’adresse de cet ordinateur sur le Wi-Fi du '
                    'restaurant (par exemple http://192.168.1.10:8000), '
                    'relancez le backend, puis rouvrez cette page. Inutile '
                    'de régénérer les QR codes.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Le bouton « Wi-Fi des clients » de la barre des cartes QR.
class GuestWifiButton extends ConsumerWidget {
  const GuestWifiButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wifi = ref.watch(guestWifiProvider).value ?? const GuestWifi();
    return IconButton(
      tooltip: 'Wi-Fi des clients',
      icon: Icon(wifi.isEmpty ? Icons.wifi_find_outlined : Icons.wifi),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) => GuestWifiDialog(initial: wifi),
      ),
    );
  }
}

/// Le Wi-Fi des clients à imprimer sur les cartes : nom et mot de passe.
class GuestWifiDialog extends ConsumerStatefulWidget {
  const GuestWifiDialog({super.key, this.initial = const GuestWifi()});

  final GuestWifi initial;

  @override
  ConsumerState<GuestWifiDialog> createState() => _GuestWifiDialogState();
}

class _GuestWifiDialogState extends ConsumerState<GuestWifiDialog> {
  late final _name = TextEditingController(text: widget.initial.name);
  late final _password = TextEditingController(text: widget.initial.password);

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FormDialog(
      title: 'Wi-Fi des clients',
      onSubmit: _submit,
      children: [
        Text(
          'Imprimé sur chaque carte, en première étape. Utile si la page de '
          'commande ne s’ouvre que depuis le Wi-Fi du restaurant. Laissez le '
          'nom vide pour ne rien imprimer.',
          style: theme.textTheme.bodyMedium,
        ),
        formGap,
        TextField(
          controller: _name,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Nom du réseau'),
        ),
        formGap,
        TextField(
          controller: _password,
          decoration: InputDecoration(
            labelText: 'Mot de passe (facultatif)',
            helperText:
                'Visible par tous les clients$nbsp: utilisez le réseau des '
                'invités, jamais celui du personnel.',
            helperMaxLines: 3,
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    await ref
        .read(guestWifiProvider.notifier)
        .save(GuestWifi(name: _name.text, password: _password.text));
    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}
