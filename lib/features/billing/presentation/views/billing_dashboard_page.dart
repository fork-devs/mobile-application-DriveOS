import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_kanban_tab_bar.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/billing/domain/billing_domain.dart';
import 'package:mobile_application_driveos/features/billing/presentation/controllers/billing_view_model.dart';
import 'package:mobile_application_driveos/features/billing/presentation/views/checkout_voucher_page.dart';
import 'package:mobile_application_driveos/features/billing/presentation/views/voucher_detail_page.dart';

/// Workshop billing dashboard for budget quotes and SUNAT vouchers.
class BillingDashboardPage extends StatefulWidget {
  /// Optional explicit branch identifier override.
  final String? branchId;

  /// Optional injected [BillingViewModel] for testing.
  final BillingViewModel? viewModel;

  /// Creates a [BillingDashboardPage].
  const BillingDashboardPage({
    super.key,
    this.branchId,
    this.viewModel,
  });

  @override
  State<BillingDashboardPage> createState() => _BillingDashboardPageState();
}

class _BillingDashboardPageState extends State<BillingDashboardPage>
    with SingleTickerProviderStateMixin {
  late final BillingViewModel _viewModel;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _viewModel = widget.viewModel ?? getIt<BillingViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.loadBillingData(widget.branchId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openCheckout(BillingViewModel vm, Quote quote) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CheckoutVoucherPage(quote: quote, viewModel: vm),
      ),
    );
    if (result == true) {
      vm.loadBillingData(widget.branchId);
    }
  }

  Future<void> _openQuoteDetail(BillingViewModel vm, Quote quote) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => _QuoteDetailSheet(
        quote: quote,
        orderLabel: vm.resolveWorkOrderLabel(quote.workOrderId),
        onSync: () async {
          final ok = await vm.syncQuote(quote.id);
          if (!sheetCtx.mounted) return;
          Navigator.of(sheetCtx).pop();
          if (mounted) {
            DriveOSToast.show(
              context,
              ok
                  ? 'Quote synchronized with work order.'
                  : (vm.errorMessage ?? 'Could not sync quote'),
              type: ok ? DriveOSToastType.success : DriveOSToastType.error,
            );
          }
        },
        onEdit: () {
          Navigator.of(sheetCtx).pop();
          _openEditQuoteSheet(vm, quote);
        },
        onApprove: () async {
          final ok = await vm.approveQuote(quote.id);
          if (!sheetCtx.mounted) return;
          Navigator.of(sheetCtx).pop();
          if (mounted) {
            DriveOSToast.show(
              context,
              ok
                  ? 'Quote approved.'
                  : (vm.errorMessage ?? 'Could not approve quote'),
              type: ok ? DriveOSToastType.success : DriveOSToastType.error,
            );
          }
        },
        onCheckout: () {
          Navigator.of(sheetCtx).pop();
          _openCheckout(vm, quote);
        },
        onCancel: () async {
          final confirmed = await _confirmCancelQuote(quote);
          if (confirmed != true) return;
          final ok = await vm.cancelQuote(quote.id);
          if (!sheetCtx.mounted) return;
          Navigator.of(sheetCtx).pop();
          if (mounted) {
            DriveOSToast.show(
              context,
              ok
                  ? 'Quote canceled.'
                  : (vm.errorMessage ?? 'Could not cancel quote'),
              type: ok ? DriveOSToastType.success : DriveOSToastType.error,
            );
          }
        },
      ),
    );
  }

  Future<void> _openEditQuoteSheet(BillingViewModel vm, Quote quote) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditQuoteSheet(quote: quote, viewModel: vm),
    );
    if (updated == true && mounted) {
      DriveOSToast.show(
        context,
        'Quote updated.',
        type: DriveOSToastType.success,
      );
    }
  }

  Future<bool?> _confirmCancelQuote(Quote quote) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Cancel quote?',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: DriveOSColors.graphiteText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Quote for S/ ${quote.totalAmount.toStringAsFixed(2)} will be marked as canceled.',
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Keep'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: DriveOSColors.severityCrimson,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Cancel quote'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('billing_title'),
              showBackButton: true,
            ),
            body: Column(
              children: [
                DriveOSKanbanTabBar(
                  controller: _tabController,
                  tabs: [
                    DriveOSKanbanTabItem(
                      label: loc.translate('quotes_tab'),
                      count: vm.quotes.length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('vouchers_tab'),
                      count: vm.vouchers.length,
                    ),
                  ],
                ),
                if (vm.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: AuthErrorBanner(message: vm.errorMessage!),
                  ),
                Expanded(
                  child: DriveOSContentTransition(
                    child: vm.isLoading &&
                            vm.quotes.isEmpty &&
                            vm.vouchers.isEmpty
                        ? const DriveOSSkeletonCardList(
                            key: ValueKey('billing_skeleton'),
                          )
                        : TabBarView(
                            key: const ValueKey('billing_tabs'),
                            controller: _tabController,
                            children: [
                              _QuotesList(
                                quotes: vm.quotes,
                                resolveOrderLabel: vm.resolveWorkOrderLabel,
                                onRefresh: () =>
                                    vm.loadBillingData(widget.branchId),
                                onTapQuote: (q) => _openQuoteDetail(vm, q),
                                onApprove: vm.approveQuote,
                                onCheckout: (q) => _openCheckout(vm, q),
                              ),
                              _VouchersList(
                                vouchers: vm.vouchers,
                                onRefresh: () =>
                                    vm.loadBillingData(widget.branchId),
                                onTapVoucher: (voucher) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => VoucherDetailPage(
                                        voucher: voucher,
                                        viewModel: vm,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuotesList extends StatelessWidget {
  const _QuotesList({
    required this.quotes,
    required this.resolveOrderLabel,
    required this.onRefresh,
    required this.onTapQuote,
    required this.onApprove,
    required this.onCheckout,
  });

  final List<Quote> quotes;
  final String Function(String workOrderId) resolveOrderLabel;
  final Future<void> Function() onRefresh;
  final ValueChanged<Quote> onTapQuote;
  final ValueChanged<String> onApprove;
  final ValueChanged<Quote> onCheckout;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');

    if (quotes.isEmpty) {
      return _BillingEmptyState(
        icon: Icons.request_quote_outlined,
        title: loc.translate('no_quotes'),
        subtitle: 'Pull down to refresh or send a quote from a work order',
        onRefresh: onRefresh,
      );
    }

    return DriveOSPullToRefresh(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: quotes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final q = quotes[index];
          final status = q.status.toUpperCase();
          final orderLabel = resolveOrderLabel(q.workOrderId);
          final hasDiscount = q.discountPercentage > 0;

          return DriveOSTactileCard(
            onTap: () => onTapQuote(q),
            child: Container(
              key: Key('quote_card_${q.id}'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: DriveOSColors.borderSlate),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.035),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          orderLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _BillingStatusPill(status: status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        'S/ ${q.totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                      if (hasDiscount) ...[
                        const SizedBox(width: 8),
                        Text(
                          'Subtotal S/ ${q.subtotalAmount.toStringAsFixed(2)} · -${q.discountPercentage.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _MetaBadge(
                        icon: Icons.list_alt_rounded,
                        text:
                            '${q.items.length} ${q.items.length == 1 ? 'item' : 'items'}',
                      ),
                      if (q.createdAt != null)
                        _MetaBadge(
                          icon: Icons.schedule_rounded,
                          text: dateFmt.format(q.createdAt!.toLocal()),
                        ),
                    ],
                  ),
                  if (q.notes != null && q.notes!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      q.notes!.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                  if (status == 'PENDING' || status == 'APPROVED') ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (status == 'PENDING')
                          OutlinedButton(
                            onPressed: () => onApprove(q.id),
                            child: Text(loc.translate('approve_quote')),
                          ),
                        if (status == 'APPROVED')
                          FilledButton(
                            key: Key('btn_issue_voucher_${q.id}'),
                            onPressed: () => onCheckout(q),
                            child: Text(loc.translate('issue_voucher')),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _VouchersList extends StatelessWidget {
  const _VouchersList({
    required this.vouchers,
    required this.onRefresh,
    required this.onTapVoucher,
  });

  final List<Voucher> vouchers;
  final Future<void> Function() onRefresh;
  final ValueChanged<Voucher> onTapVoucher;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    if (vouchers.isEmpty) {
      return _BillingEmptyState(
        icon: Icons.receipt_long_outlined,
        title: loc.translate('no_vouchers'),
        subtitle: 'Pull down to refresh or issue one from an approved quote',
        onRefresh: onRefresh,
      );
    }

    return DriveOSPullToRefresh(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: vouchers.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final v = vouchers[index];
          final hasBalance = v.balance > 0.01;
          final hasPdf = v.pdfUrl != null && v.pdfUrl!.isNotEmpty;

          return DriveOSTactileCard(
            onTap: () => onTapVoucher(v),
            child: Container(
              key: Key('voucher_card_${v.id}'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: DriveOSColors.borderSlate),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.035),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          v.fiscalNumber ?? '${v.type} #${v.id}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: DriveOSColors.primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _BillingStatusPill(status: v.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: DriveOSColors.graphiteText,
                              ),
                            ),
                            if (v.customerDocumentNumber.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${v.customerDocumentType}: ${v.customerDocumentNumber}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'S/ ${v.totalAmount.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                          if (hasBalance)
                            Text(
                              'Balance S/ ${v.balance.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFD97706),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _MetaBadge(
                        icon: Icons.payments_outlined,
                        text: 'Paid S/ ${v.totalPaid.toStringAsFixed(2)}',
                      ),
                      const Spacer(),
                      if (hasPdf)
                        const _MetaBadge(
                          icon: Icons.picture_as_pdf_outlined,
                          text: 'PDF',
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BillingEmptyState extends StatelessWidget {
  const _BillingEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onRefresh,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return DriveOSPullToRefresh(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 96),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DriveOSEmptyStateIcon(icon: icon),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BillingStatusPill extends StatelessWidget {
  const _BillingStatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final upper = status.toUpperCase();
    final color = switch (upper) {
      'PAID' || 'APPROVED' => DriveOSColors.preventiveGreen,
      'VOIDED' || 'CANCELED' || 'CANCELLED' || 'REJECTED' =>
        DriveOSColors.severityCrimson,
      _ => const Color(0xFFD97706),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        upper,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: const Color(0xFF64748B)),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _QuoteDetailSheet extends StatelessWidget {
  const _QuoteDetailSheet({
    required this.quote,
    required this.orderLabel,
    required this.onSync,
    required this.onEdit,
    required this.onApprove,
    required this.onCheckout,
    required this.onCancel,
  });

  final Quote quote;
  final String orderLabel;
  final VoidCallback onSync;
  final VoidCallback onEdit;
  final VoidCallback onApprove;
  final VoidCallback onCheckout;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final status = quote.status.toUpperCase();
    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');
    final isPending = status == 'PENDING';
    final isApproved = status == 'APPROVED';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      orderLabel,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                  ),
                  _BillingStatusPill(status: status),
                ],
              ),
              if (quote.createdAt != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Created ${dateFmt.format(quote.createdAt!.toLocal())}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
              if (quote.notes != null && quote.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DriveOSColors.warmNeutral,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    quote.notes!.trim(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: DriveOSColors.graphiteText,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'QUOTE ITEMS (${quote.items.length})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 8),
              if (quote.items.isEmpty)
                const Text(
                  'No itemized breakdown returned for this quote.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                )
              else
                ...quote.items.map(
                  (item) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DriveOSColors.warmNeutral,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: DriveOSColors.graphiteText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item.type} · ${item.quantity.toStringAsFixed(0)} × S/ ${item.unitPrice.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'S/ ${item.total.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const Divider(height: 22),
              _AmountRow(
                label: 'Subtotal',
                value: 'S/ ${quote.subtotalAmount.toStringAsFixed(2)}',
              ),
              const SizedBox(height: 4),
              _AmountRow(
                label:
                    'Discount (${quote.discountPercentage.toStringAsFixed(1)}%)',
                value:
                    '-S/ ${(quote.subtotalAmount - quote.totalAmount).clamp(0, double.infinity).toStringAsFixed(2)}',
              ),
              const SizedBox(height: 6),
              _AmountRow(
                label: 'Total',
                value: 'S/ ${quote.totalAmount.toStringAsFixed(2)}',
                isTotal: true,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (isPending) ...[
                    OutlinedButton.icon(
                      onPressed: onSync,
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: const Text('Sync items'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit discount'),
                    ),
                    FilledButton.icon(
                      onPressed: onApprove,
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: const Text('Approve'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DriveOSColors.severityCrimson,
                      ),
                      onPressed: onCancel,
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Cancel'),
                    ),
                  ],
                  if (isApproved)
                    FilledButton.icon(
                      onPressed: onCheckout,
                      icon: const Icon(Icons.receipt_long_rounded, size: 16),
                      label: const Text('Issue voucher'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.value,
    this.isTotal = false,
  });

  final String label;
  final String value;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isTotal ? 15 : 13,
            fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
            color: isTotal
                ? DriveOSColors.graphiteText
                : const Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isTotal ? 18 : 13.5,
            fontWeight: FontWeight.w800,
            color: isTotal
                ? DriveOSColors.primaryBlue
                : DriveOSColors.graphiteText,
          ),
        ),
      ],
    );
  }
}

class _EditQuoteSheet extends StatefulWidget {
  const _EditQuoteSheet({required this.quote, required this.viewModel});

  final Quote quote;
  final BillingViewModel viewModel;

  @override
  State<_EditQuoteSheet> createState() => _EditQuoteSheetState();
}

class _EditQuoteSheetState extends State<_EditQuoteSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _discountCtrl;
  late final TextEditingController _notesCtrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _discountCtrl = TextEditingController(
      text: widget.quote.discountPercentage.toStringAsFixed(0),
    );
    _notesCtrl = TextEditingController(text: widget.quote.notes ?? '');
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    final discount = double.tryParse(_discountCtrl.text.trim()) ?? 0;
    final ok = await widget.viewModel.updateQuote(
      quoteId: widget.quote.id,
      discountPercentage: discount,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _isSaving = false);
      DriveOSToast.show(
        context,
        widget.viewModel.errorMessage ?? 'Could not update quote',
        type: DriveOSToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Edit Quote',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _discountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: authInputDecoration(
                  hintText: '0 to 100',
                  prefixIcon: Icons.percent_rounded,
                ).copyWith(labelText: 'Discount (%)'),
                validator: (v) {
                  final parsed = double.tryParse(v?.trim() ?? '');
                  if (parsed == null || parsed < 0 || parsed > 100) {
                    return 'Enter 0 - 100';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 3,
                decoration: authInputDecoration(
                  hintText: 'Optional customer notes',
                  prefixIcon: Icons.notes_rounded,
                ).copyWith(labelText: 'Notes (Optional)'),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _isSaving ? null : _submit,
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Save'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
