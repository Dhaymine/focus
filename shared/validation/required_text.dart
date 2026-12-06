/// True when [value] contains at least one character that is not whitespace.
///
/// This is the single definition of "the user typed something" used by every
/// required text field in the app, so a field that holds only spaces is
/// treated the same everywhere.
bool hasText(String? value) => value != null && value.trim().isNotEmpty;
