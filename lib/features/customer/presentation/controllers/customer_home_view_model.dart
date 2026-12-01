import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/analytics/application/analytics_application.dart';
import 'package:mobile_application_driveos/features/analytics/domain/analytics_domain.dart';
import 'package:mobile_application_driveos/features/billing/application/billing_application.dart';
import 'package:mobile_application_driveos/features/billing/domain/billing_domain.dart';
import 'package:mobile_application_driveos/features/core/application/core_application.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/fleet/application/fleet_application.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/iot/application/iot_application.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';

/// Presentation ViewModel managing the customer self-service portal.
class CustomerHomeViewModel extends ChangeNotifier {
  final ManageWorkOrders _manageWorkOrders;
  final ManageQuotes? _manageQuotes;
  final ManageCheckouts? _manageCheckouts;
  final GetAnalytics? _getAnalytics;
  final GetVehicles? _getVehicles;
  final CreateVehicle? _createVehicle;
  final ManageVehicle? _manageVehicle;
  final GetBranchCatalog? _getBranchCatalog;
  final ManageOperatingHours? _manageOperatingHours;
  final CreateAppointment? _createAppointment;
  final GetAppointments? _getAppointments;
  final GetCustomers? _getCustomers;
  final ManageTelemetryAndDiagnostics? _manageTelemetry;
  final GetMyProfileContext? _getMyProfileContext;
  final SessionStorage? _sessionStorage;

  /// Creates a [CustomerHomeViewModel].
  CustomerHomeViewModel({
    required this._manageWorkOrders,
    this._manageQuotes,
    this._manageCheckouts,
    this._getAnalytics,
    this._getVehicles,
    this._createVehicle,
    this._manageVehicle,
    this._getBranchCatalog,
    this._manageOperatingHours,
    this._createAppointment,
    this._getAppointments,
    this._getCustomers,
    this._manageTelemetry,
    this._getMyProfileContext,
    this._sessionStorage,
  });

  /// Whether portal data is currently loading.
  bool isLoading = false;

  /// Whether a new vehicle registration request is currently in flight.
  bool isRegisteringVehicle = false;

  /// Whether an appointment booking request is currently in flight.
  bool isSchedulingAppointment = false;

  /// Identifier of a quote currently being approved or rejected.
  String? busyQuoteId;

  /// Identifier of a quote currently initiating a payment session.
  String? payingQuoteId;

  /// Identifier of a vehicle whose image is currently uploading.
  String? uploadingVehicleId;

  /// Latest error message, if any.
  String? errorMessage;

  /// Customer executive KPI summary, if available.
  CustomerAnalyticsSummary? summary;

  /// Public workshop branches loaded from `GET /api/v1/branches/catalog`.
  List<CustomerBranchCatalogItem> branches = const [];

  /// Customer vehicles loaded from Fleet (`/vehicles/me`).
  List<Vehicle> vehicles = const [];

  /// Active DTC alerts indexed by vehicle identifier.
  Map<String, List<DtcAlert>> vehicleDtcAlerts = const {};

  /// Customer appointments loaded from Fleet.
  List<Appointment> appointments = const [];

  /// Customer work orders loaded from Operations.
  List<WorkOrder> workOrders = const [];

  /// Customer quotes loaded from Billing.
  List<Quote> quotes = const [];

  String _resolvedCustomerId = '';

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage?.activeBranchId ?? '';

  /// Authenticated customer email from [SessionStorage].
  String get customerEmail => _sessionStorage?.email ?? '';

  /// Returns DTC alerts loaded for [vehicleId].
  List<DtcAlert> dtcAlertsForVehicle(String vehicleId) =>
      vehicleDtcAlerts[vehicleId] ?? const [];

  /// Total number of active DTC alerts across all customer vehicles.
  int get totalDtcAlertsCount {
    final fromSummary = summary?.activeDtcAlertsCount ?? 0;
    if (fromSummary > 0) return fromSummary;
    return vehicleDtcAlerts.values.expand((alerts) => alerts).length;
  }

  /// Fleet health ratio (`0.0` to `1.0`) computed per vehicle and weighted by
  /// DTC alert severity so a single warning does not drop health to 0%.
  double get fleetHealthRatio {
    if (vehicles.isNotEmpty) {
      var totalScore = 0.0;
      var anyLoadedAlerts = false;
      for (final vehicle in vehicles) {
        final alerts = dtcAlertsForVehicle(vehicle.id);
        if (alerts.isNotEmpty) anyLoadedAlerts = true;
        var score = 1.0;
        for (final alert in alerts) {
          switch (alert.severity.toUpperCase()) {
            case 'CRITICAL':
            case 'HIGH':
              score -= 0.40;
            case 'WARNING':
            case 'MEDIUM':
              score -= 0.25;
            default:
              score -= 0.15;
          }
        }
        totalScore += score.clamp(alerts.isEmpty ? 1.0 : 0.10, 1.0);
      }
      if (!anyLoadedAlerts && totalDtcAlertsCount > 0) {
        final penalty = (totalDtcAlertsCount * 0.25) / vehicles.length;
        return (1.0 - penalty).clamp(0.15, 1.0);
      }
      return (totalScore / vehicles.length).clamp(0.0, 1.0);
    }

    final count = summary?.activeVehiclesCount ?? 0;
    if (count <= 0) return 1.0;
    if (totalDtcAlertsCount <= 0) return 1.0;
    final penalty = (totalDtcAlertsCount * 0.25) / count;
    return (1.0 - penalty).clamp(0.15, 1.0);
  }

  /// Whether the work order associated with [quote] has already been paid.
  bool isQuotePaid(Quote quote) {
    final matchingOrder =
        workOrders.where((o) => o.orderId == quote.workOrderId).firstOrNull;
    return matchingOrder?.status.toUpperCase() == 'PAID';
  }

  /// Whether [quote] can be paid online by the customer.
  bool canPayQuote(Quote quote) {
    if (quote.status.toUpperCase() != 'APPROVED') return false;
    if (isQuotePaid(quote)) return false;
    final matchingOrder =
        workOrders.where((o) => o.orderId == quote.workOrderId).firstOrNull;
    if (matchingOrder == null) return true;
    final orderStatus = matchingOrder.status.toUpperCase();
    return orderStatus == 'READY' || orderStatus == 'COMPLETED';
  }

  /// Loads summary, branches, work orders, quotes, vehicles, DTC alerts, and
  /// appointments.
  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final ordersFuture = _manageWorkOrders.listMine().catchError((Object e) {
        debugPrint('[CustomerHome] listMine orders error: $e');
        return <WorkOrder>[];
      });
      final quotesFuture = _manageQuotes != null
          ? _manageQuotes.listMine().catchError((Object e) {
              debugPrint('[CustomerHome] listMine quotes error: $e');
              return <Quote>[];
            })
          : Future.value(<Quote>[]);
      final summaryFuture = _getAnalytics != null
          ? _getAnalytics
                .customerSummary()
                .then<CustomerAnalyticsSummary?>((s) => s)
                .catchError((Object e) {
                  debugPrint('[CustomerHome] customerSummary error: $e');
                  return null;
                })
          : Future.value(null);
      final branchesFuture = _getBranchCatalog != null
          ? _getBranchCatalog().catchError((Object e) {
              debugPrint('[CustomerHome] branches catalog error: $e');
              return <CustomerBranchCatalogItem>[];
            })
          : Future.value(<CustomerBranchCatalogItem>[]);

      final results = await Future.wait([
        ordersFuture,
        quotesFuture,
        summaryFuture,
        branchesFuture,
      ]);
      workOrders = results[0] as List<WorkOrder>;
      quotes = results[1] as List<Quote>;
      summary = results[2] as CustomerAnalyticsSummary?;
      branches = results[3] as List<CustomerBranchCatalogItem>;

      final customerId = await _resolveCustomerId();

      if (_getVehicles != null) {
        try {
          vehicles = await _getVehicles.mine();
        } catch (e) {
          debugPrint('[CustomerHome] vehicles/me error: $e');
        }
        if (vehicles.isEmpty && customerId.isNotEmpty) {
          vehicles = await _getVehicles
              .byCustomer(customerId)
              .catchError((Object e) {
                debugPrint('[CustomerHome] vehicles/customer error: $e');
                return <Vehicle>[];
              });
        }
      }
      if (vehicles.isEmpty && (summary?.vehicles.isNotEmpty ?? false)) {
        vehicles = summary!.vehicles
            .map(
              (raw) => Vehicle(
                id: raw['id']?.toString() ?? '',
                tenantId: raw['tenantId']?.toString() ?? '',
                customerId:
                    raw['customerId']?.toString() ??
                    (summary?.customerId ?? customerId),
                plate:
                    (raw['plate'] ?? raw['plateNumber'])?.toString() ?? '',
                brand: raw['brand']?.toString() ?? '',
                model: raw['model']?.toString() ?? '',
                year: (raw['year'] as num?)?.toInt() ?? 0,
                vin: raw['vin']?.toString() ?? '',
                validationStatus:
                    raw['validationStatus']?.toString() ?? 'VALIDATED',
                status: raw['status']?.toString() ?? 'ACTIVE',
                imageUrl: raw['imageUrl']?.toString(),
              ),
            )
            .where((v) => v.id.isNotEmpty)
            .toList();
      }

      if (vehicles.isNotEmpty) {
        final entries = await Future.wait(
          vehicles.map((vehicle) async {
            var alerts = const <DtcAlert>[];
            if (_manageTelemetry != null) {
              try {
                alerts = await _manageTelemetry.getVehicleDtcAlerts(
                  vehicleId: vehicle.id,
                );
              } catch (_) {}
            }
            if (alerts.isEmpty && summary != null) {
              final rawSummaryVeh = summary!.vehicles
                  .where((m) => m['id']?.toString() == vehicle.id)
                  .firstOrNull;
              final embedded = rawSummaryVeh?['dtcAlerts'];
              if (embedded is List) {
                alerts = embedded
                    .whereType<Map<String, dynamic>>()
                    .map(
                      (a) => DtcAlert(
                        id: a['id']?.toString() ?? '',
                        vehicleId:
                            (a['vehicle_id'] ?? a['vehicleId'])?.toString() ??
                            vehicle.id,
                        dtcCode:
                            (a['dtc_code'] ?? a['dtcCode'])?.toString() ?? '',
                        severity: a['severity']?.toString() ?? 'WARNING',
                        description: a['description']?.toString() ?? '',
                      ),
                    )
                    .toList();
              }
            }
            return MapEntry(vehicle.id, alerts);
          }),
        );
        vehicleDtcAlerts = Map.fromEntries(entries);
      }

      if (_getAppointments != null) {
        try {
          appointments = await _getAppointments.mine();
        } catch (e) {
          debugPrint('[CustomerHome] appointments/me error: $e');
          if (customerId.isNotEmpty) {
            appointments = await _getAppointments(
              customerId: customerId,
            ).catchError((Object err) {
              debugPrint('[CustomerHome] appointments error: $err');
              return <Appointment>[];
            });
          }
        }
      }
      if (appointments.isEmpty &&
          (summary?.upcomingAppointments.isNotEmpty ?? false)) {
        appointments = summary!.upcomingAppointments.map((raw) {
          final start =
              DateTime.tryParse(raw['scheduledStart']?.toString() ?? '') ??
              DateTime.now();
          final end =
              DateTime.tryParse(raw['scheduledEnd']?.toString() ?? '') ??
              start.add(const Duration(hours: 1));
          return Appointment(
            id: raw['id']?.toString() ?? '',
            branchId: raw['branchId']?.toString() ?? '',
            customerId: raw['customerId']?.toString() ?? customerId,
            vehicleId: raw['vehicleId']?.toString() ?? '',
            scheduledStart: start,
            scheduledEnd: end,
            status: raw['status']?.toString() ?? 'SCHEDULED',
            notes: raw['notes']?.toString(),
          );
        }).toList();
      }

      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  Future<String> _resolveCustomerId() async {
    if ((summary?.customerId ?? '').isNotEmpty) {
      _resolvedCustomerId = summary!.customerId;
      return _resolvedCustomerId;
    }
    if (_resolvedCustomerId.isNotEmpty) return _resolvedCustomerId;
    final storedId = _sessionStorage?.userId ?? '';
    if (storedId.isNotEmpty) {
      _resolvedCustomerId = storedId;
    }
    if (_getCustomers != null) {
      try {
        final customer = await _getCustomers.me();
        if (customer.id.isNotEmpty) {
          _resolvedCustomerId = customer.id;
          return _resolvedCustomerId;
        }
      } catch (_) {}
    }
    if (_getMyProfileContext != null) {
      try {
        final profile = await _getMyProfileContext();
        final ctxCustomerId =
            (profile.customer?['customerId'] ?? profile.customer?['id'])
                ?.toString() ??
            '';
        if (ctxCustomerId.isNotEmpty) {
          _resolvedCustomerId = ctxCustomerId;
        }
      } catch (_) {}
    }
    return _resolvedCustomerId;
  }

  /// Registers a new vehicle for the authenticated customer via
  /// `POST /api/v1/vehicles`.
  Future<Vehicle?> addVehicle({
    required String plate,
    required String brand,
    required String model,
    required int year,
    required String vin,
  }) async {
    if (_createVehicle == null) {
      errorMessage = 'Vehicle registration is unavailable in this session.';
      notifyListeners();
      return null;
    }

    final customerId = await _resolveCustomerId();
    if (customerId.isEmpty) {
      errorMessage = 'Customer profile is not available yet.';
      notifyListeners();
      return null;
    }

    isRegisteringVehicle = true;
    errorMessage = null;
    notifyListeners();

    try {
      final created = await _createVehicle(
        customerId: customerId,
        plate: plate,
        brand: brand,
        model: model,
        year: year,
        vin: vin,
      );
      vehicles = [...vehicles, created];
      isRegisteringVehicle = false;
      notifyListeners();
      return created;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isRegisteringVehicle = false;
      notifyListeners();
      return null;
    }
  }

  /// Uploads a photo for [vehicleId] via `PUT /api/v1/vehicles/{id}/image`.
  Future<bool> uploadVehiclePhoto({
    required String vehicleId,
    required String filePath,
  }) async {
    if (_manageVehicle == null) return false;
    uploadingVehicleId = vehicleId;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _manageVehicle.uploadImage(
        vehicleId: vehicleId,
        filePath: filePath,
      );
      vehicles = vehicles.map((v) => v.id == vehicleId ? updated : v).toList();
      uploadingVehicleId = null;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      uploadingVehicleId = null;
      notifyListeners();
      return false;
    }
  }

  /// Updates [vehicleId] metadata (`brand`, `model`, `year`, `vin`) via
  /// `PUT /api/v1/vehicles/{id}`.
  Future<Vehicle?> updateVehicle({
    required String vehicleId,
    required String brand,
    required String model,
    required int year,
    required String vin,
  }) async {
    if (_manageVehicle == null) {
      errorMessage = 'Vehicle editing is unavailable in this session.';
      notifyListeners();
      return null;
    }
    isRegisteringVehicle = true;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _manageVehicle.update(
        vehicleId: vehicleId,
        brand: brand,
        model: model,
        year: year,
        vin: vin,
      );
      vehicles = vehicles.map((v) => v.id == vehicleId ? updated : v).toList();
      isRegisteringVehicle = false;
      notifyListeners();
      return updated;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isRegisteringVehicle = false;
      notifyListeners();
      return null;
    }
  }

  /// Checks branch availability for [date] (`YYYY-MM-DD`).
  Future<EffectiveAvailability?> checkAvailability({
    required String branchId,
    required String date,
  }) async {
    if (_manageOperatingHours == null) return null;
    try {
      return await _manageOperatingHours.getBranchAvailability(
        branchId: branchId,
        date: date,
      );
    } catch (_) {
      return null;
    }
  }

  /// Schedules a customer appointment for [vehicleId] at [branchId].
  Future<bool> bookAppointment({
    required String branchId,
    required String vehicleId,
    required DateTime scheduledStart,
    required DateTime scheduledEnd,
    String? notes,
  }) async {
    if (_createAppointment == null) return false;
    final customerId = await _resolveCustomerId();
    if (customerId.isEmpty) {
      errorMessage = 'Customer profile is not available yet.';
      notifyListeners();
      return false;
    }

    isSchedulingAppointment = true;
    errorMessage = null;
    notifyListeners();

    try {
      final created = await _createAppointment(
        branchId: branchId,
        customerId: customerId,
        vehicleId: vehicleId,
        scheduledStart: scheduledStart,
        scheduledEnd: scheduledEnd,
        notes: notes,
      );
      appointments = [created, ...appointments];
      if (_getAnalytics != null) {
        try {
          summary = await _getAnalytics.customerSummary();
        } catch (_) {}
      }
      isSchedulingAppointment = false;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isSchedulingAppointment = false;
      notifyListeners();
      return false;
    }
  }

  /// Approves [quoteId] and refreshes the customer's quotes.
  Future<bool> approveQuote(String quoteId) async {
    if (_manageQuotes == null) return false;
    busyQuoteId = quoteId;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _manageQuotes.approve(quoteId);
      quotes = quotes.map((q) => q.id == quoteId ? updated : q).toList();
      busyQuoteId = null;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      busyQuoteId = null;
      notifyListeners();
      return false;
    }
  }

  /// Cancels/rejects [quoteId] and refreshes the customer's quotes.
  Future<bool> rejectQuote(String quoteId) async {
    if (_manageQuotes == null) return false;
    busyQuoteId = quoteId;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _manageQuotes.cancel(quoteId);
      quotes = quotes.map((q) => q.id == quoteId ? updated : q).toList();
      busyQuoteId = null;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      busyQuoteId = null;
      notifyListeners();
      return false;
    }
  }

  /// Creates a Mercado Pago payment session for an approved [quote].
  Future<PaymentSession?> createMercadoPagoSession(Quote quote) async {
    if (_manageCheckouts == null) {
      errorMessage = 'Mercado Pago checkout is not available.';
      notifyListeners();
      return null;
    }

    payingQuoteId = quote.id;
    errorMessage = null;
    notifyListeners();

    try {
      final session = await _manageCheckouts.createPaymentSession(
        quoteId: quote.id,
        provider: 'MERCADOPAGO',
      );
      payingQuoteId = null;
      notifyListeners();
      return session;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      payingQuoteId = null;
      notifyListeners();
      return null;
    }
  }
}
