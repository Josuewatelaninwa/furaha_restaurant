import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/widgets/account_button.dart';
import 'package:furaha_restaurant/app/widgets/async_value_view.dart';
import 'package:furaha_restaurant/core/clock.dart';
import 'package:furaha_restaurant/core/format/formatters.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/appels/data/service_calls_repository.dart';
import 'package:furaha_restaurant/features/appels/domain/service_call.dart';
import 'package:material_ui/material_ui.dart';

/// Les appels des tables : un client a appelé un serveur ou demandé
/// l'addition depuis le QR code de sa table. « Je m'en occupe » prévient
/// les collègues que l'appel est pris.
class ServiceCallsScreen extends ConsumerStatefulWidget {
  const ServiceCallsScreen({super.key});

  @override
  ConsumerState<ServiceCallsScreen> createState() => _ServiceCallsScreenState();
}

class _ServiceCallsScreenState extends ConsumerState<ServiceCallsScreen> {
  var _status = ServiceCallStatus.enAttente;

  /// Appels en cours d'envoi (leur bouton est désactivé).
  final _handling = <int>{};

  @override
  Widget build(BuildContext context) {
    final provider = serviceCallsProvider(_status);
    final calls = ref.watch(provider);
    final now =
        ref.watch(tickingNowProvider).value ?? ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appels'),
        actions: const [AccountButton()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                for (final status in ServiceCallStatus.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status.label),
                      selected: status == _status,
                      onSelected: (_) => setState(() => _status = status),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: AsyncValueView(
        value: calls,
        onRetry: () => ref.invalidate(provider),
        data: (calls) => RefreshIndicator(
          onRefresh: () =>
              runWithMessage(context, () => ref.refresh(provider.future)),
          child: calls.isEmpty
              ? EmptyListView(
                  icon: Icons.notifications_none,
                  message: _status == ServiceCallStatus.enAttente
                      ? 'Aucun appel en attente.'
                      : 'Aucun appel traité pour l’instant.',
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: calls.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => ServiceCallCard(
                    call: calls[index],
                    now: now,
                    busy: _handling.contains(calls[index].id),
                    onHandle: () => _handle(calls[index]),
                  ),
                ),
        ),
      ),
    );
  }

  Future<void> _handle(ServiceCall call) async {
    setState(() => _handling.add(call.id));
    try {
      await ref.read(serviceCallsRepositoryProvider).handle(call.id);
      if (mounted) {
        showMessage(context, 'Appel pris en charge.');
      }
    } on ApiException catch (error) {
      // 409 : un collègue a été plus rapide. Le message de l'API le dit.
      if (mounted) {
        showMessage(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _handling.remove(call.id));
        ref
          ..invalidate(serviceCallsProvider)
          ..invalidate(pendingCallsCountProvider);
      }
    }
  }
}

/// La carte d'un appel.
class ServiceCallCard extends StatelessWidget {
  const ServiceCallCard({
    super.key,
    required this.call,
    required this.now,
    required this.onHandle,
    this.busy = false,
  });

  final ServiceCall call;
  final DateTime now;
  final VoidCallback onHandle;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final createdAt = call.createdAt;
    final traiteAt = call.traiteAt;
    final pending = call.statut == ServiceCallStatus.enAttente;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  call.type == ServiceCallType.addition
                      ? Icons.receipt_outlined
                      : Icons.room_service_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(call.tableLabel, style: theme.textTheme.titleMedium),
                      Text(call.type.label, style: secondary),
                    ],
                  ),
                ),
                if (createdAt != null && pending)
                  Text(formatSince(createdAt, now: now), style: secondary),
              ],
            ),
            if (pending) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy ? null : onHandle,
                child: const Text('Je m’en occupe'),
              ),
            ] else if (call.traiteParNom != null || traiteAt != null) ...[
              const SizedBox(height: 8),
              Text(
                [
                  if (call.traiteParNom case final nom?)
                    'Pris en charge par $nom',
                  if (traiteAt != null) formatDateTime(traiteAt, now: now),
                ].join(' · '),
                style: secondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
