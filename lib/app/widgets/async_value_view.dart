import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:material_ui/material_ui.dart';

/// Le texte à montrer pour une erreur : celui de l'API quand il existe.
String errorMessageOf(Object error) =>
    error is ApiException ? error.message : ApiException.unexpectedMessage;

/// Affiche un message en bas de l'écran (« snackbar »).
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Lance [action] ; en cas d'erreur de l'API, affiche son message.
///
/// Sert aux gestes « tirer pour actualiser » et « afficher plus » : l'écran
/// garde ce qu'il montrait et explique ce qui n'a pas marché.
Future<void> runWithMessage(
  BuildContext context,
  Future<Object?> Function() action,
) async {
  try {
    await action();
  } on ApiException catch (error) {
    if (context.mounted) {
      showMessage(context, error.message);
    }
  }
}

/// Affiche un `AsyncValue` de Riverpod : chargement, erreur (avec un bouton
/// « Réessayer ») ou données.
///
/// Les données déjà affichées restent visibles pendant un rechargement.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    super.key,
    required this.value,
    required this.data,
    required this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final current = value;
    if (current.hasValue) {
      return data(current.requireValue);
    }
    if (current.hasError) {
      return Center(
        child: SingleChildScrollView(
          child: MessageView(
            icon: Icons.cloud_off_outlined,
            message: errorMessageOf(current.error!),
            actionLabel: 'Réessayer',
            onAction: onRetry,
          ),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

/// Un message avec une icône et un bouton facultatif : liste vide, erreur…
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = actionLabel;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          if (label != null && onAction != null) ...[
            const SizedBox(height: 24),
            OutlinedButton(onPressed: onAction, child: Text(label)),
          ],
        ],
      ),
    );
  }
}

/// Une liste qu'on peut tirer vers le bas même vide, avec un message au
/// centre : le geste « tirer pour actualiser » reste possible.
class EmptyListView extends StatelessWidget {
  const EmptyListView({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 64),
      children: [MessageView(icon: icon, message: message)],
    );
  }
}
