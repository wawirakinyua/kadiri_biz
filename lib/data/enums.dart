// Stored as integers in the database. NEVER reorder these values once the
// app has real data; only add new ones at the end.
enum PaymentMode { cash, mpesa, credit }

enum ExpenseCategory { stockPurchase, operating, personalWithdrawal }

enum CreditStatus { open, partPaid, settled }

enum MpesaKind { received, sent, paid, airtime }

enum MpesaStatus { pending, recorded, ignored }
