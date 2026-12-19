# Rooms

Open the list through [RoomsScreen](board/presentation/screens/rooms_screen.dart)
or one room through [RoomDetailScreen](board/presentation/screens/room_detail_screen.dart).
The board assembles the other features and owns navigation.

| Module | Responsibilities |
| --- | --- |
| `membership` | Create, join and leave rooms, manage invites and member settings, remember the pinned room |
| `expenses` | Add, edit, delete, filter and inspect expenses, split items and preview balances |
| `settlements` | Open billing cycles, calculate transfers, submit and reverse payment confirmations |
| `history` | Group entries by month, filter reports, show member totals and insights, save and share PDFs |
| `shared` | Money and billing month primitives, member balances, query decoding and presentation styles |

## Dependencies

The domain contains Dart models, rules and repository contracts. Data adapters
map stored documents to these models and implement the contracts. Presentation
widgets and controllers consume the contracts. The tests in
[`rooms_architecture_test.dart`](../../../test/rooms_architecture_test.dart)
check the import boundaries.

[`room_providers.dart`](room_providers.dart) binds Firestore, local preferences,
invite sharing and report export. The app supplies the authenticated user and
a lazy Firestore factory. Tests can supply repositories through Provider.

[`RoomScope`](board/presentation/providers/room_scope.dart) owns the current
board and creates history on first use. The monthly report reuses that history
and receives roster changes through the board. Each editor route owns its
draft, so leaving the editor discards only that draft.

## Data rules

- Keep amounts in integer paise until display. Both previews and saved
  expenses use `ExpenseShareCalculator`. Editing excludes the previous version
  of the entry from the starting balance.
- `HistoryIndex` uses the expense date for calendar totals and the booked
  cycle for debts and receipts. A payment received later stays in its
  original cycle.
- The expense document and push event share a Firestore batch. The payment
  request is verified by the existing trusted service. A queued request
  leaves the balance unchanged until the receipt arrives.
- Document fields and fallbacks live in each module's `data/mappers` folder.
  Use the model round-trip and payment request tests when changing a mapper.

## Checks

Run these from the Flutter project root.

```shell
flutter analyze --no-pub lib test
flutter test --no-pub
```
