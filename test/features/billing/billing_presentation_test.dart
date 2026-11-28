import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/billing/application/billing_application.dart';
import 'package:mobile_application_driveos/features/billing/domain/billing_domain.dart';
import 'package:mobile_application_driveos/features/billing/presentation/controllers/billing_view_model.dart';
import 'package:mobile_application_driveos/features/billing/presentation/views/billing_dashboard_page.dart';
import 'package:mobile_application_driveos/features/billing/presentation/views/checkout_voucher_page.dart';
import 'package:mobile_application_driveos/features/billing/presentation/views/voucher_detail_page.dart';

class _InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<Map<String, String>> readAll() async => Map<String, String>.from(_data);

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

class _FakeBillingRepository implements BillingRepository {
  bool directCheckoutCalled = false;
  bool addPaymentCalled = false;

  static const sampleVoucher = Voucher(
    id: 'v-1',
    quoteId: 'quote-1',
    type: 'BOLETA',
    customerDocumentType: 'DNI',
    customerDocumentNumber: '12345678',
    customerName: 'Alex Rivera',
    totalAmount: 250,
    status: 'ISSUED',
    series: 'B001',
    correlative: '000123',
    fiscalNumber: 'B001-000123',
    totalPaid: 100,
    balance: 150,
    payments: [
      VoucherPayment(
        id: 'pay-1',
        amount: 100,
        method: 'CASH',
      ),
    ],
  );

  @override
  Future<List<Quote>> getQuotesByBranch({
    required String branchId,
    String? status,
  }) async =>
      const [
        Quote(
          id: 'quote-1',
          workOrderId: 'wo-1',
          branchId: 'branch-1',
          subtotalAmount: 250,
          discountPercentage: 0,
          totalAmount: 250,
          status: 'APPROVED',
        ),
      ];

  @override
  Future<List<Voucher>> getVouchers({int page = 0, int size = 20}) async =>
      const [sampleVoucher];

  @override
  Future<CheckoutResult> directCheckout({
    required String quoteId,
    required String type,
    required String customerDocumentType,
    required String customerDocumentNumber,
    required String customerName,
    required String method,
  }) async {
    directCheckoutCalled = true;
    return const CheckoutResult(
      id: 'v-2',
      quoteId: 'quote-1',
      voucherType: 'BOLETA',
      customerDocument: '12345678',
      customerName: 'Alex Rivera',
      totalAmount: 250,
      status: 'PAID',
      totalPaid: 250,
    );
  }

  @override
  Future<Voucher> addVoucherPayment({
    required String voucherId,
    required double amount,
    required String method,
    String? idempotencyKey,
  }) async {
    addPaymentCalled = true;
    return const Voucher(
      id: 'v-1',
      quoteId: 'quote-1',
      type: 'BOLETA',
      customerDocumentType: 'DNI',
      customerDocumentNumber: '12345678',
      customerName: 'Alex Rivera',
      totalAmount: 250,
      status: 'PAID',
      fiscalNumber: 'B001-000123',
      totalPaid: 250,
      balance: 0,
      payments: [
        VoucherPayment(id: 'pay-1', amount: 100, method: 'CASH'),
        VoucherPayment(id: 'pay-2', amount: 150, method: 'CARD'),
      ],
    );
  }

  @override
  Future<Quote> approveQuote(String quoteId) async => throw UnimplementedError();

  @override
  Future<Quote> cancelQuote(String quoteId) async => throw UnimplementedError();

  @override
  Future<PaymentSession> createPaymentSession({
    String? quoteId,
    String? invoiceId,
    String provider = 'MERCADOPAGO',
  }) async =>
      throw UnimplementedError();

  @override
  Future<Quote> createQuote({
    required String workOrderId,
    required String branchId,
    double discountPercentage = 0.0,
    String? notes,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Voucher> createVoucher({
    required String quoteId,
    required String type,
    required String customerDocumentType,
    required String customerDocumentNumber,
    required String customerName,
    required String method,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> deleteVoucherPayment({
    required String voucherId,
    required String paymentId,
  }) async =>
      throw UnimplementedError();

  @override
  Future<List<Quote>> getMyQuotes() async => const [];

  @override
  Future<Quote> getQuoteById(String quoteId) async => throw UnimplementedError();

  @override
  Future<Voucher> getVoucherById(String voucherId) async =>
      throw UnimplementedError();

  @override
  Future<CheckoutResult> mercadoPagoCheckout({
    required String quoteId,
    required String type,
    required String customerDocumentType,
    required String customerDocumentNumber,
    required String customerName,
    required String paymentId,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Quote> syncQuote(String quoteId) async => throw UnimplementedError();

  @override
  Future<Quote> updateQuote({
    required String quoteId,
    required double discountPercentage,
    String? notes,
  }) async =>
      throw UnimplementedError();
}

Widget _wrapWithApp(Widget child) => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    );

void main() {
  late _FakeBillingRepository repo;
  late BillingViewModel viewModel;

  setUp(() async {
    repo = _FakeBillingRepository();
    final storage = SessionStorage(store: _InMemoryKeyValueStore());
    await storage.saveActiveBranch(branchId: 'branch-1', branchName: 'Main');
    viewModel = BillingViewModel(
      manageQuotes: ManageQuotes(repo),
      manageCheckouts: ManageCheckouts(repo),
      manageVouchers: ManageVouchers(repo),
      sessionStorage: storage,
    );
  });

  group('Billing presentation', () {
    testWidgets('BillingDashboardPage renders quotes and vouchers tabs', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(
          BillingDashboardPage(branchId: 'branch-1', viewModel: viewModel),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Billing & Quotes'), findsOneWidget);
      expect(find.text('S/ 250.00'), findsOneWidget);
      expect(find.text('Issue voucher'), findsOneWidget);

      await tester.tap(find.text('Vouchers'));
      await tester.pumpAndSettle();

      expect(find.text('B001-000123'), findsOneWidget);
      expect(find.text('Alex Rivera'), findsOneWidget);
    });

    testWidgets('CheckoutVoucherPage submits direct checkout', (tester) async {
      const quote = Quote(
        id: 'quote-1',
        workOrderId: 'wo-1',
        branchId: 'branch-1',
        subtotalAmount: 250,
        discountPercentage: 0,
        totalAmount: 250,
        status: 'APPROVED',
      );

      await tester.pumpWidget(
        _wrapWithApp(CheckoutVoucherPage(quote: quote, viewModel: viewModel)),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '12345678');
      await tester.enterText(fields.at(1), 'Alex Rivera');
      await tester.ensureVisible(find.text('Issue voucher'));
      await tester.tap(find.text('Issue voucher'));
      await tester.pumpAndSettle();

      expect(repo.directCheckoutCalled, isTrue);
    });

    testWidgets('VoucherDetailPage shows balance and records payment', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(
          VoucherDetailPage(
            voucher: _FakeBillingRepository.sampleVoucher,
            viewModel: viewModel,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('B001-000123'), findsWidgets);
      expect(find.text('S/ 150.00'), findsOneWidget);

      await tester.tap(find.text('Record payment'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '150');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(repo.addPaymentCalled, isTrue);
    });
  });
}
