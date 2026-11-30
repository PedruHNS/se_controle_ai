import 'package:material_ui/material_ui.dart';
import 'package:se_controle_ai/data/services/navigation_service.dart';
import 'package:signals/signals_flutter.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../core/di/injector.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/shared/view_state.dart';
import '../../../core/shared/widgets/empty_state_widget.dart';
import '../../../core/shared/widgets/failure_card_widget.dart';
import '../../../core/shared/widgets/month_selector_widget.dart';
import '../../../data/models/credit_card_model.dart';
import '../controller/credit_card_controller.dart';
import '../widgets/credit_card_tile.dart';

/// Lista de cartões — a porta de entrada do CRUD.
class CreditCardListPage extends StatefulWidget {
  const CreditCardListPage({super.key});

  @override
  State<CreditCardListPage> createState() => _CreditCardListPageState();
}

class _CreditCardListPageState extends State<CreditCardListPage> {
  final _controller = getIt<CreditCardController>();
  final _nav = getIt<NavigationService>();

  Future<void> _confirmDelete(CreditCardModel card) async {
    showDialog<void>(
      context: context,
      builder: (context) {
        return _DeleteDialog(
          card: card,
          onConfirm: () async {
            await _controller.delete(card.id);
            _nav.pop();
          },
          onCancel: () => _nav.pop(),
        );
      },
    );
  }

  @override
  void dispose() {
    super.dispose();
    getIt.resetLazySingleton<CreditCardController>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cartões'), centerTitle: true),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _nav.pushNamed(AppRoutes.creditCardForm),
        child: const Icon(Icons.add),
      ),
      body: RefreshIndicator.adaptive(
        onRefresh: _controller.refresh,
        child: CustomScrollView(
          slivers: [
            const PinnedHeaderSliver(
              child: Material(child: MonthSelectorWidget()),
            ),
            SignalBuilder(
              builder: (context) {
                final state = _controller.state.value;
                return switch (state) {
                  Loading() => SliverPadding(
                    padding: .all(24),
                    sliver: SliverList.separated(
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemCount: 6,
                      itemBuilder: (_, _) =>
                          Skeletonizer(child: CreditCardWidget.esqueleton()),
                    ),
                  ),
                  Failed(failure: final failure) => SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const .all(16),
                        child: FailureCardWidget(
                          failure: failure,
                          onRetry: _controller.refresh,
                        ),
                      ),
                    ),
                  ),
                  Loaded(data: final cards) => _CreditCardList(
                    cards: cards,
                    controller: _controller,
                    onOpen: (card) => _nav.pushNamed(
                      AppRoutes.creditCardExpenses,
                      pathParameters: {RouteParams.id: card.id},
                    ),
                    onEdit: (card) =>
                        _nav.pushNamed(AppRoutes.creditCardEdit, extra: card),
                    onDelete: _confirmDelete,
                  ),
                };
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CreditCardList extends StatelessWidget {
  final List<CreditCardModel> cards;
  final CreditCardController controller;

  final void Function(CreditCardModel card) onOpen;
  final void Function(CreditCardModel card) onEdit;
  final void Function(CreditCardModel card) onDelete;

  const _CreditCardList({
    required this.cards,

    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    if (cards.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: true,
        child: EmptyStateWidget(
          icon: Icons.credit_card,
          title: 'Nenhum cartão cadastrado',
          message: 'Cadastre um para poder lançar gasto no cartão.',
          onRefresh: controller.refresh,
        ),
      );
    }

    return SignalBuilder(
      builder: (context) => SliverPadding(
        padding: .fromLTRB(24, 24, 24, bottomPadding + 80),
        sliver: SliverList.separated(
          separatorBuilder: (_, _) => const SizedBox(height: 12),

          itemCount: cards.length,
          itemBuilder: (_, i) {
            return CreditCardWidget(
              card: cards[i],
              onTap: () => onOpen(cards[i]),
              onEdit: () => onEdit(cards[i]),
              onDelete: () => onDelete(cards[i]),
            );
          },
        ),
      ),
    );
  }
}

class _DeleteDialog extends StatelessWidget {
  const _DeleteDialog({
    required this.card,
    required this.onConfirm,
    required this.onCancel,
  });

  final CreditCardModel card;
  final Future<void> Function() onConfirm;
  final void Function() onCancel;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Excluir cartão'),
      content: Text('${card.label} sai do cadastro.'),
      actions: [
        TextButton(onPressed: onCancel, child: const Text('Cancelar')),
        FilledButton(
          onPressed: () async {
            await onConfirm();
          },
          child: const Text('Excluir'),
        ),
      ],
    );
  }
}
