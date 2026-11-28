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
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';

/// Presentation ViewModel managing the customer self-service portal.
class CustomerHomeViewModel extends ChangeNotifier {
  final ManageWorkOrders _manageWorkOrders;
  final ManageQuotes? _manageQuotes;
  final GetAnalytics? _getAnalytics;
  final GetVehicles? _getVehicles;
  final ManageVehicle? _manageVehicle;
  final ManageOperatingHours? _manageOperatingHours;
  final CreateAppointment? _createAppointment;
  final GetAppointments? _getAppointments;
  final SessionStorage? _sessionStorage;

  /// Creates a [CustomerHomeViewModel].
  CustomerHomeViewModel({
    required this._manageWorkOrders,
    this._manageQuotes,
    this._getAnalytics,
    this._getVehicles,
    this._manageVehicle,
    this._manageOperatingHours,
    this._createAppointment,
    this._getAppointments,
    this._sessionStorage,
  });

  /// Whether portal data is currently loading.
  bool isLoading = false;

  /// Identifier of a quote currently being approved or rejected.
  String? busyQuoteId;

  /// Identifier of a vehicle whose image is currently uploading.
  String? uploadingVehicleId;

  /// Latest error message, if any.
  String? errorMessage;

  /// Customer executive KPI summary, if available.
  CustomerAnalyticsSummary? summary;

  /// Customer vehicles loaded from Fleet (`/vehicles/me`).
  List<Vehicle> vehicles = const [];

  /// Customer appointments loaded from Fleet.
  List<Appointment> appointments = const [];

  /// Customer work orders loaded from Operations.
  List<WorkOrder> workOrders = const [];

  /// Customer quotes loaded from Billing.
  List<Quote> quotes = const [];

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage?.activeBranchId ?? '';

  /// Loads summary, work orders, quotes, vehicles, and appointments in parallel.
  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final ordersFuture = _manageWorkOrders.listMine();
      final quotesFuture = _manageQuotes != null
          ? _manageQuotes.listMine().catchError((_) => <Quote>[])
          : Future.value(<Quote>[]);
      final summaryFuture = _getAnalytics != null
          ? _getAnalytics
              .customerSummary()
              .then<CustomerAnalyticsSummary?>((s) => s)
              .catchError((_) => null)
          : Future.value(null);

      final results =
          await Future.wait([ordersFuture, quotesFuture, summaryFuture]);
      workOrders = results[0] as List<WorkOrder>;
      quotes = results[1] as List<Quote>;
      summary = results[2] as CustomerAnalyticsSummary?;

      final customerId = summary?.customerId ?? _sessionStorage?.userId;
      if (_getVehicles != null) {
        try {
          vehicles = await _getVehicles.mine();
        } catch (_) {
          if (customerId != null && customerId.isNotEmpty) {
            vehicles = await _getVehicles
                .byCustomer(customerId)
                .catchError((_) => <Vehicle>[]);
          }
        }
      }

      if (_getAppointments != null &&
          customerId != null &&
          customerId.isNotEmpty) {
        appointments = await _getAppointments(customerId: customerId)
            .catchError((_) => <Appointment>[]);
      }

      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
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
    final customerId = summary?.customerId ?? _sessionStorage?.userId ?? '';
    if (customerId.isEmpty) {
      errorMessage = 'Customer profile is not available yet.';
      notifyListeners();
      return false;
    }

    isLoading = true;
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
      isLoading = false;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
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
}
