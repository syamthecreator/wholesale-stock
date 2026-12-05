import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';
import 'package:wholesale_stock/core/utils/csv_download.dart';
import 'package:wholesale_stock/features/wholesale_shops/models/wholesale_stock_models.dart';
import 'package:wholesale_stock/core/theme/ds_theme.dart';
import 'package:wholesale_stock/core/theme/ds_tokens.dart';
import 'package:wholesale_stock/core/widgets/ds_buttons.dart';
import 'package:wholesale_stock/core/widgets/ds_components.dart';
import 'package:wholesale_stock/core/widgets/ds_dialog.dart';
import 'package:wholesale_stock/features/overview/presentation/widgets/ws_overview_dashboard.dart';
import 'package:wholesale_stock/features/wholesale_shops/presentation/screens/wholesale_shops_screen.dart';
import 'package:wholesale_stock/features/wholesale_shops/presentation/widgets/ws_dialogs.dart';
import 'package:wholesale_stock/features/overview/presentation/widgets/ws_history_lists.dart';
import 'package:wholesale_stock/features/overview/presentation/widgets/ws_stock_table.dart';
import 'package:wholesale_stock/core/widgets/ws_kpi_grid.dart';
import 'package:wholesale_stock/core/widgets/ws_sidebar.dart';
import 'package:wholesale_stock/core/provider/theme_provider.dart';
import 'package:wholesale_stock/core/provider/wholesale_stock_provider.dart';
import 'package:wholesale_stock/features/wholesale_shops/services/pdf_text_extractor.dart';
import 'package:wholesale_stock/features/wholesale_shops/services/wholesale_parsers.dart';
import 'package:wholesale_stock/features/wholesale_shops/services/xlsx_to_csv_converter.dart';

class WholesaleHomeScreen extends StatelessWidget {
  const WholesaleHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DsThemeScope(
      child: Builder(builder: (context) => _buildScaffold(context)),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final c = context.ds;
    final provider = context.watch<WholesaleStockProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final width = MediaQuery.sizeOf(context).width;
    final hasSidebar = DsBreakpoints.hasSidebar(width);
    final compact = DsBreakpoints.isCompact(width);
    final selectedShop = provider.selectedShop;
    final hPad = compact ? 14.0 : 24.0;
    final sidebarCollapsed = provider.sidebarCollapsed;
    final sidebarWidth = sidebarCollapsed ? 72.0 : 256.0;

    return Scaffold(
      backgroundColor: c.pageBg,
      drawer: hasSidebar
          ? null
          : Drawer(
              width: 288,
              child: Builder(
                builder: (drawerContext) => WsSidebar(
                  width: 288,
                  showBorder: false,
                  onNavigated: () => Navigator.of(drawerContext).pop(),
                  onAddShop: () {
                    Navigator.of(drawerContext).pop();
                    _handleAddShop(context, provider);
                  },
                ),
              ),
            ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasSidebar)
            WsSidebar(
              collapsed: sidebarCollapsed,
              onToggleCollapse: provider.toggleSidebarCollapsed,
              onAddShop: () => _handleAddShop(context, provider),
            ),
          Expanded(
            child: Column(
              children: [
                Builder(
                  builder: (ctx) => _buildTopHeader(
                    ctx,
                    provider,
                    themeProvider,
                    selectedShop,
                    hasSidebar: hasSidebar,
                    compact: compact,
                    contentWidth: width - (hasSidebar ? sidebarWidth : 0),
                  ),
                ),
                Expanded(
                  child: provider.loading && provider.shops.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : Padding(
                          padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 24),
                          child: AnimatedSwitcher(
                            duration: DsMotion.base,
                            switchInCurve: DsMotion.curve,
                            layoutBuilder: (current, previous) => Stack(
                              fit: StackFit.expand,
                              children: [...previous, ?current],
                            ),
                            child: KeyedSubtree(
                              key: ValueKey(
                                selectedShop?.id ??
                                    '__${provider.section.name}__',
                              ),
                              child: selectedShop != null
                                  ? _buildShopWorkspace(
                                      context,
                                      provider,
                                      selectedShop,
                                      compact,
                                    )
                                  : (provider.section ==
                                            WorkspaceSection.wholesaleShops
                                        ? WholesaleShopsScreen(
                                            onAddShop: () => _handleAddShop(
                                              context,
                                              provider,
                                            ),
                                          )
                                        : const WsOverviewDashboard()),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOP HEADER BAR
  // ---------------------------------------------------------------------------

  Widget _buildTopHeader(
    BuildContext context,
    WholesaleStockProvider provider,
    ThemeProvider themeProvider,
    WholesaleShop? selectedShop, {
    required bool hasSidebar,
    required bool compact,
    required double contentWidth,
  }) {
    final c = context.ds;
    final t = context.dsText;
    final selectedBranch = provider.selectedBranch;
    final summaryRows = selectedShop == null
        ? const <BranchStockSummaryRow>[]
        : (selectedBranch == null
              ? provider.computeShopSummary(selectedShop.id)
              : provider.computeBranchSummary(selectedBranch.id));

    final isShopsSection =
        selectedShop == null &&
        provider.section == WorkspaceSection.wholesaleShops;

    final actions = <Widget>[
      if (selectedShop == null) ...[
        DsSoftButton(
          label: provider.last30DaysOnly ? 'Last 30 Days' : 'All Time',
          icon: RemixIcons.calendar_line,
          onPressed: provider.toggleDateRangeFilter,
        ),
        if (!isShopsSection)
          DsSoftButton(
            label: 'Upload Invoice / Sales',
            icon: RemixIcons.upload_cloud_2_line,
            onPressed: () {
              if (provider.shops.isEmpty) {
                _handleAddShop(context, provider);
              } else {
                provider.selectShop(provider.shops.first.id);
              }
            },
          ),
        DsPrimaryButton(
          label: 'Add Shop',
          icon: RemixIcons.add_line,
          onPressed: () => _handleAddShop(context, provider),
        ),
      ] else ...[
        DsSoftButton(
          label: 'Upload Invoice',
          icon: RemixIcons.file_pdf_2_line,
          onPressed: provider.busy
              ? null
              : () => _handleUploadInvoicePdf(
                  context,
                  provider,
                  selectedShop,
                  selectedBranch,
                ),
        ),
        DsPrimaryButton(
          label: 'Upload Sales Report',
          icon: RemixIcons.file_excel_2_line,
          disabled: provider.busy,
          onPressed: () => _handleUploadSalesFile(
            context,
            provider,
            selectedShop,
            selectedBranch,
          ),
        ),
        DsSoftButton(
          label: 'Export CSV',
          icon: RemixIcons.download_2_line,
          onPressed: summaryRows.isEmpty
              ? null
              : () => _exportSummaryCsv(
                  selectedShop.name,
                  selectedBranch?.name ?? 'All_Branches',
                  summaryRows,
                ),
        ),
      ],
    ];

    final inlineActions = selectedShop == null
        ? contentWidth >= 560
        : contentWidth >= 1120;

    final title = selectedShop == null
        ? (isShopsSection ? 'Wholesale Shops' : 'Wholesale Stock Overview')
        : (selectedBranch == null
              ? '${selectedShop.name} — All Branches'
              : '${selectedShop.name} / ${selectedBranch.name}');

    final subtitle = selectedShop == null
        ? (isShopsSection
              ? '${provider.shops.length} wholesale partner(s) • Tap any shop card to view branches and stock'
              : 'Monitor stock sent (PDF) vs. shop sales (CSV / XLSX) across all partners')
        : (selectedBranch != null && selectedBranch.siteCodes.isNotEmpty
              ? 'Site Code(s): ${selectedBranch.siteCodes.join(', ')}  •  Low stock limit: ${selectedBranch.lowStockThreshold} pcs'
              : '${provider.branchesForShop(selectedShop.id).length} branch(es) tracked');

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 24,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: c.sidebarBg,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (!hasSidebar) ...[
                  DsIconButton(
                    icon: RemixIcons.menu_2_line,
                    tooltip: 'Open menu',
                    onTap: () => Scaffold.of(context).openDrawer(),
                  ),
                  const SizedBox(width: 12),
                ],

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBreadcrumbs(
                        context,
                        provider,
                        selectedShop,
                        selectedBranch,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.title.copyWith(fontSize: compact ? 17 : 20),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: compact ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.caption,
                      ),
                    ],
                  ),
                ),
                if (provider.busy)
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(DsRadius.pill),
                        border: Border.all(
                          color: c.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'Syncing',
                            style: t.caption.copyWith(
                              color: c.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (selectedShop == null && !hasSidebar) ...[
                  const SizedBox(width: 12),
                  DsIconButton(
                    icon: themeProvider.isDark
                        ? RemixIcons.sun_line
                        : RemixIcons.moon_line,
                    tooltip: 'Toggle Theme',
                    onTap: themeProvider.toggleTheme,
                  ),
                ],
                if (inlineActions) ...[
                  const SizedBox(width: 16),
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    actions[i],
                  ],
                ],
              ],
            ),
            if (!inlineActions) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: actions),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBreadcrumbs(
    BuildContext context,
    WholesaleStockProvider provider,
    WholesaleShop? selectedShop,
    WholesaleBranch? selectedBranch,
  ) {
    final c = context.ds;
    final t = context.dsText;

    Widget crumb(String label, {VoidCallback? onTap, bool active = false}) {
      final text = Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: t.caption.copyWith(
          fontSize: 11.5,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: active ? c.primary : c.textMuted,
        ),
      );
      if (onTap == null) return text;
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DsRadius.sm - 2),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: text,
        ),
      );
    }

    Widget sep() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Icon(RemixIcons.arrow_right_s_line, size: 13, color: c.textMuted),
    );

    if (selectedShop == null) {
      final isShops = provider.section == WorkspaceSection.wholesaleShops;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          crumb('Workspace'),
          sep(),
          crumb(isShops ? 'Wholesale Shops' : 'Overview', active: true),
        ],
      );
    }

    final rootLabel = provider.section == WorkspaceSection.wholesaleShops
        ? 'Wholesale Shops'
        : 'Overview';

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        crumb(rootLabel, onTap: () => provider.selectShop(null)),
        sep(),
        crumb(
          selectedShop.name,
          active: selectedBranch == null,
          onTap: selectedBranch == null
              ? null
              : () => provider.selectBranch(null),
        ),
        if (selectedBranch != null) ...[
          sep(),
          crumb(selectedBranch.name, active: true),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // SHOP / BRANCH WORKSPACE
  // ---------------------------------------------------------------------------

  Widget _buildShopWorkspace(
    BuildContext context,
    WholesaleStockProvider provider,
    WholesaleShop shop,
    bool compact,
  ) {
    final c = context.ds;
    final t = context.dsText;
    final branches = provider.branchesForShop(shop.id);
    final selectedBranch = provider.selectedBranch;

    final summaryRows = selectedBranch == null
        ? provider.computeShopSummary(shop.id)
        : provider.computeBranchSummary(selectedBranch.id);

    final filteredRows = provider.filterAndSortRows(summaryRows);

    final invoices = selectedBranch == null
        ? provider.invoicesForShop(shop.id)
        : provider.invoicesForBranch(selectedBranch.id);
    final reports = selectedBranch == null
        ? provider.reportsForShop(shop.id)
        : provider.reportsForBranch(selectedBranch.id);
    final adjustments = selectedBranch == null
        ? provider.adjustmentsForShop(shop.id)
        : provider.adjustmentsForBranch(selectedBranch.id);

    final totalSent = summaryRows.fold(0, (s, r) => s + r.sentQty);
    final totalSold = summaryRows.fold(0, (s, r) => s + r.soldQty);
    final totalBal = summaryRows.fold(0, (s, r) => s + r.balanceQty);
    final sellThrough = totalSent > 0
        ? ((totalSold / totalSent) * 100).round()
        : 0;
    final alertCount = summaryRows
        .where((r) => r.status != StockItemStatus.healthy)
        .length;
    final mismatchCount = summaryRows
        .where(
          (r) =>
              r.status == StockItemStatus.mismatch ||
              r.status == StockItemStatus.previousDelivery,
        )
        .length;

    final branchStrip = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          DsChoicePill(
            label: 'All Branches',
            selected: selectedBranch == null,
            onTap: () => provider.selectBranch(null),
          ),
          const SizedBox(width: 8),
          for (final b in branches) ...[
            DsChoicePill(
              label: b.siteCodes.isEmpty
                  ? b.name
                  : '${b.name} (${b.siteCodes.join(', ')})',
              selected: selectedBranch?.id == b.id,
              onTap: () => provider.selectBranch(b.id),
              onEdit: selectedBranch?.id == b.id
                  ? () => _handleEditBranch(context, provider, b)
                  : null,
              onDelete: selectedBranch?.id == b.id
                  ? () => _handleDeleteBranch(context, provider, b)
                  : null,
            ),
            const SizedBox(width: 8),
          ],
          DsSoftButton(
            label: 'Add Branch',
            icon: RemixIcons.add_line,
            compact: true,
            onPressed: () => _handleAddBranch(context, provider, shop.id),
          ),
        ],
      ),
    );

    final kpis = WsKpiGrid(
      spacing: 12,
      items: [
        WsKpi(
          label: 'Total Sent',
          value: '$totalSent pcs',
          badge: '${invoices.length} invoices',
          icon: RemixIcons.truck_line,
          accent: c.info,
        ),
        WsKpi(
          label: 'Total Sold',
          value: '$totalSold pcs',
          badge: '$sellThrough% sold',
          icon: RemixIcons.shopping_bag_3_line,
          accent: c.success,
        ),
        WsKpi(
          label: 'Balance Stock',
          value: '$totalBal pcs',
          badge: '${summaryRows.length} SKUs',
          icon: RemixIcons.stack_line,
          accent: c.violet,
        ),
        WsKpi(
          label: 'Needs Attention',
          value: '$alertCount',
          badge: alertCount > 0 ? 'Action needed' : 'Healthy',
          icon: RemixIcons.error_warning_line,
          accent: alertCount > 0 ? c.warning : c.success,
        ),
      ],
    );

    final banner = (mismatchCount > 0 && provider.activeTab == 0)
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.warning.soft,
              borderRadius: BorderRadius.circular(DsRadius.lg),
              border: Border.all(color: c.warning.line),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      RemixIcons.information_line,
                      color: c.warning.solid,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.62,
                      ),
                      child: Text(
                        '$mismatchCount item(s) sold from Previous Delivery or have a negative balance. Upload missing older PDFs or adjust stock.',
                        style: t.body.copyWith(
                          fontSize: 12.5,
                          color: c.warning.onSoft,
                        ),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: c.warning.onSoft,
                  ),
                  onPressed: () => provider.setStatusFilter(
                    StockItemStatus.previousDelivery,
                  ),
                  child: const Text('Filter Previous Delivery'),
                ),
              ],
            ),
          )
        : null;

    final toolbar = Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DsSegmentedTabs(
          labels: [
            'Stock Balance (${summaryRows.length})',
            'Invoices (${invoices.length})',
            'Sales Reports (${reports.length})',
            'Adjustments (${adjustments.length})',
          ],
          selected: provider.activeTab,
          onChanged: provider.setActiveTab,
        ),
        if (provider.activeTab == 0)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: compact ? 180 : 250,
                child: DsSearchField(
                  hint: 'Search article or item...',
                  onChanged: provider.setItemSearch,
                ),
              ),
              const SizedBox(width: 10),
              _StatusFilterDropdown(provider: provider),
            ],
          ),
      ],
    );

    Widget panel() => DsCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: SizedBox(
        width: double.infinity,
        child: switch (provider.activeTab) {
          0 => WsStockTable(
            selectedBranch: selectedBranch,
            rows: filteredRows,
            onAdjust: (row) => _handleAdjustRow(
              context,
              provider,
              shop.id,
              selectedBranch!.id,
              row,
            ),
          ),
          1 => WsInvoicesList(
            provider: provider,
            invoices: invoices,
            branches: branches,
          ),
          2 => WsReportsList(
            provider: provider,
            reports: reports,
            branches: branches,
          ),
          _ => WsAdjustmentsList(
            provider: provider,
            adjustments: adjustments,
            branches: branches,
          ),
        },
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scrollPage = compact || constraints.maxHeight < 720;
        if (scrollPage) {
          return ListView(
            children: [
              branchStrip,
              const SizedBox(height: 16),
              kpis,
              if (banner != null) ...[const SizedBox(height: 12), banner],
              const SizedBox(height: 16),
              toolbar,
              const SizedBox(height: 12),
              SizedBox(height: 560, child: panel()),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            branchStrip,
            const SizedBox(height: 16),
            kpis,
            if (banner != null) ...[const SizedBox(height: 12), banner],
            const SizedBox(height: 16),
            toolbar,
            const SizedBox(height: 12),
            Expanded(child: panel()),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // ACTIONS & UPLOADS (business logic – unchanged)
  // ---------------------------------------------------------------------------

  Future<void> _handleAddShop(
    BuildContext context,
    WholesaleStockProvider provider,
  ) async {
    final name = await showShopFormDialog(context);
    if (name != null && context.mounted) {
      await provider.addShop(name);
    }
  }

  Future<void> _handleAddBranch(
    BuildContext context,
    WholesaleStockProvider provider,
    String shopId,
  ) async {
    final res = await showBranchFormDialog(context);
    if (res != null && context.mounted) {
      final branch = await provider.addBranch(
        shopId: shopId,
        name: res.name,
        siteCodes: res.siteCodes,
        addressKeywords: res.addressKeywords,
        lowStockThreshold: res.lowStockThreshold,
      );
      provider.selectBranch(branch.id);
    }
  }

  Future<void> _handleEditBranch(
    BuildContext context,
    WholesaleStockProvider provider,
    WholesaleBranch branch,
  ) async {
    final res = await showBranchFormDialog(context, existing: branch);
    if (res != null && context.mounted) {
      await provider.updateBranch(
        branch.copyWith(
          name: res.name,
          siteCodes: res.siteCodes,
          addressKeywords: res.addressKeywords,
          lowStockThreshold: res.lowStockThreshold,
        ),
      );
    }
  }

  Future<void> _handleDeleteBranch(
    BuildContext context,
    WholesaleStockProvider provider,
    WholesaleBranch branch,
  ) async {
    final ok = await showDsConfirmDialog(
      context,
      title: 'Delete Branch',
      message:
          'Delete "${branch.name}" and all its uploaded invoices and reports?',
    );
    if (ok && context.mounted) {
      await provider.deleteBranch(branch.id);
    }
  }

  Future<void> _handleUploadInvoicePdf(
    BuildContext context,
    WholesaleStockProvider provider,
    WholesaleShop shop,
    WholesaleBranch? selectedBranch,
  ) async {
    final branches = provider.branchesForShop(shop.id);
    if (branches.isEmpty) {
      if (context.mounted) {
        showDsSnackBar(
          context,
          'Please add at least one branch before uploading.',
          isError: true,
        );
      }
      return;
    }

    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (picked.isEmpty) return;

    final file = picked.first;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;

    provider.setBusy(true);
    try {
      final rawText = await extractPdfTextFromBytes(bytes);
      final parsed = InvoicePdfParser.parseText(rawText);

      if (parsed.items.isEmpty) {
        if (context.mounted) {
          showDsSnackBar(
            context,
            'Could not find line items in ${file.name}.',
            isError: true,
          );
        }
        return;
      }

      if (!context.mounted) return;
      final autoBranch =
          selectedBranch ??
          provider.matchBranchByConsignee(shop.id, parsed.consigneeText);

      final confirm = await showInvoicePreviewDialog(
        context,
        parsed: parsed,
        branches: branches,
        initialBranchId: autoBranch?.id,
      );
      if (confirm == null || !context.mounted) return;

      if (provider.isDuplicateInvoice(shop.id, confirm.invoiceNumber)) {
        showDsSnackBar(
          context,
          'Invoice ${confirm.invoiceNumber} is already uploaded!',
          isError: true,
        );
        return;
      }

      await provider.addInvoice(
        WholesaleInvoice(
          id: 'inv_${DateTime.now().microsecondsSinceEpoch}',
          shopId: shop.id,
          branchId: confirm.branchId,
          invoiceNumber: confirm.invoiceNumber,
          invoiceDate: parsed.invoiceDate,
          poNumber: parsed.poNumber,
          consigneeName: parsed.consigneeText,
          totalQty: parsed.totalQty,
          fileName: file.name,
          items: parsed.items,
          uploadedAt: DateTime.now(),
        ),
      );

      if (context.mounted) {
        showDsSnackBar(
          context,
          'Uploaded ${confirm.invoiceNumber} (${parsed.totalQty} pcs).',
        );
      }
    } catch (e) {
      if (context.mounted) {
        showDsSnackBar(context, 'PDF read failed: $e', isError: true);
      }
    } finally {
      provider.setBusy(false);
    }
  }

  Future<void> _handleUploadSalesFile(
    BuildContext context,
    WholesaleStockProvider provider,
    WholesaleShop shop,
    WholesaleBranch? selectedBranch,
  ) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'xlsx', 'xls'],
    );
    if (picked.isEmpty) return;

    final file = picked.first;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;

    provider.setBusy(true);
    try {
      final lowerName = file.name.toLowerCase();
      final csvText =
          (lowerName.endsWith('.xlsx') || lowerName.endsWith('.xls'))
          ? await convertXlsxBytesToCsv(bytes)
          : utf8.decode(bytes, allowMalformed: true);
      final parsed = SalesCsvParser.parseCsv(
        csvText,
        fallbackSiteCode: selectedBranch?.siteCodes.firstOrNull,
      );

      if (parsed.siteGroups.isEmpty) {
        if (context.mounted) {
          showDsSnackBar(
            context,
            'No valid sales rows found in ${file.name}.',
            isError: true,
          );
        }
        return;
      }

      var uploadedCount = 0;
      var skippedDup = 0;

      for (final group in parsed.siteGroups) {
        var branch = provider.findBranchBySiteCode(shop.id, group.siteCode);

        if (branch == null &&
            selectedBranch != null &&
            group.siteCode == 'default') {
          branch = selectedBranch;
        }

        if (branch == null && context.mounted) {
          final existingBranches = provider.branchesForShop(shop.id);
          final targetId = await showMapSiteCodeDialog(
            context,
            siteCode: group.siteCode,
            siteNameHint: group.siteName,
            existingBranches: existingBranches,
            onCreateBranch: (name, code) => provider.addBranch(
              shopId: shop.id,
              name: name,
              siteCodes: [code],
            ),
          );
          if (targetId == null) continue;
          await provider.linkSiteCodeToBranch(targetId, group.siteCode);
          branch = provider
              .branchesForShop(shop.id)
              .where((b) => b.id == targetId)
              .firstOrNull;
        }

        if (branch == null) continue;

        if (provider.isDuplicateReport(branch.id, parsed.fileHash)) {
          skippedDup++;
          continue;
        }

        await provider.addSalesReport(
          WholesaleSalesReport(
            id: 'rep_${DateTime.now().microsecondsSinceEpoch}_${group.siteCode}',
            shopId: shop.id,
            branchId: branch.id,
            siteCode: group.siteCode,
            fileName: file.name,
            fileHash: parsed.fileHash,
            dateRangeStart: group.dateRangeStart,
            dateRangeEnd: group.dateRangeEnd,
            totalSoldQty: group.totalSoldQty,
            items: group.items,
            uploadedAt: DateTime.now(),
          ),
        );
        uploadedCount++;
      }

      if (context.mounted) {
        if (uploadedCount > 0) {
          showDsSnackBar(
            context,
            'Uploaded sales report for $uploadedCount branch(es).',
          );
        } else if (skippedDup > 0) {
          showDsSnackBar(
            context,
            'This sales report was already uploaded!',
            isError: true,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        showDsSnackBar(context, 'Report parse failed: $e', isError: true);
      }
    } finally {
      provider.setBusy(false);
    }
  }

  Future<void> _handleAdjustRow(
    BuildContext context,
    WholesaleStockProvider provider,
    String shopId,
    String branchId,
    BranchStockSummaryRow row,
  ) async {
    final res = await showAdjustmentDialog(context, row: row);
    if (res == null || !context.mounted) return;

    await provider.addAdjustment(
      WholesaleAdjustment(
        id: 'adj_${DateTime.now().microsecondsSinceEpoch}',
        shopId: shopId,
        branchId: branchId,
        articleCode: row.articleCode,
        description: row.description,
        quantityDelta: res.delta,
        reason: res.reason,
        createdAt: DateTime.now(),
      ),
    );
    if (context.mounted) {
      showDsSnackBar(context, 'Stock adjusted for ${row.articleCode}.');
    }
  }

  Future<void> _exportSummaryCsv(
    String shopName,
    String branchName,
    List<BranchStockSummaryRow> rows,
  ) async {
    final buf = StringBuffer();
    buf.writeln('Article,Description,Sent,Sold,Adjustment,Balance,Status');
    for (final r in rows) {
      final desc = r.description.replaceAll('"', '""');
      buf.writeln(
        '${r.articleCode},"$desc",${r.sentQty},${r.soldQty},${r.adjustmentQty},${r.balanceQty},${r.status.name}',
      );
    }
    final safeName = '${shopName}_${branchName}_stock.csv'.replaceAll(
      RegExp(r'[^A-Za-z0-9_.-]'),
      '_',
    );
    await downloadCsvFile(safeName, buf.toString());
  }
}

/// Status filter dropdown used in the stock toolbar.
class _StatusFilterDropdown extends StatelessWidget {
  const _StatusFilterDropdown({required this.provider});

  final WholesaleStockProvider provider;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(DsRadius.md),
        border: Border.all(color: c.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<StockItemStatus?>(
          value: provider.statusFilter,
          dropdownColor: c.surface,
          borderRadius: BorderRadius.circular(DsRadius.lg),
          icon: Icon(
            RemixIcons.arrow_down_s_line,
            size: 18,
            color: c.textMuted,
          ),
          style: t.body.copyWith(fontSize: 13),
          hint: Text('All Status', style: t.bodyMuted),
          items: const [
            DropdownMenuItem(value: null, child: Text('All Status')),
            DropdownMenuItem(
              value: StockItemStatus.previousDelivery,
              child: Text('Previous Delivery'),
            ),
            DropdownMenuItem(
              value: StockItemStatus.mismatch,
              child: Text('Mismatch'),
            ),
            DropdownMenuItem(
              value: StockItemStatus.lowStock,
              child: Text('Low Stock'),
            ),
            DropdownMenuItem(
              value: StockItemStatus.outOfStock,
              child: Text('Out of Stock'),
            ),
            DropdownMenuItem(
              value: StockItemStatus.healthy,
              child: Text('Healthy'),
            ),
          ],
          onChanged: provider.setStatusFilter,
        ),
      ),
    );
  }
}
