import 'package:flutter_bloc/flutter_bloc.dart';

final class RouterCubit extends Cubit<int> {
  RouterCubit() : super(0);

  void setIndex(int value) => emit(value);
}
