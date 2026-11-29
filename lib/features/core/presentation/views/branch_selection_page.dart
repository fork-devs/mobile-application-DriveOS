import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/auth/mobile_role_scope.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/core/presentation/controllers/branch_selection_view_model.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/branch_cover_picker.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/branch_list_card.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/branch_location_picker.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/branch_map_view.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';

/// Multi-branch selector featuring animated MapLibre pins and a list/map toggle.
class BranchSelectionPage extends StatefulWidget {
  /// Optional injected [BranchSelectionViewModel] for testing.
  final BranchSelectionViewModel? viewModel;

  /// Whether to open on the interactive map view initially.
  final bool initialShowMap;

  /// Creates a [BranchSelectionPage].
  const BranchSelectionPage({
    super.key,
    this.viewModel,
    this.initialShowMap = true,
  });

  @override
  State<BranchSelectionPage> createState() => _BranchSelectionPageState();
}

class _BranchSelectionPageState extends State<BranchSelectionPage> {
  late final BranchSelectionViewModel _viewModel;
  late bool _showMap = widget.initialShowMap;
  bool _isAutoEntering = false;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<BranchSelectionViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initBranches());
  }

  Future<void> _initBranches() async {
    await _viewModel.loadBranches();
    if (!mounted) return;
    if (_roleScope == MobileRoleScope.technician &&
        _viewModel.branches.length == 1) {
      setState(() => _isAutoEntering = true);
      await _onBranchSelected(_viewModel.branches.first);
    }
  }

  MobileRoleScope get _roleScope {
    if (getIt.isRegistered<SessionStorage>()) {
      return RoleRouter.resolveScopeOrNull(getIt<SessionStorage>().roles) ??
          MobileRoleScope.technician;
    }
    return MobileRoleScope.technician;
  }

  Future<void> _onBranchSelected(Branch branch) async {
    final success = await _viewModel.selectBranch(branch);
    if (success && mounted) {
      context.go('/main');
    }
  }

  void _showBranchFormModal(
    BuildContext context, {
    required String workshopId,
    Branch? existingBranch,
  }) {
    final loc = AppLocalizations.of(context);
    final isEditing = existingBranch != null;
    final codeController =
        TextEditingController(text: existingBranch?.code ?? '');
    final nameController =
        TextEditingController(text: existingBranch?.name ?? '');
    final addressController =
        TextEditingController(text: existingBranch?.address ?? '');
    final phoneController =
        TextEditingController(text: existingBranch?.phone ?? '');
    final formKey = GlobalKey<FormState>();

    double? pickedLat = existingBranch?.latitude;
    double? pickedLng = existingBranch?.longitude;
    String? bannerFilePath;
    var isSaving = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isEditing
                                  ? loc.translate('edit_branch')
                                  : loc.translate('new_branch'),
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: DriveOSColors.graphiteText,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      BranchCoverPicker(
                        initialImageUrl: existingBranch?.bannerImageUrl,
                        onFilePathChanged: (path) => bannerFilePath = path,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: nameController,
                        decoration: authInputDecoration(
                          hintText: loc.translate('branch_name'),
                          prefixIcon: Icons.storefront_outlined,
                        ).copyWith(labelText: loc.translate('branch_name')),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: codeController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: authInputDecoration(
                          hintText: loc.translate('branch_code'),
                          prefixIcon: Icons.qr_code_rounded,
                        ).copyWith(labelText: loc.translate('branch_code')),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: addressController,
                        decoration: authInputDecoration(
                          hintText: loc.translate('branch_address'),
                          prefixIcon: Icons.location_on_outlined,
                        ).copyWith(labelText: loc.translate('branch_address')),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: authInputDecoration(
                          hintText: loc.translate('branch_phone'),
                          prefixIcon: Icons.phone_outlined,
                        ).copyWith(labelText: loc.translate('branch_phone')),
                      ),
                      const SizedBox(height: 16),
                      BranchLocationPicker(
                        initialLatitude: pickedLat,
                        initialLongitude: pickedLng,
                        onLocationPicked: (coords) {
                          setModalState(() {
                            pickedLat = coords.latitude;
                            pickedLng = coords.longitude;
                          });
                        },
                        onAddressResolved: (addr) {
                          if (addressController.text.trim().isEmpty) {
                            addressController.text = addr;
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      DriveOSLiquidButton(
                        label: isEditing
                            ? loc.translate('save')
                            : loc.translate('new_branch'),
                        expand: true,
                        height: 48,
                        borderRadius: 14,
                        onPressed: () {
                          if (isSaving) return;
                          if (!formKey.currentState!.validate()) return;
                          setModalState(() => isSaving = true);
                          () async {
                            final ok = isEditing
                                ? await _viewModel.updateBranch(
                                    branchId: existingBranch.id,
                                    code: codeController.text,
                                    name: nameController.text,
                                    address: addressController.text,
                                    phone: phoneController.text,
                                    bannerFilePath: bannerFilePath,
                                    latitude: pickedLat,
                                    longitude: pickedLng,
                                  )
                                : await _viewModel.createBranch(
                                    workshopId: workshopId,
                                    code: codeController.text,
                                    name: nameController.text,
                                    address: addressController.text,
                                    phone: phoneController.text,
                                    bannerFilePath: bannerFilePath,
                                    latitude: pickedLat,
                                    longitude: pickedLng,
                                  );
                            if (!sheetContext.mounted) return;
                            setModalState(() => isSaving = false);
                            if (ok) {
                              Navigator.of(sheetContext).pop();
                            }
                          }();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final isAdmin = _roleScope == MobileRoleScope.workshopAdmin;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final workshopId = vm.activeWorkshopId ?? '';
        final canCreateBranch = isAdmin && workshopId.isNotEmpty;

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          floatingActionButton: !_showMap && canCreateBranch
              ? DriveOSLiquidButton(
                  key: const Key('btn_add_branch'),
                  icon: Icons.add_rounded,
                  label: loc.translate('new_branch'),
                  height: 46,
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  onPressed: () =>
                      _showBranchFormModal(context, workshopId: workshopId),
                )
              : null,
          body: Column(
            children: [
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0F172A), DriveOSColors.primaryBlue],
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(22),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 14, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                loc.translate('select_branch'),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${vm.branches.length} ${vm.branches.length == 1 ? 'branch' : 'branches'} available',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _ViewModeToggle(
                          showMap: _showMap,
                          onChanged: (mapMode) =>
                              setState(() => _showMap = mapMode),
                        ),
                        const SizedBox(width: 8),
                        const DriveOSProfileAvatarButton(
                          key: Key('btn_profile'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: DriveOSContentTransition(
                  child: _buildContent(context, vm, loc, isAdmin, workshopId),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    BranchSelectionViewModel vm,
    AppLocalizations loc,
    bool isAdmin,
    String workshopId,
  ) {
    if (_isAutoEntering || (vm.isLoading && vm.branches.isEmpty)) {
      return _buildBranchSkeletonList();
    }

    if (vm.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                color: DriveOSColors.severityCrimson,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                vm.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: DriveOSColors.graphiteText,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: vm.loadBranches,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(loc.translate('retry')),
                style: FilledButton.styleFrom(
                  backgroundColor: DriveOSColors.primaryBlue,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (vm.branches.isEmpty) {
      return DriveOSPullToRefresh(
        onRefresh: vm.loadBranches,
        skeleton: _buildBranchSkeletonList(),
        child: ListView(
          padding: const EdgeInsets.all(28),
          children: [
            const SizedBox(height: 48),
            const Center(
              child: DriveOSEmptyStateIcon(
                icon: Icons.storefront_outlined,
                color: DriveOSColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              loc.translate('no_branches'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: DriveOSColors.graphiteText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('no_branches_subtitle'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 20),
            Center(
              child: OutlinedButton.icon(
                onPressed: vm.loadBranches,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(loc.translate('refresh')),
              ),
            ),
          ],
        ),
      );
    }

    if (_showMap) {
      return BranchMapView(
        branches: vm.branches,
        selectedBranch: vm.selectedBranch,
        onEnterBranch: _onBranchSelected,
        onCreateBranch: isAdmin && workshopId.isNotEmpty
            ? () => _showBranchFormModal(context, workshopId: workshopId)
            : null,
      );
    }

    return DriveOSPullToRefresh(
      onRefresh: vm.loadBranches,
      skeleton: _buildBranchSkeletonList(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: vm.branches.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final branch = vm.branches[index];
          return BranchListCard(
            branch: branch,
            isFocused: true,
            isCurrentSession: vm.selectedBranch?.id == branch.id,
            onTap: () => _onBranchSelected(branch),
            onEnter: () => _onBranchSelected(branch),
            onEdit: isAdmin
                ? () => _showBranchFormModal(
                      context,
                      workshopId: branch.workshopId,
                      existingBranch: branch,
                    )
                : null,
          );
        },
      ),
    );
  }

  Widget _buildBranchSkeletonList() {
    return const Padding(
      key: ValueKey('branches_loading'),
      padding: EdgeInsets.all(16),
      child: DriveOSSkeletonCardList(itemCount: 3),
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  final bool showMap;
  final ValueChanged<bool> onChanged;

  const _ViewModeToggle({
    required this.showMap,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(20),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleChip(
            key: const Key('toggle_branch_map'),
            icon: Icons.map_outlined,
            selected: showMap,
            onTap: () => onChanged(true),
          ),
          _ToggleChip(
            key: const Key('toggle_branch_list'),
            icon: Icons.view_agenda_outlined,
            selected: !showMap,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ToggleChip({
    super.key,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          size: 16,
          color: selected ? const Color(0xFF0F172A) : Colors.white70,
        ),
      ),
    );
  }
}
