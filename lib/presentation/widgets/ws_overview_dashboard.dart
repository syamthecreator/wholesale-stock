import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';
import 'package:wholesale_stock/models/wholesale_stock_models.dart';
import 'package:wholesale_stock/providers/wholesale_stock_provider.dart';

import '../../core/theme/ds_theme.dart';
import 'ds_buttons.dart';
import 'ds_charts.dart';
import 'ds_components.dart';
import 'ws_dialogs.dart';
import 'ds_dialog.dart';
import 'ws_kpi_grid.dart';

/// grid of wholesale partner cards.
class WsOverviewDashboard extends StatelessWidget {
  const WsOverviewDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    final provider = context.watch<WholesaleStockProvider>();

    final globalSummary = provider.computeGlobalSummary();
    final globalSent = globalSummary.fold(0, (s, r) => s + r.sentQty);
    final globalSold = globalSummary.fold(0, (s, r) => s + r.soldQty);
    final globalBal = globalSummary.fold(0, (s, r) => s + r.balanceQty);
    final sellThrough = globalSent > 0
        ? ((globalSold / globalSent) * 100).round()
        : 0;
    final alertCount = globalSummary
        .where((r) => r.status != StockItemStatus.healthy)
        .length;
    final filteredShops = provider.filteredShops;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackCharts = constraints.maxWidth < 900;
        final healthCard = _StockHealthCard(rows: globalSummary);
        final velocityCard = _ShopVelocityCard(provider: provider);

        return ListView(
          padding: const EdgeInsets.only(bottom: 8),
          children: [
            WsKpiGrid(
              items: [
                WsKpi(
                  label: 'Total Dispatched',
                  value: '$globalSent pcs',
                  badge: '${provider.invoices.length} invoices',
                  icon: RemixIcons.truck_line,
                  accent: c.info,
                  subtext: provider.invoices.isEmpty
                      ? 'Awaiting first invoice upload'
                      : 'Across ${provider.branches.length} tracked branches',
                ),
                WsKpi(
                  label: 'Net Sold by Shops',
                  value: '$globalSold pcs',
                  badge: '$sellThrough% sell-through',
                  icon: RemixIcons.shopping_bag_3_line,
                  accent: c.success,
                  subtext: globalSold == 0
                      ? 'Upload CSV / XLSX sales report'
                      : 'Net of customer returns',
                ),
                WsKpi(
                  label: 'Remaining at Shops',
                  value: '$globalBal pcs',
                  badge: '${globalSummary.length} active SKUs',
                  icon: RemixIcons.stack_line,
                  accent: c.violet,
                  subtext: globalSummary.isEmpty
                      ? 'No SKU inventory tracked yet'
                      : 'Calculated live from reports',
                ),
                WsKpi(
                  label: 'Attention Required',
                  value: '$alertCount',
                  badge: alertCount > 0 ? 'Low / Unmatched' : 'All healthy',
                  icon: RemixIcons.error_warning_line,
                  accent: alertCount > 0 ? c.warning : c.success,
                  subtext: alertCount > 0
                      ? 'Review low stock or mismatches'
                      : 'No restock alerts right now',
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (stackCharts) ...[
              healthCard,
              const SizedBox(height: 16),
              velocityCard,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: healthCard),
                  const SizedBox(width: 16),
                  Expanded(flex: 6, child: velocityCard),
                ],
              ),
            const SizedBox(height: 28),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Wholesale Partners', style: t.title),
                    const SizedBox(width: 10),
                    DsPill(
                      label: '${filteredShops.length}',
                      accent: c.info,
                      dense: true,
                    ),
                  ],
                ),
                if (provider.shops.isNotEmpty)
                  SizedBox(
                    width: constraints.maxWidth < 420
                        ? constraints.maxWidth
                        : 280,
                    child: DsSearchField(
                      hint: 'Filter shops...',
                      onChanged: provider.setShopSearch,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (provider.shops.isEmpty)
              DsCard(
                padding: EdgeInsets.zero,
                child: DsEmptyState(
                  icon: RemixIcons.store_2_line,
                  accent: c.info,
                  title: 'No Wholesale Shops Yet',
                  message: 'Add Lulu or Pothys to start uploading Tax Invoices (PDF) and Shop Sales Reports (CSV / XLSX).',
                  actions: [
                    DsSoftButton(
                      label: 'Quick Add: Lulu',
                      icon: RemixIcons.add_line,
                      onPressed: () => provider.addShop('Lulu'),
                    ),
                    DsSoftButton(
                      label: 'Quick Add: Pothys',
                      icon: RemixIcons.add_line,
                      onPressed: () => provider.addShop('Pothys'),
                    ),
                    DsPrimaryButton(
                      label: 'Custom Partner',
                      icon: RemixIcons.store_2_line,
                      onPressed: () async {
                        final name = await showShopFormDialog(context);
                        if (name != null && context.mounted) {
                          await provider.addShop(name);
                        }
                      },
                    ),
                  ],
                ),
              )
            else if (filteredShops.isEmpty)
              DsCard(
                padding: EdgeInsets.zero,
                child: DsEmptyState(
                  icon: RemixIcons.search_line,
                  accent: c.neutral,
                  title: 'No matching shops',
                  message: 'Try a different name in the filter above.',
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 400,
                  mainAxisExtent: 214,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                itemCount: filteredShops.length,
                itemBuilder: (context, index) =>
                    _ShopCard(shop: filteredShops[index]),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// STOCK HEALTH (donut)
// ---------------------------------------------------------------------------

class _StockHealthCard extends StatelessWidget {
  const _StockHealthCard({required this.rows});

  final List<BranchStockSummaryRow> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    int count(StockItemStatus s) => rows.where((r) => r.status == s).length;

    final segments = [
      DsDonutSegment(
        label: 'Healthy',
        value: count(StockItemStatus.healthy),
        color: c.success.solid,
      ),
      DsDonutSegment(
        label: 'Low Stock',
        value: count(StockItemStatus.lowStock),
        color: c.warning.solid,
      ),
      DsDonutSegment(
        label: 'Out of Stock',
        value: count(StockItemStatus.outOfStock),
        color: c.neutral.solid,
      ),
      DsDonutSegment(
        label: 'Previous Delivery',
        value: count(StockItemStatus.previousDelivery),
        color: c.violet.solid,
      ),
      DsDonutSegment(
        label: 'Mismatch',
        value: count(StockItemStatus.mismatch),
        color: c.danger.solid,
      ),
    ];

    return DsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DsSectionHeader(
            title: 'Stock Health Distribution',
            subtitle: 'Cross-check breakdown across all tracked articles',
            trailing: DsPill(
              label: '${rows.length} SKUs',
              accent: c.info,
              dense: true,
            ),
          ),
          const SizedBox(height: 20),
          DsDonutChart(segments: segments, centerCaption: 'Total SKUs'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PARTNER VELOCITY (bars + ring)
// ---------------------------------------------------------------------------

class _ShopVelocityCard extends StatelessWidget {
  const _ShopVelocityCard({required this.provider});

  final WholesaleStockProvider provider;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    final shops = provider.shops;

    var maxQty = 1;
    var totalSent = 0;
    var totalSold = 0;
    final rowsData = <(String, int, int)>[];
    for (final s in shops) {
      final sum = provider.computeShopSummary(s.id);
      final sent = sum.fold(0, (a, b) => a + b.sentQty);
      final sold = sum.fold(0, (a, b) => a + b.soldQty);
      totalSent += sent;
      totalSold += sold;
      if (sent > maxQty) maxQty = sent;
      if (sold > maxQty) maxQty = sold;
      rowsData.add((s.name, sent, sold));
    }
    final ratio = totalSent > 0 ? totalSold / totalSent : 0.0;

    return DsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DsSectionHeader(
            title: 'Partner Stock Velocity',
            subtitle: 'Dispatched vs. sold quantities per wholesale shop',
            trailing: Wrap(
              spacing: 12,
              children: [
                DsLegendDot(label: 'Sent', color: c.info.solid),
                DsLegendDot(label: 'Sold', color: c.success.solid),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (shops.isEmpty)
            Stack(
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: 0.22,
                  child: Column(
                    children: [
                      for (final sample in const [
                        ('Lulu Hypermarket', 0.85, 0.62),
                        ('Pothys Retail', 0.68, 0.45),
                        ('Partner Store', 0.48, 0.30),
                      ]) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 110,
                              height: 10,
                              decoration: BoxDecoration(
                                color: c.surfaceAlt,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            Container(
                              width: 54,
                              height: 10,
                              decoration: BoxDecoration(
                                color: c.surfaceAlt,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        DsBar(
                          ratio: sample.$2,
                          color: c.info.solid,
                          height: 6,
                        ),
                        const SizedBox(height: 4),
                        DsBar(
                          ratio: sample.$3,
                          color: c.success.solid,
                          height: 6,
                        ),
                        const SizedBox(height: 14),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    'Add a wholesale shop to compare Sent vs. Sold velocity',
                    textAlign: TextAlign.center,
                    style: t.bodyMuted,
                  ),
                ),
              ],
            )
          else ...[
            Row(
              children: [
                DsRing(
                  value: ratio,
                  color: c.success.solid,
                  size: 84,
                  child: Text(
                    '${(ratio * 100).round()}%',
                    style: t.heading.copyWith(fontSize: 17),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Overall sell-through', style: t.subheading),
                      const SizedBox(height: 3),
                      Text(
                        '$totalSold of $totalSent pcs sold across all partners',
                        style: t.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 18),
            for (var i = 0; i < rowsData.take(4).length; i++) ...[
              if (i > 0) const SizedBox(height: 16),
              DsDualBarRow(
                label: rowsData[i].$1,
                firstValue: rowsData[i].$2,
                secondValue: rowsData[i].$3,
                maxValue: maxQty,
                firstColor: c.info.solid,
                secondColor: c.success.solid,
                firstName: 'Sent',
                secondName: 'Sold',
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SHOP CARD
// ---------------------------------------------------------------------------

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.shop});

  final WholesaleShop shop;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    final provider = context.read<WholesaleStockProvider>();

    final branches = provider.branchesForShop(shop.id);
    final summary = provider.computeShopSummary(shop.id);
    final totalSent = summary.fold(0, (s, r) => s + r.sentQty);
    final totalSold = summary.fold(0, (s, r) => s + r.soldQty);
    final totalBal = summary.fold(0, (s, r) => s + r.balanceQty);
    final alerts = summary
        .where((r) => r.status != StockItemStatus.healthy)
        .length;
    final ratio = totalSent > 0 ? totalSold / totalSent : 0.0;

    return DsCard(
      onTap: () => provider.selectShop(shop.id),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DsIconTile(
                icon: RemixIcons.store_2_line,
                accent: c.info,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.heading.copyWith(fontSize: 16.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${branches.length} ${branches.length == 1 ? 'Branch' : 'Branches'}',
                      style: t.caption,
                    ),
                  ],
                ),
              ),
              if (alerts > 0) ...[
                DsPill(
                  label: '$alerts alerts',
                  accent: c.warning,
                  dense: true,
                  icon: RemixIcons.error_warning_line,
                ),
                const SizedBox(width: 2),
              ],
              _ShopMenu(shop: shop),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: DsBar(ratio: ratio, color: c.success.solid, height: 6),
              ),
              const SizedBox(width: 10),
              Text(
                '${(ratio * 100).round()}% sold',
                style: t.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  color: c.success.onSoft,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MiniMetric(label: 'Sent', value: '$totalSent pcs'),
              ),
              Expanded(
                child: _MiniMetric(label: 'Sold', value: '$totalSold pcs'),
              ),
              Expanded(
                child: _MiniMetric(
                  label: 'Balance',
                  value: '$totalBal pcs',
                  danger: totalBal < 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShopMenu extends StatelessWidget {
  const _ShopMenu({required this.shop});

  final WholesaleShop shop;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    final provider = context.read<WholesaleStockProvider>();
    return PopupMenuButton<String>(
      tooltip: 'Shop options',
      padding: EdgeInsets.zero,
      icon: Icon(RemixIcons.more_2_fill, size: 18, color: c.textMuted),
      onSelected: (action) async {
        if (action == 'edit') {
          final newName = await showShopFormDialog(context, existing: shop);
          if (newName != null && context.mounted) {
            await provider.updateShop(shop.id, newName);
          }
        } else if (action == 'delete') {
          final ok = await showDsConfirmDialog(
            context,
            title: 'Delete Shop',
            message:
                'Delete "${shop.name}" and all its branches, invoices, and sales reports?',
          );
          if (ok && context.mounted) {
            await provider.deleteShop(shop.id);
          }
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(RemixIcons.edit_line, size: 16, color: c.textSecondary),
              const SizedBox(width: 10),
              Text('Rename Shop', style: t.body),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(RemixIcons.delete_bin_line, size: 16, color: c.danger.solid),
              const SizedBox(width: 10),
              Text(
                'Delete Shop',
                style: t.body.copyWith(color: c.danger.solid),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.value,
    this.danger = false,
  });

  final String label;
  final String value;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.caption.copyWith(fontSize: 11.5)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.numberStrong.copyWith(
            fontSize: 14.5,
            color: danger ? c.danger.solid : c.textPrimary,
          ),
        ),
      ],
    );
  }
}
