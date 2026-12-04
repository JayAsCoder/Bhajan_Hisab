# ભજન હિસાબ (Bhajan Hisab)

Gujarati-first Flutter app for tracking bhajan collections by attendance, member balances, and shared or individual expenses.

## Current starter features

- Gujarati UI and large touch targets
- Email + password sign-in using Supabase Auth
- Household creation and invite-code joining
- Add members
- Create bhajans with a title/place, date, collection and attendance
- Attendance-only equal sharing
- Exact paise accounting; leftover paise are assigned one at a time in stable member-ID order
- Individual and shared expense RPCs
- Member balance and household summary views

## Requirements

- Flutter SDK (Dart 3.4+)
- A Supabase project

## Setup

1. Create a Supabase project.
2. In the Supabase SQL Editor, run `supabase/migrations/202612040001_initial_schema.sql`.
3. In Supabase Authentication settings, enable Email + Password sign-in. For a family app, decide whether email confirmation should be required before inviting everyone.
4. Create the Flutter project platform folders if needed:

   ```bash
   flutter create . --platforms=android
   flutter pub get
   ```

5. Run the app with the project URL and **publishable key** (never use a service-role key in a mobile app):

   ```bash
   flutter run \
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co \
     --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
   ```

6. The first family member creates a household. They share the invite code from the Supabase `households` table with other family members; those people create their own email/password account and join using that code.

## Accounting rules

- A bhajan's collection is divided only among the people marked present for that bhajan.
- A member who was absent receives no share for that bhajan.
- Shared expenses are divided only among the people selected for that expense.
- Individual expenses must have exactly one selected member.
- All amounts are integer paise; the transaction ledger is the source of truth.
- Corrections should be implemented as reversal/adjustment entries, not silent edits or deletion of historic transactions.

## Important next steps before real family use

- Add an owner/admin role and a safe in-app invitation-code display/rotation screen.
- Add transaction history and correction/reversal UI.
- Add export to PDF/CSV and tested backup/restore procedures.
- Add automated tests for money splitting, access policies and concurrent writes.
- Run `flutter analyze`, widget tests and Android release testing on a real device.

This is an initial implementation scaffold, not a production-audited release. The Flutter SDK is not installed in the generation environment, so compilation and device testing have not been run here.
