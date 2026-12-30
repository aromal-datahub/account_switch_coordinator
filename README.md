# account_switch_coordinator

Safe account switching on a shared device, with no third-party libraries.

| Part | What it does |
|---|---|
| `UserStorage` | records and files for each user, in JSON files |
| `UserCache` | download cache for each user |
| `SessionManager` | one login session in memory |
| `UserNotifications` | local notifications (Android) |
| `AccountSwitchCoordinator` | runs the switch steps and recovers |

```dart
import 'package:account_switch_coordinator/vault.dart';

final vault = AccountVault(
  sessions: SessionManager(verify: (user, pin) async => checkPin(user, pin)),
);
await vault.init();
vault.createCoordinator();
await vault.coordinator.recover();              // app start
await vault.coordinator.switchTo(null);         // close any open user
await vault.sessions.login('usera', pin);
await vault.coordinator.switchTo('usera');      // open the user
```

## Limits
- Not a full database: each collection is one JSON file. Good for small data.
- No encryption and no server sync.
- Sessions are not saved, so a restart logs out.
- Android only for the app folder and notifications.
