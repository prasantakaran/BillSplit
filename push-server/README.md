# BillSplit Android push notifications

The sender runs on a trusted computer and uses the Firebase project `billsplit-efe83`. It listens to Firestore over an outbound connection. The computer must be awake, online and signed in to the Windows account that runs the task. Locking the screen is fine. Sleep, shutdown and sign-out interrupt delivery until the sender reconnects.

## Delivery

- The app commits an expense add, edit or delete and a new `roomPushEvents` document together. Firestore rules verify the actor, room membership, amount, expense ID and corresponding change.
- The server watches events ordered by `availableAt`, using Firestore's automatic single-field index. It checks current membership and active profiles, skips the actor and writes a stable inbox document for each other member. Only the server creates inbox entries.
- The server sends a visible, high-priority FCM notification to each registered Android device. Android displays it while the app is backgrounded. Flutter displays it in the foreground and routes taps after sign-in.
- A versioned lease protects against concurrent senders. Transient failures retry with backoff. Successful tokens are tracked by hash, unregistered tokens are removed and completed events are deleted. A crash between FCM acceptance and saving progress can repeat a send. The same event tag replaces its existing tray entry.
- The inbox is populated when the server processes the event. After 24 hours it only writes history. Historical inbox entries are never replayed.

## Manual payments

The same Windows task verifies manual receipts. The receiver taps **Clear** in the room or in **History → Payments**. This records money already received. BillSplit never moves money. Both members can see the receipt, and only the receiver can reverse it with a reason.

The app submits a receiver-authenticated request to `roomPaymentRequests`. The service checks membership, the booking cycle, previous receipts and the outstanding transfer in one transaction. It writes the receipt, result and notification job together. Corrections append a reversal to the same cycle. The notification goes only to the two parties. Payment notes remain in the room.

Submitting a request requires an internet connection. If verification takes longer than ten seconds, the app reports that confirmation is pending. Keep this computer online for prompt verification. A queued request is checked again against the current balance when the service reconnects. No paid stamp appears until a receipt exists.

After a service update, check the log for both `BillSplit push sender listening` and `BillSplit payment verification listening`.

## Windows host

Install Node.js and the Firebase CLI. This integration was tested with Firebase CLI 15.22.4. The Windows launcher uses the CLI's installed authentication modules, so run the connection check again after CLI upgrades. Keep the project directory and its dependencies writable only by trusted users.

From the project root in PowerShell, run the following for a new host. Use a supported Node.js release such as Node 24.12 or newer.

```powershell
npm.cmd ci --prefix push-server
firebase.cmd login
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\push-server\start.ps1 -Check
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\push-server\install-windows.ps1
```

The installer starts the limited, current-user task **BillSplit Push Sender** and registers it for future Windows sign-ins. It runs from this folder. Keep it in place. There is no need to install the task twice.

```powershell
Get-ScheduledTask -TaskName "BillSplit Push Sender" | Select-Object TaskName, State
Get-Content .\push-server\sender.log -Tail 10
Get-Content .\push-server\sender-error.log -Tail 10
```

If authentication expires, sign back in with `firebase.cmd login --reauth`. After a code or authentication change, restart the task.

```powershell
Stop-ScheduledTask -TaskName "BillSplit Push Sender"
Start-ScheduledTask -TaskName "BillSplit Push Sender"
```

To retire this host, stop the task and use `Unregister-ScheduledTask -TaskName "BillSplit Push Sender"`. On a dedicated server, use Application Default Credentials with Cloud Datastore User and Firebase Cloud Messaging API Admin access and run `npm start` from this directory under a process supervisor. Never embed server credentials in the APK or commit a key file.

## App rollout

Deploy `firestore.rules` from the project root before installing the new APK. The room event collection uses an automatic index. No custom queue index, worker URL or public server is needed.

```powershell
firebase.cmd deploy --only firestore:rules --project billsplit-efe83
flutter build apk --debug --flavor staging -t lib/main_staging.dart
```

Update both the sender's and recipient's apps. Older clients write directly to another user's inbox and cannot submit events under these rules. Existing history remains readable. Each recipient must open the updated app once, sign in and allow notifications. Confirm a device document exists under `users/{uid}/devices`. Do not copy its token to logs.

For a real delivery check, use two different accounts in the same room. Minimize the recipient app, add an expense from the other account and tap the alert. Repeat with an edit and a deletion. The actor should receive no alert. Android's Settings → Force stop prevents receipt until the next manual launch.

## Tests

Run `flutter test` at the project root and `npm test` in this directory. To include the rules and delivery integration test, run a demo Firestore emulator from the root in a separate terminal.

```powershell
firebase.cmd emulators:start --only firestore --project demo-billsplit
```

Set `$env:FIRESTORE_EMULATOR_HOST` to the emulator's loopback address and port, for example `127.0.0.1:8080`, then run `npm test` here. The integration test uses synthetic users and a fake FCM sender. Remove that environment variable before starting the real sender.
