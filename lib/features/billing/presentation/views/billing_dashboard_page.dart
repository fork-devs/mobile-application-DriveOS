import 'package:flutter/material.dart';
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
                                onRefresh: () =>
                                    vm.loadBillingData(widget.branchId),
                                onApprove: vm.approveQuote,
                                onCheckout: (quote) async {
                                  final result =
                                      await Navigator.of(context).push<bool>(
                                    MaterialPageRoute(
                                      builder: (_) => CheckoutVoucherPage(
                                        quote: quote,
                                        viewModel: vm,
                                      ),
                                    ),
                                  );
                                  if (result == true) {
                                    vm.loadBillingData(widget.branchId);
                                  }
                                },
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
    required this.onRefresh,
    required this.onApprove,
    required this.onCheckout,
  });

  final List<Quote> quotes;
  final Future<void> Function() onRefresh;
  final ValueChanged<String> onApprove;
  final ValueChanged<Quote> onCheckout;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    if (quotes.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DriveOSEmptyStateIcon(
              icon: Icons.request_quote_outlined,
              color: DriveOSColors.primaryBlue,
            ),
            const SizedBox(height: 14),
            Text(
              loc.translate('no_quotes'),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: DriveOSColors.graphiteText,
              ),
            ),
          ],
        ),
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
          return Container(
            key: Key('quote_card_${q.id}'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: DriveOSColors.borderSlate),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'S/ ${q.totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                    Text(
                      q.status,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: DriveOSColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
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
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DriveOSEmptyStateIcon(
              icon: Icons.receipt_long_outlined,
              color: DriveOSColors.secondaryTeal,
            ),
            const SizedBox(height: 14),
            Text(
              loc.translate('no_vouchers'),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: DriveOSColors.graphiteText,
              ),
            ),
          ],
        ),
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
          return DriveOSTactileCard(
            onTap: () => onTapVoucher(v),
            child: Container(
              key: Key('voucher_card_${v.id}'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DriveOSColors.borderSlate),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v.fiscalNumber ?? '${v.type} #${v.id}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          v.customerName,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: DriveOSColors.graphiteText
                                .withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'S/ ${v.totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                      Text(
                        v.status,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DriveOSColors.preventiveGreen,
                        ),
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
