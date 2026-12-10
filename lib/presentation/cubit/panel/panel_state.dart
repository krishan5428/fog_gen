part of 'panel_cubit.dart';

abstract class PanelState extends Equatable {
  @override
  List<Object?> get props => [];
}

class PanelInitial extends PanelState {}

class PanelLoading extends PanelState {}

class AddPanelSuccess extends PanelState {
  final String message;
  final String? panelAccNo;
  AddPanelSuccess({required this.message, this.panelAccNo});

  @override
  List<Object?> get props => [message];
}

class AddPanelFailure extends PanelState {
  final String message;
  AddPanelFailure({required this.message});

  @override
  List<Object?> get props => [message];
}

class GetPanelsSuccess extends PanelState {
  final List<PanelData> panelsData;

  /// true = the server's answer; false = the copy saved on the phone (shown
  /// first, may be out of date).
  final bool fromServer;
  GetPanelsSuccess({required this.panelsData, this.fromServer = false});

  @override
  List<Object?> get props => [panelsData, fromServer];
}

class GetPanelsFailure extends PanelState {
  final String message;
  GetPanelsFailure({required this.message});

  @override
  List<Object?> get props => [message];
}

class DeletePanelsSuccess extends PanelState {
  final String msg;
  DeletePanelsSuccess({required this.msg});

  @override
  List<Object?> get props => [msg];
}

class DeletePanelsFailure extends PanelState {
  final String message;
  DeletePanelsFailure({required this.message});

  @override
  List<Object?> get props => [message];
}

class UpdatePanelsSuccess extends PanelState {
  final String msg;
  final PanelData panelData;
  UpdatePanelsSuccess({required this.msg, required this.panelData});

  @override
  List<Object?> get props => [msg];
}

class UpdatePanelsFailure extends PanelState {
  final String message;
  UpdatePanelsFailure({required this.message});

  @override
  List<Object?> get props => [message];
}
