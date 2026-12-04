import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../services/mpesa_parser.dart';
import '../services/profit_engine.dart';
import 'database.dart';
import 'enums.dart';

class ActivityEntry {
  const ActivityEntry({
    required this.isSale,
    required this.title,
    required this.amountCents,
    required this.at,
    this.mode,
    this.category,
    this.iconName,
  });
  final bool isSale;
  final String title;
  final int amountCents;
  final DateTime at;
  final PaymentMode? mode;
  final ExpenseCategory? category;
  final String? iconName;
}

class CustomerBalance {
  const CustomerBalance(this.customer, this.balanceCents);
  final Customer customer;
  final int balanceCents;
}

class CreditEntryView {
  const CreditEntryView({required this.entry, required this.itemName, required this.paidCents});
  final CreditEntry entry;
  final String itemName;
  final int paidCents;
  int get remainingCents => entry.amountCents - paidCents;
}

/// The only way the screens touch the database. Every write also adds a row to
/// the sync queue in the same transaction, so nothing is saved without being queued.
class Repository {
  Repository(this.db);
  final AppDatabase db;
  final _uuid = const Uuid();

  Future<void> _enqueue(String type, String id, [String op = 'upsert']) {
    return db.into(db.syncQueue).insert(SyncQueueCompanion.insert(
          recordType: type,
          recordId: id,
          operation: op,
          createdAt: DateTime.now(),
        ));
  }

  Future<int> pendingSyncCount() async {
    final rows = await (db.select(db.syncQueue)..where((t) => t.status.equals('pending'))).get();
    return rows.length;
  }

  // ---------- Profile ----------
  Future<TraderProfile> profile() async {
    final q = db.select(db.traderProfiles)..where((t) => t.id.equals('me'));
    final row = await q.getSingleOrNull();
    if (row != null) return row;
    await db.into(db.traderProfiles).insert(
          TraderProfilesCompanion.insert(id: 'me', createdAt: DateTime.now()),
          mode: InsertMode.insertOrIgnore,
        );
    return q.getSingle();
  }

  Future<void> updateProfile({String? businessName, String? ownerName, String? language}) async {
    await profile();
    await (db.update(db.traderProfiles)..where((t) => t.id.equals('me'))).write(
      TraderProfilesCompanion(
        businessName: businessName == null ? const Value.absent() : Value(businessName),
        ownerName: ownerName == null ? const Value.absent() : Value(ownerName),
        language: language == null ? const Value.absent() : Value(language),
      ),
    );
    await _enqueue('profile', 'me');
  }

  // ---------- Items ----------
  Stream<List<Item>> watchItems() =>
      (db.select(db.items)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  Future<Item> getItem(String id) => (db.select(db.items)..where((t) => t.id.equals(id))).getSingle();

  Future<String> addItem({
    required String name,
    String icon = 'shopping_bag',
    int defaultPriceCents = 0,
  }) {
    if (name.trim().isEmpty) throw ArgumentError('Item name is required');
    return db.transaction(() async {
      final id = _uuid.v4();
      final now = DateTime.now();
      await db.into(db.items).insert(ItemsCompanion.insert(
            id: id,
            name: name.trim(),
            icon: Value(icon),
            defaultPriceCents: Value(defaultPriceCents),
            createdAt: now,
            updatedAt: now,
          ));
      await _enqueue('item', id);
      return id;
    });
  }

  // ---------- Customers ----------
  Stream<List<Customer>> watchCustomers() =>
      (db.select(db.customers)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();

  Future<Customer> getCustomer(String id) =>
      (db.select(db.customers)..where((t) => t.id.equals(id))).getSingle();

  Future<String> addCustomer({required String name, String? phone}) {
    if (name.trim().isEmpty) throw ArgumentError('Customer name is required');
    return db.transaction(() async {
      final id = _uuid.v4();
      final now = DateTime.now();
      final cleanPhone = (phone == null || phone.trim().isEmpty) ? null : phone.trim();
      await db.into(db.customers).insert(CustomersCompanion.insert(
            id: id,
            name: name.trim(),
            phone: Value(cleanPhone),
            createdAt: now,
            updatedAt: now,
          ));
      await _enqueue('customer', id);
      return id;
    });
  }

  // ---------- Sales ----------
  Future<String> recordSale({
    required String itemId,
    required double quantity,
    required int unitPriceCents,
    required PaymentMode mode,
    String? customerId,
    DateTime? at,
  }) {
    if (quantity <= 0) throw ArgumentError('Quantity must be more than zero');
    if (unitPriceCents <= 0) throw ArgumentError('Price must be more than zero');
    if (mode == PaymentMode.credit && customerId == null) {
      throw ArgumentError('A credit sale needs a customer');
    }
    return db.transaction(() async {
      final saleId = _uuid.v4();
      final now = at ?? DateTime.now();
      final total = (quantity * unitPriceCents).round();

      await db.into(db.sales).insert(SalesCompanion.insert(
            id: saleId,
            itemId: itemId,
            quantity: quantity,
            unitPriceCents: unitPriceCents,
            totalCents: total,
            paymentMode: mode,
            customerId: Value(mode == PaymentMode.credit ? customerId : null),
            soldAt: now,
            updatedAt: now,
          ));
      await _enqueue('sale', saleId);

      if (mode == PaymentMode.credit) {
        final creditId = _uuid.v4();
        await db.into(db.creditEntries).insert(CreditEntriesCompanion.insert(
              id: creditId,
              saleId: saleId,
              customerId: customerId!,
              amountCents: total,
              status: CreditStatus.open,
              createdAt: now,
              updatedAt: now,
            ));
        await _enqueue('credit_entry', creditId);
      }
      return saleId;
    });
  }

  // ---------- Expenses ----------
  Future<String> recordExpense({
    required ExpenseCategory category,
    required int amountCents,
    String? note,
    DateTime? at,
  }) {
    if (amountCents <= 0) throw ArgumentError('Amount must be more than zero');
    return db.transaction(() async {
      final id = _uuid.v4();
      final now = at ?? DateTime.now();
      final cleanNote = (note == null || note.trim().isEmpty) ? null : note.trim();
      await db.into(db.expenses).insert(ExpensesCompanion.insert(
            id: id,
            category: category,
            note: Value(cleanNote),
            amountCents: amountCents,
            spentAt: now,
            updatedAt: now,
          ));
      await _enqueue('expense', id);
      return id;
    });
  }

  // ---------- Credit ledger ----------
  Future<void> _applyPayment(CreditEntry entry, int paidBefore, int amount, DateTime now) async {
    final id = _uuid.v4();
    await db.into(db.payments).insert(PaymentsCompanion.insert(
          id: id,
          creditEntryId: entry.id,
          amountCents: amount,
          paidAt: now,
          updatedAt: now,
        ));
    await _enqueue('payment', id);
    final status = (paidBefore + amount) >= entry.amountCents
        ? CreditStatus.settled
        : CreditStatus.partPaid;
    await (db.update(db.creditEntries)..where((e) => e.id.equals(entry.id)))
        .write(CreditEntriesCompanion(status: Value(status), updatedAt: Value(now)));
    await _enqueue('credit_entry', entry.id);
  }

  /// A customer pays some money. It is applied to their oldest unpaid credit first.
  Future<void> receivePayment({required String customerId, required int amountCents}) {
    if (amountCents <= 0) throw ArgumentError('Amount must be more than zero');
    return db.transaction(() async {
      final views = await creditEntryViews(customerId);
      final open = views.where((v) => v.remainingCents > 0).toList()
        ..sort((a, b) => a.entry.createdAt.compareTo(b.entry.createdAt));
      final totalRemaining = open.fold<int>(0, (s, v) => s + v.remainingCents);
      if (amountCents > totalRemaining) {
        throw ArgumentError('Payment is more than the balance owed');
      }
      var left = amountCents;
      final now = DateTime.now();
      for (final v in open) {
        if (left <= 0) break;
        final pay = left < v.remainingCents ? left : v.remainingCents;
        await _applyPayment(v.entry, v.paidCents, pay, now);
        left -= pay;
      }
    });
  }

  Future<List<CreditEntryView>> creditEntryViews(String customerId) async {
    final entries = await (db.select(db.creditEntries)
          ..where((e) => e.customerId.equals(customerId))
          ..orderBy([(e) => OrderingTerm.desc(e.createdAt)]))
        .get();
    if (entries.isEmpty) return [];

    final pays = await (db.select(db.payments)
          ..where((p) => p.creditEntryId.isIn(entries.map((e) => e.id).toList())))
        .get();
    final paidByEntry = <String, int>{};
    for (final p in pays) {
      paidByEntry[p.creditEntryId] = (paidByEntry[p.creditEntryId] ?? 0) + p.amountCents;
    }

    final sales = await (db.select(db.sales)
          ..where((s) => s.id.isIn(entries.map((e) => e.saleId).toList())))
        .get();
    final items = {for (final i in await db.select(db.items).get()) i.id: i.name};
    final itemBySale = {for (final s in sales) s.id: items[s.itemId] ?? ''};

    return [
      for (final e in entries)
        CreditEntryView(
          entry: e,
          itemName: itemBySale[e.saleId] ?? '',
          paidCents: paidByEntry[e.id] ?? 0,
        ),
    ];
  }

  /// Balance = credit sales less payments received.
  Future<List<CustomerBalance>> customerBalances() async {
    final customers = await db.select(db.customers).get();
    final entries = await db.select(db.creditEntries).get();
    final payments = await db.select(db.payments).get();

    final paidByEntry = <String, int>{};
    for (final p in payments) {
      paidByEntry[p.creditEntryId] = (paidByEntry[p.creditEntryId] ?? 0) + p.amountCents;
    }
    final owedByCustomer = <String, int>{};
    for (final e in entries) {
      final left = e.amountCents - (paidByEntry[e.id] ?? 0);
      owedByCustomer[e.customerId] = (owedByCustomer[e.customerId] ?? 0) + left;
    }

    final rows = [for (final c in customers) CustomerBalance(c, owedByCustomer[c.id] ?? 0)];
    rows.sort((a, b) {
      final byBalance = b.balanceCents.compareTo(a.balanceCents);
      if (byBalance != 0) return byBalance;
      return a.customer.name.toLowerCase().compareTo(b.customer.name.toLowerCase());
    });
    return rows;
  }

  Future<int> totalOwed() async {
    final rows = await customerBalances();
    return rows.fold<int>(0, (s, r) => s + r.balanceCents);
  }

  // ---------- Recent activity ----------
  Future<List<ActivityEntry>> recentActivity({int limit = 6}) async {
    final sales = await (db.select(db.sales)
          ..orderBy([(t) => OrderingTerm.desc(t.soldAt)])
          ..limit(limit))
        .get();
    final expenses = await (db.select(db.expenses)
          ..orderBy([(t) => OrderingTerm.desc(t.spentAt)])
          ..limit(limit))
        .get();
    final items = {for (final i in await db.select(db.items).get()) i.id: i};

    final list = <ActivityEntry>[
      for (final s in sales)
        ActivityEntry(
          isSale: true,
          title: items[s.itemId]?.name ?? '',
          amountCents: s.totalCents,
          at: s.soldAt,
          mode: s.paymentMode,
          iconName: items[s.itemId]?.icon,
        ),
      for (final e in expenses)
        ActivityEntry(
          isSale: false,
          title: e.note ?? '',
          amountCents: e.amountCents,
          at: e.spentAt,
          category: e.category,
        ),
    ];
    list.sort((a, b) => b.at.compareTo(a.at));
    return list.take(limit).toList();
  }

  // ---------- Profit ----------
  Future<ProfitSummary> summary(PeriodType period, {DateTime? now}) async {
    final r = ProfitEngine.rangeFor(period, now ?? DateTime.now());

    final sales = await (db.select(db.sales)
          ..where((s) =>
              s.soldAt.isBiggerOrEqualValue(r.from) & s.soldAt.isSmallerThanValue(r.to)))
        .get();
    final expenses = await (db.select(db.expenses)
          ..where((e) =>
              e.spentAt.isBiggerOrEqualValue(r.from) & e.spentAt.isSmallerThanValue(r.to)))
        .get();

    return ProfitEngine.calculate(
      saleTotalsCents: sales.map((s) => s.totalCents),
      expenses: expenses.map((e) => (category: e.category, cents: e.amountCents)),
      moneyOwedCents: await totalOwed(),
    );
  }

  /// Same figures as [summary], for any start and end time ([from] included, [to] excluded).
  Future<ProfitSummary> summaryBetween(DateTime from, DateTime to) async {
    final sales = await (db.select(db.sales)
          ..where((s) => s.soldAt.isBiggerOrEqualValue(from) & s.soldAt.isSmallerThanValue(to)))
        .get();
    final expenses = await (db.select(db.expenses)
          ..where((e) => e.spentAt.isBiggerOrEqualValue(from) & e.spentAt.isSmallerThanValue(to)))
        .get();
    return ProfitEngine.calculate(
      saleTotalsCents: sales.map((s) => s.totalCents),
      expenses: expenses.map((e) => (category: e.category, cents: e.amountCents)),
      moneyOwedCents: await totalOwed(),
    );
  }

  // ---------- M-PESA messages ----------
  /// Files newly found messages as pending. A message whose code is already
  /// known is skipped, so scanning twice never creates duplicates.
  Future<int> importMpesa(List<MpesaTx> txs) async {
    if (txs.isEmpty) return 0;
    var added = 0;
    await db.transaction(() async {
      for (final t in txs) {
        final existing =
            await (db.select(db.mpesaMessages)..where((m) => m.code.equals(t.code))).getSingleOrNull();
        if (existing != null) continue;
        final id = _uuid.v4();
        final now = DateTime.now();
        await db.into(db.mpesaMessages).insert(MpesaMessagesCompanion.insert(
              id: id,
              code: t.code,
              kind: t.kind,
              amountCents: t.amountCents,
              counterparty: Value(t.name),
              phone: Value(t.phone),
              occurredAt: t.at,
              status: MpesaStatus.pending,
              createdAt: now,
              updatedAt: now,
            ));
        await _enqueue('mpesa', id);
        added++;
      }
    });
    return added;
  }

  Stream<List<MpesaMessage>> watchPendingMpesa() => (db.select(db.mpesaMessages)
        ..where((m) => m.status.equalsValue(MpesaStatus.pending))
        ..orderBy([(m) => OrderingTerm.desc(m.occurredAt)]))
      .watch();

  Future<int> pendingMpesaCount() async {
    final rows =
        await (db.select(db.mpesaMessages)..where((m) => m.status.equalsValue(MpesaStatus.pending))).get();
    return rows.length;
  }

  Future<void> setMpesaStatus(String id, MpesaStatus status) {
    return db.transaction(() async {
      await (db.update(db.mpesaMessages)..where((m) => m.id.equals(id))).write(
        MpesaMessagesCompanion(status: Value(status), updatedAt: Value(DateTime.now())),
      );
      await _enqueue('mpesa', id);
    });
  }

  Future<void> ignoreAllPendingMpesa() async {
    final rows =
        await (db.select(db.mpesaMessages)..where((m) => m.status.equalsValue(MpesaStatus.pending))).get();
    for (final r in rows) {
      await setMpesaStatus(r.id, MpesaStatus.ignored);
    }
  }

  /// Money received becomes a sale paid by M-PESA, at the time of the message.
  Future<void> mpesaToSale(MpesaMessage m, String itemId) async {
    await recordSale(
      itemId: itemId,
      quantity: 1,
      unitPriceCents: m.amountCents,
      mode: PaymentMode.mpesa,
      at: m.occurredAt,
    );
    await setMpesaStatus(m.id, MpesaStatus.recorded);
  }

  /// Money received from a customer who owes us settles their oldest credit.
  Future<void> mpesaToCustomerPayment(MpesaMessage m, String customerId) async {
    await receivePayment(customerId: customerId, amountCents: m.amountCents);
    await setMpesaStatus(m.id, MpesaStatus.recorded);
  }

  /// Money sent or paid out becomes an expense.
  Future<void> mpesaToExpense(MpesaMessage m, ExpenseCategory category) async {
    await recordExpense(
      category: category,
      amountCents: m.amountCents,
      note: m.counterparty,
      at: m.occurredAt,
    );
    await setMpesaStatus(m.id, MpesaStatus.recorded);
  }
}
