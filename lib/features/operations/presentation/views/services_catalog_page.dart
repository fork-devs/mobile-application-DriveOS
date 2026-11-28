import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/operations/application/usecases/manage_services.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';

/// Workshop services catalog screen allowing admins to list, create, update,
/// and delete branch services and base pricing.
class ServicesCatalogPage extends StatefulWidget {
  /// Optional explicit branch identifier override.
  final String? branchId;

  /// Optional injected [ManageWorkshopServices] use case for testing.
  final ManageWorkshopServices? manageServices;

  /// Optional injected [SessionStorage] for testing.
  final SessionStorage? sessionStorage;

  /// Creates a [ServicesCatalogPage].
  const ServicesCatalogPage({
    super.key,
    this.branchId,
    this.manageServices,
    this.sessionStorage,
  });

  @override
  State<ServicesCatalogPage> createState() => _ServicesCatalogPageState();
}

class _ServicesCatalogPageState extends State<ServicesCatalogPage> {
  late final ManageWorkshopServices _manageServices;
  late final SessionStorage _sessionStorage;

  bool _isLoading = true;
  String? _errorMessage;
  List<WorkshopService> _services = const [];

  String get _effectiveBranchId {
    final explicit = widget.branchId;
    if (explicit != null && explicit.isNotEmpty) return explicit;
    return _sessionStorage.activeBranchId ?? '';
  }

  @override
  void initState() {
    super.initState();
    _manageServices = widget.manageServices ?? getIt<ManageWorkshopServices>();
    _sessionStorage = widget.sessionStorage ?? getIt<SessionStorage>();
    _loadServices();
  }

  Future<void> _loadServices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final branchId = _effectiveBranchId;
      final items = branchId.isEmpty
          ? const <WorkshopService>[]
          : await _manageServices.listByBranch(branchId);
      if (mounted) {
        setState(() {
          _services = items;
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

  Future<void> _showServiceDialog([WorkshopService? existing]) async {
    final loc = AppLocalizations.of(context);
    final nameController = TextEditingController(text: existing?.name ?? '');
    final priceController = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(2) : '',
    );
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          existing == null
              ? loc.translate('add_service')
              : loc.translate('edit_service'),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: loc.translate('service_name'),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: loc.translate('service_price'),
                ),
                validator: (v) {
                  final parsed = double.tryParse(v ?? '');
                  return parsed == null || parsed <= 0 ? 'Invalid price' : null;
                },
              ),
            ],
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
              final name = nameController.text.trim();
              final price = double.parse(priceController.text.trim());
              if (existing == null) {
                await _manageServices.create(
                  branchId: _effectiveBranchId,
                  name: name,
                  price: price,
                );
              } else {
                await _manageServices.update(
                  serviceId: existing.id,
                  name: name,
                  price: price,
                );
              }
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(true);
            },
            child: Text(loc.translate('save')),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      await _loadServices();
      if (mounted) {
        DriveOSToast.show(
          context,
          loc.translate('save'),
          type: DriveOSToastType.success,
        );
      }
    }
  }

  Future<void> _deleteService(WorkshopService service) async {
    await _manageServices.delete(service.id);
    if (mounted) {
      await _loadServices();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: DriveOSColors.primaryBlue,
        foregroundColor: Colors.white,
        onPressed: () => _showServiceDialog(),
        icon: const Icon(Icons.add_rounded),
        label: Text(loc.translate('add_service')),
      ),
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: loc.translate('services_catalog_title'),
          subtitle: loc.translate('services_catalog_subtitle'),
          showBackButton: true,
        ),
        body: _isLoading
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
                : _services.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const DriveOSEmptyStateIcon(
                              icon: Icons.build_circle_outlined,
                              color: DriveOSColors.primaryBlue,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              loc.translate('no_services'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: DriveOSColors.graphiteText,
                              ),
                            ),
                          ],
                        ),
                      )
                    : DriveOSPullToRefresh(
                        onRefresh: _loadServices,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                          itemCount: _services.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final service = _services[index];
                            return DriveOSTactileCard(
                              onTap: () => _showServiceDialog(service),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: DriveOSColors.primaryBlue
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.home_repair_service_outlined,
                                      color: DriveOSColors.primaryBlue,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          service.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                            color: DriveOSColors.graphiteText,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'S/ ${service.price.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: DriveOSColors.primaryBlue,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: DriveOSColors.severityCrimson,
                                    ),
                                    onPressed: () => _deleteService(service),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
      ),
    );
  }
}
