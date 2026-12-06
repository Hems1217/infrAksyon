import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../core/api_config.dart';
import '../models/alert_model.dart';
import '../models/incident_model.dart';
import '../models/notification_model.dart';
import '../models/user_model.dart';
import 'api_client.dart';

class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  final ValueNotifier<bool> connected = ValueNotifier<bool>(false);

  final _userUpdatedCtrl = StreamController<UserModel>.broadcast();
  final _incidentNewCtrl = StreamController<IncidentModel>.broadcast();
  final _incidentUpdatedCtrl = StreamController<IncidentModel>.broadcast();
  final _alertNewCtrl = StreamController<AlertModel>.broadcast();
  final _notificationNewCtrl = StreamController<NotificationModel>.broadcast();

  Stream<UserModel> get onUserUpdated => _userUpdatedCtrl.stream;
  Stream<IncidentModel> get onIncidentNew => _incidentNewCtrl.stream;
  Stream<IncidentModel> get onIncidentUpdated => _incidentUpdatedCtrl.stream;
  Stream<AlertModel> get onAlertNew => _alertNewCtrl.stream;
  Stream<NotificationModel> get onNotificationNew => _notificationNewCtrl.stream;

  Future<void> connect() async {
    final token = await ApiClient.instance.getToken();
    if (token == null || token.isEmpty) return;

    disconnect();

    final options = io.OptionBuilder()
        .setTransports(['websocket', 'polling'])
        .setAuth({'token': token})
        .enableAutoConnect()
        .enableReconnection()
        .build();

    final socket = io.io(ApiConfig.socketUrl, options);
    _socket = socket;

    socket.onConnect((_) {
      connected.value = true;
    });

    socket.onDisconnect((_) {
      connected.value = false;
    });

    socket.onConnectError((_) {
      connected.value = false;
    });

    socket.on('user:updated', (data) {
      if (data is Map) {
        _userUpdatedCtrl.add(
          UserModel.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    });

    socket.on('incident:new', (data) {
      if (data is Map) {
        _incidentNewCtrl.add(
          IncidentModel.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    });

    socket.on('incident:updated', (data) {
      if (data is Map) {
        _incidentUpdatedCtrl.add(
          IncidentModel.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    });

    socket.on('alert:new', (data) {
      if (data is Map) {
        _alertNewCtrl.add(
          AlertModel.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    });

    socket.on('notification:new', (data) {
      if (data is Map) {
        _notificationNewCtrl.add(
          NotificationModel.fromJson(Map<String, dynamic>.from(data)),
        );
      }
    });
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    connected.value = false;
  }
}
