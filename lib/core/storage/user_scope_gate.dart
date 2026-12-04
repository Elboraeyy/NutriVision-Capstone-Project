/// Loads a repository's data for one account scope.
///
/// Reads storage for [scope] and returns a callback that applies the result
/// to the repository's in-memory state. The callback is run only while
/// [scope] is still the current account, so a slow read for a previous
/// account never replaces newer data.
typedef ScopedLoad = Future<void Function()> Function(String scope);

/// Keeps a repository's in-memory data tied to the account it was loaded for.
///
/// Repositories that cache per-user data call [ensureLoaded] before every read
/// or write. It waits for a load already in flight, reloads when the account
/// changed, and returns the scope the in-memory data belongs to. Writes must
/// use that scope for their storage key (never the current account looked up
/// later), and must update memory synchronously before their first `await`.
///
/// Call [invalidate] when the account changes (on `AuthRepository.userChanges`).
class UserScopeGate {
  UserScopeGate(this._currentScope);

  final String Function() _currentScope;

  String? _loadedScope;
  int _generation = 0;
  Future<void>? _inFlight;

  /// The scope whose data is in memory, or null before the first load and
  /// after [invalidate].
  String? get loadedScope => _loadedScope;

  /// Whether memory holds the current account's data and nothing is loading.
  bool get isCurrent => _inFlight == null && _loadedScope == _currentScope();

  /// Marks the in-memory data as stale; the next [ensureLoaded] reloads it.
  void invalidate() {
    _generation++;
    _loadedScope = null;
  }

  /// Ensures memory holds the current account's data and returns its scope.
  Future<String> ensureLoaded(ScopedLoad load) async {
    while (true) {
      final inFlight = _inFlight;
      if (inFlight != null) {
        await inFlight;
        continue;
      }
      final scope = _currentScope();
      if (_loadedScope == scope) return scope;

      final run = _load(scope, load);
      _inFlight = run;
      try {
        await run;
      } finally {
        if (identical(_inFlight, run)) _inFlight = null;
      }
    }
  }

  Future<void> _load(String scope, ScopedLoad load) async {
    final generation = _generation;
    final apply = await load(scope);
    if (generation == _generation && scope == _currentScope()) {
      apply();
      _loadedScope = scope;
    }
  }
}
