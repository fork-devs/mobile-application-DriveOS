import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';

/// Searchable workshop customer directory backed by [GetCustomers] and
/// [CreateCustomer].
class CustomerDirectoryPage extends StatefulWidget {
  /// Optional injected [GetCustomers] use case for testing.
  final GetCustomers? getCustomers;

  /// Optional injected [CreateCustomer] use case for testing.
  final CreateCustomer? createCustomer;

  /// Creates a [CustomerDirectoryPage].
  const CustomerDirectoryPage({
    super.key,
    this.getCustomers,
    this.createCustomer,
  });

  @override
  State<CustomerDirectoryPage> createState() => _CustomerDirectoryPageState();
}

class _CustomerDirectoryPageState extends State<CustomerDirectoryPage> {
  late final GetCustomers _getCustomers;
  late final CreateCustomer _createCustomer;
  final _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  List<Customer> _customers = const [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _getCustomers = widget.getCustomers ?? getIt<GetCustomers>();
    _createCustomer = widget.createCustomer ?? getIt<CreateCustomer>();
    _loadCustomers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await _getCustomers();
      if (mounted) {
        setState(() {
          _customers = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  List<Customer> get _filteredCustomers {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _customers;
    return _customers
        .where(
          (c) =>
              c.fullName.toLowerCase().contains(q) ||
              c.docNumber.toLowerCase().contains(q) ||
              c.email.toLowerCase().contains(q),
        )
        .toList();
  }

  Future<void> _showCreateCustomerDialog() async {
    final loc = AppLocalizations.of(context);
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final docNumCtrl = TextEditingController();
    var docType = 'DNI';
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(loc.translate('add_customer')),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: docType,
                  items: const [
                    DropdownMenuItem(value: 'DNI', child: Text('DNI')),
                    DropdownMenuItem(value: 'RUC', child: Text('RUC')),
                    DropdownMenuItem(value: 'CE', child: Text('CE')),
                  ],
                  onChanged: (v) {
                    if (v != null) docType = v;
                  },
                  decoration: const InputDecoration(labelText: 'Document Type'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: docNumCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Document Number',
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(loc.translate('cancel')),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await _createCustomer(
                fullName: nameCtrl.text,
                email: emailCtrl.text,
                phone: phoneCtrl.text,
                docType: docType,
                docNumber: docNumCtrl.text,
              );
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
            },
            child: Text(loc.translate('save')),
          ),
        ],
      ),
    );

    if (created == true && mounted) {
      await _loadCustomers();
      if (mounted) {
        DriveOSToast.show(
          context,
          loc.translate('add_customer'),
          type: DriveOSToastType.success,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final filtered = _filteredCustomers;

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: DriveOSColors.primaryBlue,
        foregroundColor: Colors.white,
        onPressed: _showCreateCustomerDialog,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(loc.translate('add_customer')),
      ),
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: loc.translate('customer_directory_title'),
          subtitle: loc.translate('customer_directory_subtitle'),
          showBackButton: true,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _query = val),
                decoration: InputDecoration(
                  hintText: loc.translate('search_customers'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: DriveOSColors.borderSlate,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        children: [
                          DriveOSSkeletonBox(height: 76),
                          SizedBox(height: 12),
                          DriveOSSkeletonBox(height: 76),
                        ],
                      ),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: DriveOSColors.severityCrimson,
                              ),
                            ),
                          ),
                        )
                      : filtered.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const DriveOSEmptyStateIcon(
                                    icon: Icons.people_outline_rounded,
                                    color: DriveOSColors.primaryBlue,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    loc.translate('no_customers'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : DriveOSPullToRefresh(
                              onRefresh: _loadCustomers,
                              child: ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  100,
                                ),
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final customer = filtered[index];
                                  return DriveOSTactileCard(
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: DriveOSColors
                                              .primaryBlue
                                              .withValues(alpha: 0.12),
                                          child: Text(
                                            customer.fullName.isNotEmpty
                                                ? customer.fullName[0]
                                                    .toUpperCase()
                                                : '?',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: DriveOSColors.primaryBlue,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                customer.fullName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 15,
                                                  color: DriveOSColors
                                                      .graphiteText,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${customer.docType}: ${customer.docNumber} · ${customer.phone}',
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color:
                                                      DriveOSColors.graphiteText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
