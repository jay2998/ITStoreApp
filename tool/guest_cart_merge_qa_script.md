# Guest Cart Merge — Manual QA Script

Prerequisites:
- Set the QA account credentials as environment variables
  (never hard-code them):
  ```
  $env:ITSTORE_TEST_EMAIL    = '<qa email>'
  $env:ITSTORE_TEST_PASSWORD = '<qa password>'
  ```
- Start from a clean install (or clear app data) so the
  guest cart is empty and no session is stored.

## Scenario A — happy path: guest items merge into the account

1. Launch the app. Stay signed out (guest).
2. Add **2 different items** to the bag (guest cart).
3. Confirm the bag badge shows 2.
4. Sign in with the QA account.
5. Expected: the bag still shows the 2 items, and a snackbar
   reads "We added 2 items from your bag to your account."
6. Open the bag: both items are present with the correct
   quantities.

## Scenario B — sign out clears the bag

1. From the signed-in state (bag has the merged items),
   open the profile tab and tap **Sign Out**.
2. Expected: the bag is empty (badge 0, empty-state view).
3. Expected: the next guest session starts with an empty
   cart — the previous user's items are never visible.

## Scenario C — interrupted merge resumes exactly once

1. Add 2 items as a guest.
2. Sign in with the QA account.
3. **During the merge** (immediately after sign-in), turn on
   airplane mode so some adds fail.
4. Expected: a snackbar reads
   "Some items could not be added. They are saved so you can
   try again." with a **Retry** action.
5. Turn airplane mode off (back online).
6. Reopen the app (kill and relaunch, or background and
   foreground).
7. Expected: the pending merge resumes at app start and the
   remaining items arrive **exactly once** — no duplicates.
8. Open the bag: each item appears once with the correct
   quantity.

## Scenario D — retry adds only the failed item

1. Add 2 items as a guest (items A and B).
2. Sign in; make only item A's add fail (airplane mode).
3. Expected: the pending record keeps only item B.
4. Go online, tap **Retry**.
5. Expected: only item B is added; item A is not re-added.

## Scenario E — different user never sees another's items

1. Add items as a guest, sign in as user 1 (merge pending).
2. Sign out, then sign in as a **different** account.
3. Expected: the previous user's pending record is deleted,
   not merged into the new account.

## Notes for QA

- The merge read (`GET /cart` for the old guest UUID) is
  sent **without** the Authorization header and with the
  old guest UUID in `X-Guest-Cart`.
- The pending record is stored in plain SharedPreferences
  and contains only `{userId, oldGuestUuid, remaining:
  {productId: quantity}}` — no tokens, no personal data.
- After a successful merge the record is deleted; after a
  partial failure it is kept so a retry never adds an item
  twice.
