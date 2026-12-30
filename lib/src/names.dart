final _safe = RegExp(r'^[A-Za-z0-9_-]+$');

/// User ids and collection names become file names, so keep them simple.
String checkName(String name) => _safe.hasMatch(name)
    ? name
    : throw ArgumentError.value(name, 'name', 'Use letters, digits, _ or -');
