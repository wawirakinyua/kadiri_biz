# Kadiri Biz

**An offline-first mobile app for digital bookkeeping and profit tracking for small-scale informal traders in Kenya.**

Kadiri Biz lets a kiosk owner, market vendor or other micro-trader record sales, expenses and customer credit on their phone, see their real profit automatically, turn M-PESA messages into records with one tap, and produce a simple PDF statement for a bank or SACCO. It works without internet, speaks English and Kiswahili, and keeps the trader's data encrypted.

| | |
|---|---|
| **Author** | Joan Wawira Kinyua (ID 669862) |
| **Course** | APT 4900A, Final-Term Project, United States International University-Africa (USIU-Africa) |
| **Supervisor** | Prof. Stanley Githinji |
| **Platform** | Android (built with Flutter) |
| **Status** | Working prototype for academic assessment |

---

## Table of contents

1. [The problem](#the-problem)
2. [Objectives and SDGs](#objectives-and-sdgs)
3. [Features](#features)
4. [How the numbers are calculated](#how-the-numbers-are-calculated)
5. [System architecture](#system-architecture)
6. [Technology stack](#technology-stack)
7. [Project structure](#project-structure)
8. [Database](#database)
9. [Backend: how it works and how to run it](#backend-how-it-works-and-how-to-run-it)
10. [How the statistics are retrieved (not hard-coded)](#how-the-statistics-are-retrieved-not-hard-coded)
11. [Security and privacy](#security-and-privacy)
12. [M-PESA message reading](#m-pesa-message-reading)
13. [Getting started](#getting-started)
14. [Running the tests](#running-the-tests)
15. [Limitations and future work](#limitations-and-future-work)
16. [Acknowledgements](#acknowledgements)

---

## The problem

Most small-scale informal traders in Kenya still keep their records in a notebook or in their heads. A notebook shows that money changed hands, but it does not show:

- **whether the business made a profit**, because revenue is easily mistaken for profit;
- **how much customers still owe**, and how business money has mixed with household money; or
- **anything a bank or SACCO can rely on** when the trader applies for a loan.

Mobile-money tools such as M-PESA record only the payments that pass through them. Cash sales, stock costs and credit sales stay invisible. Several bookkeeping apps exist, but none combined offline-first operation, automatic profit calculation, customer-credit tracking, a Kiswahili interface and a free tier. Kippa, a free Nigerian bookkeeping app, also became inaccessible to its users in 2024, which shows the risk of a tool that keeps the only copy of a trader's data on a vendor's servers.

## Objectives and SDGs

**Overall goal:** to design and develop Kadiri Biz, an offline-first mobile application for digital bookkeeping and profit tracking for small-scale informal traders in Kenya.

1. Analyze current record-keeping practices among small traders (Kahawa West) and the limits of existing tools.
2. Design an offline-first architecture with encrypted local storage, cloud backup and a simple bilingual interface.
3. Develop the app with sales, expense, credit, profit and reporting modules and data security.
4. Evaluate its functionality, usability, security and effectiveness through pilot testing.

**Sustainable Development Goals supported:** SDG 8 (Decent Work and Economic Growth), SDG 9 (Industry, Innovation and Infrastructure), SDG 1 (No Poverty), SDG 5 (Gender Equality) and SDG 4 (Quality Education).

## Features

- **PIN lock.** The app opens with a 4 to 6 digit PIN. Five wrong tries lock it for five minutes.
- **Sales.** Record a sale in a few taps: item, quantity, price, and payment by cash, M-PESA or credit.
- **Expenses.** Three categories: stock purchase (cost of goods), operating expense, and personal withdrawal.
- **Customer credit.** Credit sales are linked to a customer. Part-payments reduce the balance, and each balance shows which sales make it up.
- **Automatic profit.** Profit for today, this week and this month, calculated on the phone.
- **Business health light.** A red, amber or green indicator with plain-language advice, based on the last 7 days compared with the 7 before.
- **M-PESA message reading.** With permission, the app reads M-PESA confirmation messages. The trader converts each into a sale, a customer payment or an expense, or ignores it.
- **PDF statement.** A shareable financial summary for a bank, SACCO or chama.
- **Encrypted cloud backup and restore.** A 20-character recovery code backs up and restores records on a new phone. The cloud holds only encrypted data.
- **English and Kiswahili.** The whole interface can be switched between the two languages.
- **Delete my data.** Erases the local database and its key, and asks for the cloud copy to be deleted.

## How the numbers are calculated

All money is stored as whole cents (integers) to avoid rounding errors.

| Figure | Rule |
|---|---|
| **Revenue** | Sum of all sale totals in the period |
| **Cost of goods** | Sum of expenses categorised as *stock purchase* |
| **Operating expenses** | Sum of expenses categorised as *operating* |
| **Profit** | `Revenue − Cost of goods − Operating expenses` |
| **Personal withdrawals** | Shown separately and **never** deducted from profit |
| **Money owed** | Total unpaid credit, shown separately and **not** counted as cash in hand |

Periods are *today*, *this week* (Monday to Sunday) and *this month*.

**Business health rules** (the last 7 days compared with the 7 days before):

| Light | When |
|---|---|
| 🔴 Red | The business made a loss, or customers owe more than a whole week of sales |
| 🟠 Amber | Profit margin under 10%, credit above half a week of sales, personal withdrawals bigger than profit, profit down 20% or more, or sales down 30% or more |
| 🟢 Green | None of the above and the business made a profit |

The rules are deliberately simple so that a trader can understand them and an examiner can check them.

## System architecture

```mermaid
flowchart LR
    T[Trader] --> L[PIN lock screen]
    L --> UI[Icon-driven interface<br/>English / Kiswahili]
    UI --> R[Sales and expense recording]
    UI --> C[Credit ledger]
    UI --> M[M-PESA message reader]
    R --> DB[(Encrypted local database<br/>SQLite + SQLCipher)]
    C --> DB
    M --> DB
    DB --> P[Profit engine and health light]
    P --> UI
    DB --> PDF[PDF statement generator]
    PDF --> B[Bank / SACCO<br/>trader chooses to share]
    DB <--> S[Background sync module<br/>AES-256-GCM before upload]
    S <--> F[(Firebase<br/>Firestore + Authentication)]
```

**Data flow in words.** The trader unlocks the app and records sales, expenses and payments. Everything is saved first to the encrypted database on the phone, which is the source of truth, so the app works fully offline. The profit engine and health light read from that database and update the screen straight away. A sync queue then uploads encrypted copies of changed records to Firebase when a connection is available. On a new phone, the recovery code downloads and decrypts the backup to restore the records. Data does not pass from the cloud to a bank or SACCO; the PDF is made on the phone and the trader decides whether to share it.

## Technology stack

| Layer | Technology |
|---|---|
| App framework | Flutter (Dart SDK ^3.4.0), Android |
| Local database | SQLite with **SQLCipher** (256-bit AES), accessed through **Drift** |
| Key storage | `flutter_secure_storage` (Android Keystore-backed encrypted storage) |
| Cryptography | `cryptography` package: PBKDF2-HMAC-SHA256 (PIN), HKDF-SHA256 (backup keys), AES-256-GCM (backup records) |
| Cloud backup | Google Firebase: Cloud Firestore and Firebase Authentication, called through their REST APIs with the `http` package |
| Reports | `pdf` and `share_plus` |
| M-PESA reading | Small Kotlin method channel in `MainActivity.kt` that reads SMS from the M-PESA sender |
| Tests | `flutter_test` |

## Project structure

```
kadiri_biz/
├── lib/
│   ├── main.dart                 App start
│   ├── app/                      Theme, English/Kiswahili strings, formatting, app state
│   ├── data/
│   │   ├── tables.dart           Table definitions (Drift)
│   │   ├── database.dart         Encrypted database setup and migrations
│   │   ├── repository.dart       All reads and writes, including profit summaries
│   │   ├── db_key.dart           Random database key kept in secure storage
│   │   └── firebase_config.dart  Firebase project ID and API key (placeholders, see below)
│   ├── services/
│   │   ├── profit_engine.dart    Profit calculation and date ranges
│   │   ├── health_engine.dart    Red / amber / green rules
│   │   ├── mpesa_parser.dart     Reads M-PESA confirmation messages
│   │   ├── sms_service.dart      Bridge to the Android SMS reader
│   │   ├── pin_service.dart      PIN hashing and lockout
│   │   ├── backup_crypto.dart    Recovery code and encryption
│   │   ├── sync_service.dart     Queue, upload, restore, delete cloud copy
│   │   └── report_service.dart   PDF statement
│   └── ui/                       Screens: lock, home, sale, expense, credit, M-PESA, reports, backup, settings
├── test/                         Unit tests
├── android/                      Android project (includes the SMS reader)
├── firebase_rules.txt            Firestore security rules to paste into the Firebase console
└── pubspec.yaml                  Dependencies
```

## Database

The database file is `kadiri.db`, stored on the phone and encrypted with SQLCipher. All IDs are UUIDs created on the phone, so records can be created offline and uploaded later without clashes.

| Table | What it holds |
|---|---|
| `trader_profiles` | Business name, owner, language, PIN hash and salt, failed-attempt counter and lock time |
| `items` | Products the trader sells, with a default price |
| `customers` | Customer names and phone numbers |
| `sales` | Item, quantity, unit price, total (in cents), payment mode (cash, M-PESA, credit), customer, time |
| `expenses` | Category (stock purchase, operating, personal withdrawal), note, amount (in cents), time |
| `credit_entries` | One per credit sale: amount, customer and status (open, part-paid, settled) |
| `payments` | Part-payments made against a credit entry |
| `mpesa_messages` | Parsed M-PESA details waiting for the trader to confirm (code, kind, amount, name, time, status) |
| `sync_queue` | Changes waiting to be uploaded, with attempts and status |

## Backend: how it works and how to run it

Kadiri Biz is offline-first, so it does **not** have a traditional web server. Its backend has two parts:

1. **The encrypted on-device database** (SQLite + SQLCipher), reached through the `Repository` class. This is where every record and every statistic comes from.
2. **Firebase** (Cloud Firestore + Firebase Authentication) as the cloud backup. The app talks to it directly over HTTPS.

**To run the backend you only need to run the app** (see [Getting started](#getting-started)); the database is created on first launch. Cloud backup is optional and needs the Firebase setup below. While the Firebase values are still placeholders, the app works normally and simply shows that backup is not set up.

### Firebase setup (for cloud backup)

1. Create a project at the [Firebase console](https://console.firebase.google.com/).
2. Open **Build → Firestore Database** and create a database.
3. Open **Build → Authentication → Sign-in method** and enable **Email/Password**. The app creates the backup account automatically from the recovery code.
4. Open Firestore **Rules**, paste the contents of [`firebase_rules.txt`](firebase_rules.txt) and publish. The rules let each signed-in account read and write only its own documents:
   ```
   match /users/{userId}/{document=**} {
     allow read, write: if request.auth != null && request.auth.uid == userId;
   }
   match /deletion_requests/{userId} {
     allow read, write: if request.auth != null && request.auth.uid == userId;
   }
   ```
5. In **Project settings → General**, copy the **Project ID** and **Web API Key** into `lib/data/firebase_config.dart`:
   ```dart
   const String kFirebaseProjectId = 'your-project-id';
   const String kFirebaseApiKey = 'your-web-api-key';
   ```
6. **Never commit your real values.** Keep the `PASTE_...` placeholders in the public repository. After editing locally, you can run `git update-index --assume-unchanged lib/data/firebase_config.dart` so Git does not upload your keys.

### Cloud endpoints the app calls

| Purpose | Endpoint |
|---|---|
| Create or sign in to the backup account | `POST https://identitytoolkit.googleapis.com/v1/accounts:signUp` and `:signInWithPassword` |
| Refresh the sign-in token | `POST https://securetoken.googleapis.com/v1/token` |
| Upload records (batched) | `POST https://firestore.googleapis.com/v1/projects/{PROJECT_ID}/databases/(default)/documents:commit` |
| Download records on restore | `GET https://firestore.googleapis.com/v1/projects/{PROJECT_ID}/databases/(default)/documents/users/{uid}/records?pageSize=200` |
| Ask for the cloud copy to be deleted | `PATCH https://firestore.googleapis.com/v1/projects/{PROJECT_ID}/databases/(default)/documents/deletion_requests/{uid}` |

Firestore layout: `users/{uid}/records/{recordType}_{recordId}` holds one **encrypted** document per record, and `deletion_requests/{uid}` holds a deletion request.

## How the statistics are retrieved (not hard-coded)

The figures on the home screen and in Reports (revenue, costs, profit, money owed, health light) are calculated from stored records every time the screen opens. There is no fixed number in the code. Because the app is offline-first, this happens **on the phone**, not through an HTTP statistics endpoint.

1. **Records.** Sales are stored in the `sales` table and expenses in the `expenses` table of the encrypted database.
2. **Query.** `Repository.summary(period)` in `lib/data/repository.dart` works out the start and end dates of the period using `ProfitEngine.rangeFor()`, then selects the matching rows. In SQL terms:
   ```sql
   SELECT total_cents FROM sales    WHERE sold_at  >= :from AND sold_at  < :to;
   SELECT category, amount_cents FROM expenses WHERE spent_at >= :from AND spent_at < :to;
   ```
   It also asks for the total unpaid credit (`totalOwed()`).
3. **Calculation.** `ProfitEngine.calculate()` in `lib/services/profit_engine.dart` adds up revenue, sorts expenses by category and returns profit.
4. **Display.** `HomeScreen` and `ReportsScreen` show the result. The **PDF report uses the same function**, so the dashboard and the statement always agree. `HealthEngine` compares this week's summary with last week's to choose the light.

To check it yourself: add a sale, watch the profit change on the home screen, or run `flutter test test/profit_engine_test.dart`.

## Security and privacy

| Protection | How it works |
|---|---|
| **PIN** | 4 to 6 digits. Never stored; only a salted PBKDF2-HMAC-SHA256 hash (20,000 iterations). Five wrong attempts lock the app for five minutes. |
| **Encrypted database** | SQLCipher, 256-bit AES. The app refuses to open the database if SQLCipher is missing, so data is never silently stored unencrypted. |
| **Key management** | The database key is random (256 bits) and kept in Android Keystore-backed secure storage. It is **not derived from the PIN**, so guessing the PIN does not reveal it. |
| **Encrypted backup** | A random 20-character recovery code is the only secret. HKDF-SHA256 derives from it an encryption key and the backup account sign-in. Each record is encrypted on the phone with AES-256-GCM, with its document ID bound in, before upload. |
| **Cloud holds ciphertext only** | Without the recovery code, nobody, including the developer, can read the backup. |
| **Per-user access** | Firestore rules let an account reach only its own documents. |
| **Data minimization** | For M-PESA messages, only the code, amount, name, phone and time are kept. The message text is discarded. This follows Kenya's Data Protection Act, 2019. |
| **Right to erase** | "Delete my data" erases the database file and key, and files a cloud deletion request. |

**Keep your recovery code safe.** If the phone is lost and the code is lost, the backup cannot be opened.

## M-PESA message reading

With the trader's permission (`READ_SMS`), the app reads messages from the M-PESA sender only. The parser accepts messages that begin with a 10-character transaction code followed by "Confirmed" and recognises four kinds: money **received**, money **sent**, **paid** (till or pay bill) and **airtime**. A fictional example:

```
QWE1234ABC Confirmed. You have received Ksh500.00 from JOHN DOE 0712345678 on 14/12/26 at 10:30 AM.
```

Each message is stored as *pending*. The trader then converts it into a sale, a customer payment or an expense, or ignores it. The unique transaction code prevents duplicates, so scanning twice never records the same payment twice. This is **not** a connection to the M-PESA API, and no payments are processed.

## Getting started

**Requirements**

- [Flutter SDK](https://docs.flutter.dev/get-started/install) with Dart 3.4 or newer
- Android Studio (or the Android command-line tools) and an Android phone or emulator
- A real phone is needed to test M-PESA message reading

**Run the app**

```bash
git clone https://github.com/<your-username>/<your-repository>.git
cd kadiri_biz
flutter pub get
flutter run
```

If you change a table definition, regenerate the database code:

```bash
dart run build_runner build --delete-conflicting-outputs
```
You can also just click on this link to get the application
https://github.com/wawirakinyua/kadiri_biz/releases/download/v1.0.0/Kadiri-Biz.apk

**First launch.** Set up the business name, then create a PIN. Add a few items, record some sales and expenses, and open Reports. To try cloud backup, finish the Firebase setup above, then open **Backup** and write down the recovery code.

**Not included in this repository (on purpose):** Firebase keys, `.env` files, `android/local.properties` and build folders.

## Running the tests

```bash
flutter test
```

| Test file | What it checks |
|---|---|
| `profit_engine_test.dart` | Profit, withdrawals, money owed and date ranges |
| `health_engine_test.dart` | Red, amber and green rules |
| `mpesa_parser_test.dart` | Reading each kind of M-PESA message |
| `backup_crypto_test.dart` | Recovery codes, key derivation and encryption round trips |
| `format_test.dart` | Money and date formatting |

## Limitations and future work

- **Android only.** There is no iOS version.
- **PIN only.** Biometric (fingerprint) unlock is not implemented yet.
- **One trader, one phone.** Sync uses a last-write-wins rule (the newer update is kept), so editing from several devices at once is out of scope.
- **No file export of raw records.** The PDF statement and the encrypted cloud backup are the current ways to share and recover data. A CSV export is planned.
- **No M-PESA statement import.** The app reads confirmation messages. Importing the full Safaricom statement file is planned.
- **No payment processing, lending, credit scoring or tax filing.**
- **Future ideas:** stock and inventory tracking, supplier records, Airtel Money messages, iOS, and a pilot study with traders in Kahawa West.

## Acknowledgements

Developed by **Joan Wawira Kinyua** as the APT 4900A final-term project at **USIU-Africa**, under the supervision of **Prof. Stanley Githinji**. Thanks to the traders who shared how they keep their records.

This is an academic project. If you reuse the code, please credit the author.
