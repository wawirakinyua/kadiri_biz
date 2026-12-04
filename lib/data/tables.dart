import 'package:drift/drift.dart';
import 'enums.dart';

// All money is stored as whole cents (BR5). All ids are client-made UUIDs (BR4).

class TraderProfiles extends Table {
  TextColumn get id => text()(); // always 'me' (one trader per phone)
  TextColumn get businessName => text().withDefault(const Constant(''))();
  TextColumn get ownerName => text().withDefault(const Constant(''))();
  TextColumn get phone => text().nullable()();
  TextColumn get language => text().withDefault(const Constant('en'))(); // 'en' | 'sw'
  TextColumn get pinHash => text().nullable()();
  TextColumn get pinSalt => text().nullable()();
  IntColumn get failedAttempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get lockedUntil => dateTime().nullable()();
  BoolColumn get biometricEnabled => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Items extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text().withDefault(const Constant('shopping_bag'))();
  IntColumn get defaultPriceCents => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Sales extends Table {
  TextColumn get id => text()();
  TextColumn get itemId => text().references(Items, #id)();
  RealColumn get quantity => real()();
  IntColumn get unitPriceCents => integer()();
  IntColumn get totalCents => integer()();
  IntColumn get paymentMode => intEnum<PaymentMode>()();
  TextColumn get customerId => text().nullable().references(Customers, #id)();
  DateTimeColumn get soldAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Expenses extends Table {
  TextColumn get id => text()();
  IntColumn get category => intEnum<ExpenseCategory>()();
  TextColumn get note => text().nullable()();
  IntColumn get amountCents => integer()();
  DateTimeColumn get spentAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class CreditEntries extends Table {
  TextColumn get id => text()();
  TextColumn get saleId => text().references(Sales, #id)();
  TextColumn get customerId => text().references(Customers, #id)();
  IntColumn get amountCents => integer()();
  IntColumn get status => intEnum<CreditStatus>()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Payments extends Table {
  TextColumn get id => text()();
  TextColumn get creditEntryId => text().references(CreditEntries, #id)();
  IntColumn get amountCents => integer()();
  DateTimeColumn get paidAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SyncItem')
class SyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get recordType => text()(); // 'sale', 'expense', ...
  TextColumn get recordId => text()();
  TextColumn get operation => text()(); // 'upsert' | 'delete'
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime()();
}

/// M-PESA messages found on the phone, waiting for the trader to confirm.
/// Only the parsed details are kept, never the full text of the message.
class MpesaMessages extends Table {
  TextColumn get id => text()();
  TextColumn get code => text().unique()();
  IntColumn get kind => intEnum<MpesaKind>()();
  IntColumn get amountCents => integer()();
  TextColumn get counterparty => text().nullable()();
  TextColumn get phone => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  IntColumn get status => intEnum<MpesaStatus>()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
