import 'package:flutter/foundation.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';

/// Standard lifecycle states shared by feature providers.
enum ViewState { initial, loading, ready, error }

/// Base state controller separating application logic from UI widgets.
///
/// Uses Flutter's built-in [ChangeNotifier] so the architecture remains
/// dependency-free and easy to adapt as the project grows.
abstract class BaseProvider extends ChangeNotifier {
  ViewState _state = .initial;
  AppException? _error;
  bool _isDisposed = false;

  ViewState get state => _state;
  AppException? get error => _error;
  bool get isLoading => _state == .loading;
  bool get hasError => _state == .error;
  bool get isReady => _state == .ready;

  @protected
  void setLoading() {
    _state = .loading;
    _error = null;
    notifyListeners();
  }

  @protected
  void setReady() {
    _state = .ready;
    _error = null;
    notifyListeners();
  }

  @protected
  void setError(AppException error) {
    _state = .error;
    _error = error;
    notifyListeners();
  }

  /// Runs an async repository/service action with uniform state transitions.
  @protected
  Future<Result<T>> runGuarded<T>(Future<Result<T>> Function() action) async {
    setLoading();
    final result = await action();
    switch (result) {
      case Success<T>():
        setReady();
      case Failure<T>(:final error):
        setError(error);
    }
    return result;
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
