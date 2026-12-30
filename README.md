# account_switch_coordinator

One package for safe account switching on a shared device.

| Import | Gives you |
|---|---|
| `vault.dart` | `AccountVault`: all steps and the coordinator |
| `storage.dart` | per-user database and files (local_first, SQLite, path_provider) |
| `cache.dart` | per-user download cache |
| `notifications.dart` | local notifications |
| `auth.dart` | zero_auth login |
| `account_switch_coordinator.dart` | only the coordinator |

```dart
final vault = AccountVault(accounts: accounts);
await vault.storage.init([myRepository]);
await vault.notifications.init();
vault.createCoordinator();
await vault.coordinator.recover();          // app start
await vault.coordinator.switchTo('usera');  // after login succeeds
await vault.coordinator.switchTo(null);     // logout
```

Android apps need core library desugaring for flutter_local_notifications.
