import 'package:equatable/equatable.dart';

class const LayoutConstraints({final double minWidth = 360}) extends Equatable {
  static const material3 = LayoutConstraints();

  @override
  List<Object?> get props => [minWidth];
}
