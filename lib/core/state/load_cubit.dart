import 'package:dartz/dartz.dart' show Either;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../errors/failure.dart';

sealed class LoadState<T> {
  const LoadState();
}

class Loading<T> extends LoadState<T> {
  const Loading();
}

class Loaded<T> extends LoadState<T> {
  const Loaded(this.data);
  final T data;
}

class LoadFailed<T> extends LoadState<T> {
  const LoadFailed(this.failure);
  final Failure failure;
}

/// One Cubit shape for every screen that loads something: loading → loaded / failed, with reload.
class LoadCubit<T> extends Cubit<LoadState<T>> {
  LoadCubit(this._load) : super(Loading<T>()) {
    reload();
  }

  final Future<Either<Failure, T>> Function() _load;

  Future<void> reload({bool quiet = false}) async {
    if (!quiet || state is! Loaded<T>) emit(Loading<T>());
    final res = await _load();
    if (isClosed) return;
    emit(res.fold((f) => LoadFailed<T>(f), (d) => Loaded<T>(d)));
  }

  /// Replace the loaded value after a successful change (no extra request).
  void set(T value) => emit(Loaded<T>(value));
}
