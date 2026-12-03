import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_floating_nav_bar.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_navy_banner_fallback.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/billing/domain/billing_domain.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';
import 'package:mobile_application_driveos/features/customer/presentation/controllers/customer_home_view_model.dart';
import 'package:mobile_application_driveos/features/customer/presentation/views/customer_schedule_appointment_page.dart';
import 'package:mobile_application_driveos/features/customer/presentation/views/customer_vehicle_detail_page.dart';
import 'package:mobile_application_driveos/features/customer/presentation/widgets/customer_analytics_charts.dart';
import 'package:mobile_application_driveos/features/customer/presentation/widgets/customer_booking_and_vehicle_sheets.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/work_order_detail_page.dart';

/// Self-service customer portal with summary analytics, vehicle management,
/// OBD-II live monitoring, appointment scheduling, read-only work orders, and
/// quote approvals/payments.
class CustomerHomePage extends StatefulWidget {
  /// Optional injected [CustomerHomeViewModel] for testing.
  final CustomerHomeViewModel? viewModel;

  /// Creates a [CustomerHomePage].
  const CustomerHomePage({super.key, this.viewModel});

  @override
  State<CustomerHomePage> createState() => _CustomerHomePageState();
}

class _CustomerHomePageState extends State<CustomerHomePage> {
  CustomerHomeViewModel? _viewModel;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel;
    } else if (getIt.isRegistered<CustomerHomeViewModel>()) {
      _viewModel = getIt<CustomerHomeViewModel>();
    }
    _viewModel?.load();
  }

  void _openWorkOrder(WorkOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            WorkOrderDetailPage(workOrderId: order.orderId, readOnly: true),
      ),
    );
  }

  void _openVehicleDetail(CustomerHomeViewModel vm, Vehicle vehicle) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CustomerVehicleDetailPage(vehicleId: vehicle.id, viewModel: vm),
      ),
    );
  }

  void _openScheduleAppointment(CustomerHomeViewModel vm) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerScheduleAppointmentPage(viewModel: vm),
      ),
    );
  }

  Future<void> _openAddVehicle(CustomerHomeViewModel vm) async {
    final created = await showCustomerAddVehicleSheet(context, vm);
    if (created != null && mounted) {
      DriveOSToast.show(
        context,
        'Vehicle ${created.plate} registered successfully.',
        type: DriveOSToastType.success,
      );
    }
  }

  Future<void> _handlePayQuote(CustomerHomeViewModel vm, Quote quote) async {
    final loc = AppLocalizations.of(context);
    final session = await vm.createMercadoPagoSession(quote);
    if (!mounted) return;

    if (session == null) {
      DriveOSToast.show(
        context,
        vm.errorMessage ?? loc.translate('mercadopago_session_error'),
        type: DriveOSToastType.error,
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(loc.translate('mercadopago_checkout_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${loc.translate('amount_due_label')}: S/ ${quote.totalAmount.toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('mercadopago_tap_hint'),
              style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            SelectableText(
              session.checkoutUrl,
              style: const TextStyle(
                fontSize: 11.5,
                color: DriveOSColors.primaryBlue,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(loc.translate('close')),
          ),
          FilledButton.icon(
            onPressed: () async {
              final uri = Uri.tryParse(session.checkoutUrl);
              var launched = false;
              if (uri != null) {
                try {
                  launched = await launchUrl(
                    uri,
                    mode: LaunchMode.externalApplication,
                  );
                } catch (_) {
                  launched = false;
                }
              }
              if (!dialogCtx.mounted) return;
              if (launched) {
                Navigator.of(dialogCtx).pop();
                await vm.load();
              } else if (mounted) {
                DriveOSToast.show(
                  context,
                  loc.translate('browser_open_error'),
                  type: DriveOSToastType.error,
                );
              }
            },
            onLongPress: () async {
              await Clipboard.setData(ClipboardData(text: session.checkoutUrl));
              if (!dialogCtx.mounted) return;
              Navigator.of(dialogCtx).pop();
              if (!mounted) return;
              DriveOSToast.show(
                context,
                loc.translate('mercadopago_link_copied'),
                type: DriveOSToastType.success,
              );
            },
            icon: const Icon(Icons.open_in_browser_rounded, size: 16),
            label: Text(loc.translate('open_in_browser')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final vm = _viewModel;

    return ListenableBuilder(
      listenable: vm ?? ValueNotifier<int>(0),
      builder: (context, _) {
        final hasVehicles = vm?.vehicles.isNotEmpty ?? false;
        final email = vm?.customerEmail ?? '';
        final headerTitle = switch (_selectedTab) {
          1 => loc.translate('customer_vehicles_tab'),
          2 => loc.translate('customer_appointments_tab'),
          3 => loc.translate('customer_orders_tab'),
          4 => loc.translate('customer_payments_tab'),
          _ => loc.translate('customer_portal_title'),
        };
        final headerSubtitle = switch (_selectedTab) {
          1 => loc.translate('customer_vehicles_header_sub'),
          2 => loc.translate('customer_appointments_header_sub'),
          3 => loc.translate('customer_orders_header_sub'),
          4 => loc.translate('customer_payments_header_sub'),
          _ => email.isNotEmpty ? email : null,
        };

        Widget? fab;
        if (vm != null && _selectedTab == 1) {
          fab = Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: DriveOSPrimaryPillButton(
              key: const Key('fab_customer_add_vehicle'),
              label: loc.translate('add_vehicle'),
              icon: Icons.add_rounded,
              onPressed: () => _openAddVehicle(vm),
            ),
          );
        } else if (vm != null && _selectedTab == 2 && hasVehicles) {
          fab = Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: DriveOSPrimaryPillButton(
              key: const Key('fab_customer_book'),
              label: loc.translate('book_appointment'),
              icon: Icons.calendar_today_rounded,
              onPressed: () => _openScheduleAppointment(vm),
            ),
          );
        }

        return Scaffold(
          extendBody: true,
          backgroundColor: DriveOSColors.warmNeutral,
          floatingActionButton: fab,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: headerTitle,
              subtitle: headerSubtitle,
              actions: [
                DriveOSProfileAvatarButton(
                  tooltip: loc.translate('profile_title'),
                ),
              ],
            ),
            body: DriveOSContentTransition(
              child:
                  (vm?.isLoading ?? false) &&
                      (vm?.workOrders.isEmpty ?? true) &&
                      (vm?.vehicles.isEmpty ?? true)
                  ? const DriveOSSkeletonDetail(
                      key: ValueKey('customer_skeleton'),
                    )
                  : IndexedStack(
                      key: const ValueKey('customer_tabs'),
                      index: _selectedTab,
                      children: [
                        _SummaryTab(
                          vm: vm,
                          onSelectTab: (tab) =>
                              setState(() => _selectedTab = tab),
                          onOpenWorkOrder: _openWorkOrder,
                          onApproveQuote: (q) => _approveQuote(vm, loc, q.id),
                          onRejectQuote: (q) => _rejectQuote(vm, loc, q.id),
                          onPayQuote: (q) => _handlePayQuote(vm!, q),
                        ),
                        _VehiclesTab(
                          vm: vm,
                          onOpenDetail: vm != null
                              ? (v) => _openVehicleDetail(vm, v)
                              : null,
                          onAddVehicle: vm != null
                              ? () => _openAddVehicle(vm)
                              : null,
                        ),
                        _AppointmentsTab(
                          vm: vm,
                          onSchedule: vm != null && hasVehicles
                              ? () => _openScheduleAppointment(vm)
                              : null,
                        ),
                        _OrdersTab(
                          orders: vm?.workOrders ?? const [],
                          vehicles: vm?.vehicles ?? const [],
                          onOpenOrder: _openWorkOrder,
                          onRefresh: () => vm?.load() ?? Future.value(),
                        ),
                        _QuotesTab(
                          vm: vm,
                          onApprove: (id) => _approveQuote(vm, loc, id),
                          onReject: (id) => _rejectQuote(vm, loc, id),
                          onPay: (q) => _handlePayQuote(vm!, q),
                        ),
                      ],
                    ),
            ),
          ),
          bottomNavigationBar: DriveOSFloatingNavBar(
            key: const Key('customer_navigation_bar'),
            selectedIndex: _selectedTab,
            onDestinationSelected: (index) =>
                setState(() => _selectedTab = index),
            items: [
              DriveOSNavItem(
                key: const Key('customer_nav_home'),
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: loc.translate('customer_home_tab'),
              ),
              DriveOSNavItem(
                key: const Key('customer_nav_vehicles'),
                icon: Icons.directions_car_outlined,
                selectedIcon: Icons.directions_car_rounded,
                label: loc.translate('customer_vehicles_tab'),
              ),
              DriveOSNavItem(
                key: const Key('customer_nav_appointments'),
                icon: Icons.calendar_today_outlined,
                selectedIcon: Icons.calendar_month_rounded,
                label: loc.translate('customer_appointments_tab'),
              ),
              DriveOSNavItem(
                key: const Key('customer_nav_orders'),
                icon: Icons.build_outlined,
                selectedIcon: Icons.build_rounded,
                label: loc.translate('customer_orders_tab'),
              ),
              DriveOSNavItem(
                key: const Key('customer_nav_quotes'),
                icon: Icons.receipt_long_outlined,
                selectedIcon: Icons.receipt_long_rounded,
                label: loc.translate('customer_payments_tab'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _approveQuote(
    CustomerHomeViewModel? vm,
    AppLocalizations loc,
    String id,
  ) async {
    final ok = await vm?.approveQuote(id) ?? false;
    if (ok && mounted) {
      DriveOSToast.show(
        context,
        loc.translate('approve_quote'),
        type: DriveOSToastType.success,
      );
    }
  }

  Future<void> _rejectQuote(
    CustomerHomeViewModel? vm,
    AppLocalizations loc,
    String id,
  ) async {
    final ok = await vm?.rejectQuote(id) ?? false;
    if (ok && mounted) {
      DriveOSToast.show(
        context,
        loc.translate('reject_quote'),
        type: DriveOSToastType.info,
      );
    }
  }
}

class _SummaryTab extends StatelessWidget {
  const _SummaryTab({
    required this.vm,
    required this.onSelectTab,
    required this.onOpenWorkOrder,
    required this.onApproveQuote,
    required this.onRejectQuote,
    required this.onPayQuote,
  });

  final CustomerHomeViewModel? vm;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<WorkOrder> onOpenWorkOrder;
  final ValueChanged<Quote> onApproveQuote;
  final ValueChanged<Quote> onRejectQuote;
  final ValueChanged<Quote> onPayQuote;

  @override
  Widget build(BuildContext context) {
    final summary = vm?.summary;
    final vehiclesCount =
        summary?.activeVehiclesCount ?? vm?.vehicles.length ?? 0;
    final dtcCount = vm?.totalDtcAlertsCount ?? 0;
    final activeOrders =
        vm?.workOrders
            .where((o) {
              final s = o.status.toUpperCase();
              return s != 'COMPLETED' && s != 'PAID' && s != 'CANCELLED';
            })
            .toList() ??
        const <WorkOrder>[];
    final activeOrdersCount =
        summary?.activeWorkOrdersCount ?? activeOrders.length;
    final pendingQuotes =
        vm?.quotes
            .where(
              (q) =>
                  q.status.toUpperCase() != 'CANCELED' &&
                  q.status.toUpperCase() != 'CANCELLED' &&
                  !(vm?.isQuotePaid(q) ?? false),
            )
            .toList() ??
        const <Quote>[];
    final pendingQuotesCount =
        summary?.pendingQuotesCount ?? pendingQuotes.length;

    final healthRatio = vm?.fleetHealthRatio ?? 1.0;
    final healthPercent = (healthRatio * 100).round();

    return DriveOSPullToRefresh(
      skeleton: const DriveOSSkeletonDetail(),
      onRefresh: () => vm?.load() ?? Future.value(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          _WelcomeHeroCard(
            email: vm?.customerEmail ?? '',
            healthPercent: healthPercent,
            healthRatio: healthRatio,
            dtcCount: dtcCount,
          ),
          if (dtcCount > 0) ...[
            const SizedBox(height: 12),
            DriveOSTactileCard(
              onTap: () => onSelectTab(1),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: DriveOSColors.severityCrimson.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: DriveOSColors.severityCrimson.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: DriveOSColors.severityCrimson,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$dtcCount active OBD-II DTC ${dtcCount == 1 ? 'alert' : 'alerts'} detected',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: DriveOSColors.severityCrimson,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: DriveOSColors.severityCrimson,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          CustomerFleetHealthRingChart(
            activeVehiclesCount: vehiclesCount,
            activeDtcAlertsCount: dtcCount,
            activeWorkOrdersCount: activeOrdersCount,
            pendingQuotesCount: pendingQuotesCount,
            healthRatioOverride: healthRatio,
          ),
          if (vm != null && vm!.workOrders.isNotEmpty) ...[
            const SizedBox(height: 14),
            CustomerWorkOrderSpendingChart(workOrders: vm!.workOrders),
          ],
          if (activeOrders.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              AppLocalizations.of(context).translate('workshop_progress_section'),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF64748B),
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 10),
            ...activeOrders.take(2).map(
                  (order) {
                    final vehicle = vm?.vehicles
                        .where((v) => v.id == order.vehicleId)
                        .firstOrNull;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _WorkOrderSummaryCard(
                        order: order,
                        vehicle: vehicle,
                        onTap: () => onOpenWorkOrder(order),
                      ),
                    );
                  },
                ),
          ],
          if (vm != null &&
              vm!.quotes.any(
                (q) =>
                    q.status.toUpperCase() == 'PENDING' ||
                    q.status.toUpperCase() == 'DRAFT' ||
                    vm!.canPayQuote(q),
              )) ...[
            const SizedBox(height: 14),
            Text(
              AppLocalizations.of(context).translate('pending_actions_section'),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF64748B),
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 10),
            ...vm!.quotes
                .where(
                  (q) =>
                      q.status.toUpperCase() == 'PENDING' ||
                      q.status.toUpperCase() == 'DRAFT' ||
                      vm!.canPayQuote(q),
                )
                .map(
                  (q) {
                    final order = vm!.workOrders
                        .where((o) => o.orderId == q.workOrderId)
                        .firstOrNull;
                    final vehicle = order == null
                        ? null
                        : vm!.vehicles
                              .where((v) => v.id == order.vehicleId)
                              .firstOrNull;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _CustomerQuoteCard(
                        quote: q,
                        workOrder: order,
                        vehicle: vehicle,
                        isPaid: vm!.isQuotePaid(q),
                        canApprove:
                            q.status.toUpperCase() == 'PENDING' ||
                            q.status.toUpperCase() == 'DRAFT',
                        canPay: vm!.canPayQuote(q),
                        isBusy: vm!.busyQuoteId == q.id,
                        isPaying: vm!.payingQuoteId == q.id,
                        onApprove: () => onApproveQuote(q),
                        onReject: () => onRejectQuote(q),
                        onPay: () => onPayQuote(q),
                      ),
                    );
                  },
                ),
          ],
        ],
      ),
    );
  }
}

class _WelcomeHeroCard extends StatelessWidget {
  final String email;
  final int healthPercent;
  final double healthRatio;
  final int dtcCount;

  const _WelcomeHeroCard({
    required this.email,
    required this.healthPercent,
    required this.healthRatio,
    required this.dtcCount,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final healthColor = dtcCount > 0
        ? DriveOSColors.severityAmber
        : DriveOSColors.secondaryTeal;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), DriveOSColors.primaryBlue],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: DriveOSColors.secondaryTeal.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: DriveOSColors.secondaryTeal.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  loc.translate('customer_welcome_badge'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${loc.translate('health_label')} $healthPercent%',
                style: TextStyle(
                  color: healthColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            loc.translate('customer_welcome_title'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              email,
              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: healthRatio,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(healthColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _VehiclesTab extends StatelessWidget {
  const _VehiclesTab({
    required this.vm,
    required this.onOpenDetail,
    required this.onAddVehicle,
  });

  final CustomerHomeViewModel? vm;
  final ValueChanged<Vehicle>? onOpenDetail;
  final VoidCallback? onAddVehicle;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final vehicles = vm?.vehicles ?? const <Vehicle>[];
    final Widget content;
    if (vehicles.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          _CustomerMessageCard(
            icon: Icons.directions_car_outlined,
            color: DriveOSColors.primaryBlue,
            title: loc.translate('customer_no_vehicles'),
            subtitle: loc.translate('no_vehicles_subtitle'),
            actionLabel: onAddVehicle != null
                ? loc.translate('register_vehicle')
                : null,
            onAction: onAddVehicle,
          ),
        ],
      );
    } else {
      content = ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        itemCount: vehicles.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final v = vehicles[index];
          final hasImage = v.imageUrl != null && v.imageUrl!.isNotEmpty;
          final alerts = vm?.dtcAlertsForVehicle(v.id) ?? const <DtcAlert>[];

          return DriveOSTactileCard(
            key: Key('vehicle_card_${v.id}'),
            onTap: onOpenDetail != null ? () => onOpenDetail!(v) : null,
            child: Container(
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
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: hasImage
                          ? Image.network(
                              v.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const DriveOSNavyBannerFallback(
                                    watermarkIcon: Icons.directions_car_rounded,
                                  ),
                            )
                          : const DriveOSNavyBannerFallback(
                              watermarkIcon: Icons.directions_car_rounded,
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${v.brand} ${v.model} (${v.year})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: DriveOSColors.warmNeutral,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: DriveOSColors.borderSlate,
                                ),
                              ),
                              child: Text(
                                v.plate,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'monospace',
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    (alerts.isNotEmpty
                                            ? DriveOSColors.severityCrimson
                                            : DriveOSColors.secondaryTeal)
                                        .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                alerts.isNotEmpty
                                    ? '${alerts.length} DTC'
                                    : 'OBD-II OK',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: alerts.isNotEmpty
                                      ? DriveOSColors.severityCrimson
                                      : DriveOSColors.secondaryTeal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return DriveOSPullToRefresh(
      skeleton: const DriveOSSkeletonDetail(),
      onRefresh: () => vm?.load() ?? Future.value(),
      child: content,
    );
  }
}

class _AppointmentsTab extends StatelessWidget {
  const _AppointmentsTab({required this.vm, required this.onSchedule});

  final CustomerHomeViewModel? vm;
  final VoidCallback? onSchedule;

  @override
  Widget build(BuildContext context) {
    final appointments = vm?.appointments ?? const <Appointment>[];
    final Widget content;
    if (appointments.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          _CustomerMessageCard(
            icon: Icons.calendar_today_outlined,
            color: DriveOSColors.primaryBlue,
            title: AppLocalizations.of(context).translate('no_appointments_customer'),
            subtitle: AppLocalizations.of(context).translate('no_appointments_customer_sub'),
            actionLabel: onSchedule != null
                ? AppLocalizations.of(context).translate('schedule_appointment')
                : null,
            onAction: onSchedule,
          ),
        ],
      );
    } else {
      content = ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        itemCount: appointments.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final apt = appointments[index];
          final branch = vm?.branches
              .where((b) => b.branchId == apt.branchId)
              .firstOrNull;
          final vehicle = vm?.vehicles
              .where((v) => v.id == apt.vehicleId)
              .firstOrNull;
          return CustomerUpcomingAppointmentCard(
            appointment: apt,
            branch: branch,
            vehicle: vehicle,
          );
        },
      );
    }

    return DriveOSPullToRefresh(
      skeleton: const DriveOSSkeletonDetail(),
      onRefresh: () => vm?.load() ?? Future.value(),
      child: content,
    );
  }
}

class _OrdersTab extends StatelessWidget {
  const _OrdersTab({
    required this.orders,
    required this.vehicles,
    required this.onOpenOrder,
    required this.onRefresh,
  });

  final List<WorkOrder> orders;
  final List<Vehicle> vehicles;
  final ValueChanged<WorkOrder> onOpenOrder;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final Widget content;
    if (orders.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          _CustomerMessageCard(
            icon: Icons.build_outlined,
            color: DriveOSColors.secondaryTeal,
            title: loc.translate('customer_no_orders'),
            subtitle: loc.translate('no_orders_customer_sub'),
          ),
        ],
      );
    } else {
      content = ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        itemCount: orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final order = orders[index];
          final vehicle = vehicles
              .where((v) => v.id == order.vehicleId)
              .firstOrNull;
          return _WorkOrderSummaryCard(
            order: order,
            vehicle: vehicle,
            onTap: () => onOpenOrder(order),
          );
        },
      );
    }

    return DriveOSPullToRefresh(
      skeleton: const DriveOSSkeletonDetail(),
      onRefresh: onRefresh,
      child: content,
    );
  }
}

class _WorkOrderSummaryCard extends StatelessWidget {
  final WorkOrder order;
  final Vehicle? vehicle;
  final VoidCallback onTap;

  const _WorkOrderSummaryCard({
    required this.order,
    this.vehicle,
    required this.onTap,
  });

  static Color _statusColor(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'CLOSED' || 'PAID' => DriveOSColors.preventiveGreen,
      'IN_PROGRESS' || 'DIAGNOSIS' || 'IN_DIAGNOSIS' =>
        DriveOSColors.primaryBlue,
      'WAITING_PARTS' || 'PENDING' || 'OPEN' || 'RECEIVED' =>
        DriveOSColors.severityAmber,
      _ => DriveOSColors.secondaryTeal,
    };
  }

  static double _progressForStatus(String status) {
    return switch (status.toUpperCase()) {
      'DELIVERED' || 'COMPLETED' || 'CLOSED' || 'PAID' => 1.0,
      'READY' => 0.9,
      'IN_QUALITY_CONTROL' => 0.75,
      'IN_PROGRESS' || 'DIAGNOSIS' || 'IN_DIAGNOSIS' => 0.5,
      'QUOTED' || 'APPROVED' => 0.25,
      _ => 0.0,
    };
  }

  static String _statusLabel(AppLocalizations loc, String status) {
    return switch (status.toUpperCase()) {
      'OPEN' => loc.translate('status_open'),
      'RECEIVED' => loc.translate('status_received'),
      'IN_DIAGNOSIS' || 'DIAGNOSIS' => loc.translate('status_in_diagnosis'),
      'QUOTED' => loc.translate('status_quoted'),
      'APPROVED' => loc.translate('status_approved'),
      'IN_PROGRESS' => loc.translate('status_in_progress'),
      'IN_QUALITY_CONTROL' => loc.translate('status_quality_control'),
      'READY' => loc.translate('status_ready'),
      'COMPLETED' => loc.translate('status_completed'),
      'PAID' => loc.translate('status_paid'),
      'DELIVERED' => loc.translate('status_delivered'),
      'CLOSED' => loc.translate('status_closed'),
      'CANCELED' || 'CANCELLED' => loc.translate('status_canceled'),
      'REJECTED' => loc.translate('status_rejected'),
      _ => status
          .split('_')
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
          .join(' '),
    };
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final statusColor = _statusColor(order.status);
    final itemsTotal = order.items.fold<double>(
      0.0,
      (sum, item) => sum + item.laborPrice,
    );
    final totalAmount = order.totalAmount ?? itemsTotal;
    final progress = _progressForStatus(order.status);
    final openedLabel = order.openedAt != null
        ? DateFormat('d MMM, HH:mm').format(order.openedAt!.toLocal())
        : null;
    final displayTitle = (order.title != null && order.title!.trim().isNotEmpty)
        ? order.title!.trim()
        : ((order.customerConcern != null &&
                  order.customerConcern!.trim().isNotEmpty)
              ? order.customerConcern!.trim()
              : order.number);
    final vehicleTitle = vehicle != null
        ? '${vehicle!.brand} ${vehicle!.model}'.trim()
        : '';
    final vehiclePlate = vehicle?.plate ?? '';

    return DriveOSTactileCard(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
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
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (displayTitle != order.number)
                        Text(
                          order.number,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(22),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel(loc, order.status),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            if (vehicleTitle.isNotEmpty || vehiclePlate.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      vehicleTitle.isNotEmpty ? vehicleTitle : 'Vehicle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                  ),
                  if (vehiclePlate.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: DriveOSColors.warmNeutral,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: DriveOSColors.borderSlate),
                      ),
                      child: Text(
                        vehiclePlate,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'monospace',
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (order.diagnosis != null && order.diagnosis!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                order.diagnosis!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
            if (openedLabel != null) ...[
              const SizedBox(height: 6),
              Text(
                openedLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: const Color(0xFFF1F5F9),
                valueColor: AlwaysStoppedAnimation<Color>(
                  progress >= 1.0
                      ? DriveOSColors.preventiveGreen
                      : DriveOSColors.primaryBlue,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'S/ ${NumberFormat('#,##0.00', 'en_US').format(totalAmount)}',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: DriveOSColors.primaryBlue,
                    letterSpacing: -0.2,
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: Color(0xFF94A3B8),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuotesTab extends StatelessWidget {
  const _QuotesTab({
    required this.vm,
    required this.onApprove,
    required this.onReject,
    required this.onPay,
  });

  final CustomerHomeViewModel? vm;
  final ValueChanged<String> onApprove;
  final ValueChanged<String> onReject;
  final ValueChanged<Quote> onPay;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final quotes = vm?.quotes ?? const <Quote>[];
    final Widget content;
    if (quotes.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          _CustomerMessageCard(
            icon: Icons.receipt_long_outlined,
            color: DriveOSColors.severityAmber,
            title: loc.translate('customer_no_quotes'),
            subtitle: loc.translate('no_quotes_customer_sub'),
          ),
        ],
      );
    } else {
      content = ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        itemCount: quotes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final q = quotes[index];
          final upperStatus = q.status.toUpperCase();
          final order = vm?.workOrders
              .where((o) => o.orderId == q.workOrderId)
              .firstOrNull;
          final vehicle = order == null
              ? null
              : vm?.vehicles.where((v) => v.id == order.vehicleId).firstOrNull;
          return _CustomerQuoteCard(
            quote: q,
            workOrder: order,
            vehicle: vehicle,
            isPaid: vm?.isQuotePaid(q) ?? false,
            canApprove: upperStatus == 'PENDING' || upperStatus == 'DRAFT',
            canPay: vm?.canPayQuote(q) ?? false,
            isBusy: vm?.busyQuoteId == q.id,
            isPaying: vm?.payingQuoteId == q.id,
            onApprove: () => onApprove(q.id),
            onReject: () => onReject(q.id),
            onPay: () => onPay(q),
          );
        },
      );
    }

    return DriveOSPullToRefresh(
      skeleton: const DriveOSSkeletonDetail(),
      onRefresh: () => vm?.load() ?? Future.value(),
      child: content,
    );
  }
}

class _CustomerQuoteCard extends StatelessWidget {
  final Quote quote;
  final WorkOrder? workOrder;
  final Vehicle? vehicle;
  final bool isPaid;
  final bool canApprove;
  final bool canPay;
  final bool isBusy;
  final bool isPaying;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onPay;

  const _CustomerQuoteCard({
    required this.quote,
    this.workOrder,
    this.vehicle,
    required this.isPaid,
    required this.canApprove,
    required this.canPay,
    required this.isBusy,
    required this.isPaying,
    required this.onApprove,
    required this.onReject,
    required this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final upper = quote.status.toUpperCase();
    final Color statusColor;
    final String statusLabel;
    if (isPaid) {
      statusColor = DriveOSColors.primaryBlue;
      statusLabel = loc.translate('status_paid');
    } else if (upper == 'APPROVED') {
      statusColor = DriveOSColors.preventiveGreen;
      statusLabel = loc.translate('status_approved');
    } else if (upper == 'CANCELED' || upper == 'CANCELLED') {
      statusColor = DriveOSColors.severityCrimson;
      statusLabel = loc.translate('status_canceled');
    } else {
      statusColor = DriveOSColors.severityAmber;
      statusLabel = upper;
    }

    final plateBadge = (vehicle != null && vehicle!.plate.isNotEmpty)
        ? vehicle!.plate
        : (workOrder?.number ?? 'QUOTE');
    final headerTitle = (workOrder?.title != null &&
            workOrder!.title!.trim().isNotEmpty)
        ? workOrder!.title!.trim()
        : (vehicle != null
              ? '${vehicle!.brand} ${vehicle!.model}'.trim()
              : loc.translate('service_quote_fallback'));

    return Container(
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: DriveOSColors.primaryBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  plateBadge,
                  style: const TextStyle(
                    color: DriveOSColors.primaryBlue,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  headerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          if (quote.items.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DriveOSColors.warmNeutral,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: quote.items.take(4).map((item) {
                  final qty = item.quantity == item.quantity.roundToDouble()
                      ? item.quantity.toInt().toString()
                      : item.quantity.toStringAsFixed(1);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$qty× ${item.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'S/ ${item.total.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: DriveOSColors.graphiteText.withValues(
                              alpha: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            if (quote.items.length > 4)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '+${quote.items.length - 4} more items',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: DriveOSColors.graphiteText.withValues(alpha: 0.6),
                  ),
                ),
              ),
          ],
          if (quote.notes != null && quote.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              quote.notes!.trim(),
              style: TextStyle(
                fontSize: 12.5,
                color: DriveOSColors.graphiteText.withValues(alpha: 0.7),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (quote.discountPercentage > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: DriveOSColors.secondaryTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '-${quote.discountPercentage.toStringAsFixed(0)}% disc.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: DriveOSColors.secondaryTeal,
                    ),
                  ),
                )
              else
                Text(
                  '${quote.items.length} ${quote.items.length == 1 ? 'item' : 'items'}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DriveOSColors.graphiteText.withValues(alpha: 0.65),
                  ),
                ),
              const Spacer(),
              Text(
                'S/ ${NumberFormat('#,##0.00', 'en_US').format(quote.totalAmount)}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
            ],
          ),
          if (canApprove) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isBusy ? null : onReject,
                    child: Text(loc.translate('reject_quote')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: isBusy ? null : onApprove,
                    child: Text(loc.translate('approve_quote')),
                  ),
                ),
              ],
            ),
          ] else if (canPay) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: isPaying ? null : onPay,
                icon: isPaying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.payment_rounded, size: 18),
                label: Text(loc.translate('pay_with_mercadopago')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomerMessageCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _CustomerMessageCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DriveOSColors.borderSlate),
      ),
      child: Column(
        children: [
          DriveOSEmptyStateIcon(icon: icon, color: color),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: DriveOSColors.graphiteText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF64748B),
              height: 1.4,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            DriveOSPrimaryPillButton(
              label: actionLabel!,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
