// Deprecated compatibility shim.
//
// The customer app previously had two settings screens (one here, one in
// `features/account/screens`). The routed screen is the account one; this file
// is kept only so older imports keep compiling, and it re-exports the single
// canonical implementation instead of maintaining a second copy that can drift
// (it used to hard-code light-mode colours and a different font family).
export '../../account/screens/settings_screen.dart' show SettingsScreen;
