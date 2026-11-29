/// Represents an automotive spare-part supplier in `erp-inventory-service`.
class Supplier {
  /// Unique supplier identifier.
  final String id;

  /// Supplier legal or commercial name.
  final String name;

  /// Optional tax identifier (e.g. RUC).
  final String? taxId;

  /// Optional primary contact name.
  final String? contactName;

  /// Optional contact phone number.
  final String? phone;

  /// Optional contact email address.
  final String? email;

  /// Payment terms (e.g. `NET_30`, `CASH`).
  final String? paymentTerms;

  /// Average delivery lead time in days.
  final int? leadTimeDays;

  /// Whether the supplier is currently active.
  final bool active;

  /// Creates a [Supplier].
  const Supplier({
    required this.id,
    required this.name,
    this.taxId,
    this.contactName,
    this.phone,
    this.email,
    this.paymentTerms,
    this.leadTimeDays,
    this.active = true,
  });
}

/// Represents a direct or PO-backed goods receipt generating traceable FIFO
/// batches.
class GoodsReceipt {
  /// Unique receipt identifier.
  final String id;

  /// Branch identifier where goods were received.
  final String branchId;

  /// Supplier identifier.
  final String supplierId;

  /// Optional purchase order identifier.
  final String? purchaseOrderId;

  /// Internal receipt number (e.g. `GRN-2026-0001`).
  final String? receiptNumber;

  /// Supplier invoice or delivery guide number.
  final String invoiceNumber;

  /// Optional notes recorded at reception.
  final String? notes;

  /// Creation timestamp.
  final DateTime? createdAt;

  /// Creates a [GoodsReceipt].
  const GoodsReceipt({
    required this.id,
    required this.branchId,
    required this.supplierId,
    this.purchaseOrderId,
    this.receiptNumber,
    required this.invoiceNumber,
    this.notes,
    this.createdAt,
  });
}
