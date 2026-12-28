# Security

Boards: `CreatePin`, `ConfirmPin`, `Lock`, `Security`.

The database key stays in the Android Keystore. The 6-digit PIN locks the app's screens; it is not the encryption key. Only a salted PBKDF2 hash of it is stored, inside the encrypted database. After 5 wrong PINs each further try waits, doubling from 30 seconds. The board's "erase after 10 wrong PINs" is left out: it destroys data on accidental taps.

- [ ] SEC-1 A PIN is stored only as a salted hash and checked correctly
- [ ] SEC-2 Wrong PINs make further tries wait
- [ ] SEC-3 With a PIN set, the app starts locked and locks again after the chosen time away
- [ ] SEC-4 Fingerprint or face unlocks when turned on
- [ ] SEC-5 Screenshots and the app-switcher preview can be blocked
- [ ] SEC-6 Amounts can be hidden
- [?] SEC-7 Fingerprint, screenshot blocking and auto-lock work on a real phone
