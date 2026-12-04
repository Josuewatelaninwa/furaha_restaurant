import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Une colonne du tableau kanban : son titre et ses cartes.
class KanbanColumnData {
  const KanbanColumnData({
    required this.title,
    required this.children,
    required this.emptyMessage,
  });

  final String title;
  final List<Widget> children;

  /// Le texte affiché quand la colonne est vide.
  final String emptyMessage;
}

/// Un tableau kanban : une colonne par statut, côte à côte.
///
/// Si toutes les colonnes tiennent dans la largeur (tablette, ordinateur),
/// elles se la partagent ; sinon (téléphone), elles gardent
/// [columnWidth] et l'on fait défiler le tableau de gauche à droite.
/// Chaque colonne défile de haut en bas.
class KanbanBoard extends StatelessWidget {
  const KanbanBoard({super.key, required this.columns, this.columnWidth = 300});

  final List<KanbanColumnData> columns;
  final double columnWidth;

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed =
            columns.length * columnWidth + (columns.length + 1) * _gap;
        final children = [for (final column in columns) _Column(column)];
        if (needed <= constraints.maxWidth) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(_gap, 8, _gap, _gap),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  Expanded(child: children[i]),
                ],
              ],
            ),
          );
        }
        return ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(_gap, 8, _gap, _gap),
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(width: _gap),
          itemBuilder: (_, index) =>
              SizedBox(width: columnWidth, child: children[index]),
        );
      },
    );
  }
}

class _Column extends StatelessWidget {
  const _Column(this.data);

  final KanbanColumnData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Text(
              '${data.title} (${data.children.length})',
              style: theme.textTheme.titleMedium,
            ),
          ),
          Expanded(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              children: [
                if (data.children.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      data.emptyMessage,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                for (final child in data.children) ...[
                  child,
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Des cartes de hauteurs différentes réparties en colonnes : autant de
/// colonnes que la largeur en permet (au moins [minColumnWidth] chacune).
/// Les cartes se lisent de gauche à droite, puis de haut en bas.
class MasonryColumns extends StatelessWidget {
  const MasonryColumns({
    super.key,
    required this.children,
    this.minColumnWidth = 320,
    this.spacing = 12,
  });

  final List<Widget> children;
  final double minColumnWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = math.max(
          1,
          ((constraints.maxWidth + spacing) / (minColumnWidth + spacing))
              .floor(),
        );
        if (count == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: spacing),
                children[i],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var column = 0; column < count; column++) ...[
              if (column > 0) SizedBox(width: spacing),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = column; i < children.length; i += count) ...[
                      if (i >= count) SizedBox(height: spacing),
                      children[i],
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Les trois dispositions d'une [GroupedCollection].
enum CollectionLayout {
  /// Des lignes compactes, l'une sous l'autre.
  list,

  /// De grandes cartes, l'une sous l'autre, sur une largeur limitée.
  cards,

  /// Des tuiles côte à côte, autant que la largeur en permet.
  grid,
}

/// Un groupe d'éléments sous un titre (les plats d'une catégorie…).
class CollectionGroup {
  const CollectionGroup({this.title, required this.children});

  /// `null` : pas de titre (un seul groupe, par exemple).
  final String? title;
  final List<Widget> children;
}

/// Une collection qui défile, rangée en groupes titrés, dans la disposition
/// [layout].
///
/// Les éléments sont construits au fil du défilement : seuls ceux visibles
/// à l'écran existent, ce qui garde légère une longue liste de photos.
class GroupedCollection extends StatelessWidget {
  const GroupedCollection({
    super.key,
    required this.groups,
    required this.layout,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24),
    this.dividers = true,
    this.gridMaxExtent = 220,
    this.gridAspectRatio = 0.72,
    this.cardsMaxWidth = 640,
  });

  final List<CollectionGroup> groups;
  final CollectionLayout layout;
  final EdgeInsets padding;

  /// En liste : un trait fin entre deux lignes.
  final bool dividers;

  /// En grille : la largeur maximale d'une tuile.
  final double gridMaxExtent;

  /// En grille : largeur / hauteur d'une tuile.
  final double gridAspectRatio;

  /// En cartes : la largeur maximale de la colonne (tablette, ordinateur).
  final double cardsMaxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // En cartes, la colonne reste centrée et lisible sur grand écran.
        final side = layout == CollectionLayout.cards
            ? math.max(padding.left, (constraints.maxWidth - cardsMaxWidth) / 2)
            : padding.left;
        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: SizedBox(height: padding.top)),
            for (final group in groups) ...[
              if (group.title case final title?)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 12, side, 8),
                  sliver: SliverToBoxAdapter(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: theme.textTheme.titleMedium),
                    ),
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: side),
                sliver: _sliverOf(group.children),
              ),
            ],
            SliverToBoxAdapter(child: SizedBox(height: padding.bottom)),
          ],
        );
      },
    );
  }

  Widget _sliverOf(List<Widget> children) => switch (layout) {
    CollectionLayout.list => SliverList.separated(
      itemCount: children.length,
      itemBuilder: (_, index) => children[index],
      separatorBuilder: (_, _) =>
          dividers ? const Divider(height: 1) : const SizedBox.shrink(),
    ),
    CollectionLayout.cards => SliverList.separated(
      itemCount: children.length,
      itemBuilder: (_, index) => children[index],
      separatorBuilder: (_, _) => const SizedBox(height: 12),
    ),
    CollectionLayout.grid => SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: gridMaxExtent,
        childAspectRatio: gridAspectRatio,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: children.length,
      itemBuilder: (_, index) => children[index],
    ),
  };
}

/// L'en-tête d'une section dans une page (« Suivi », « Paiements »…) : son
/// titre et, à droite, un bouton (le sélecteur de présentation, par
/// exemple).
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});

  final Widget title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return Row(
      children: [
        Expanded(child: title),
        ?trailing,
      ],
    );
  }
}

/// Un tableau ([DataTable]) qui occupe toute la largeur disponible, et
/// défile de gauche à droite quand ses colonnes ne tiennent pas (téléphone).
class WideTable extends StatelessWidget {
  const WideTable({super.key, required this.table});

  final DataTable table;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: table,
        ),
      ),
    );
  }
}
