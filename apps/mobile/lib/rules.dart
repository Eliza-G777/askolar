/// Rules shared with the website and the database: packages/contracts/rules.json.
/// tests/contracts/check_rules.mjs checks that this file agrees with them and that no other copy exists.
library;

/// The only links a notification may carry and the app may open: a page of Supademy.
final appLink = RegExp(r'^#[A-Za-z0-9/_.-]{1,200}$');
