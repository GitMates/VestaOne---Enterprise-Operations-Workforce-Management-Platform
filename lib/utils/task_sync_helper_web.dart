import 'dart:js_interop';
import 'package:web/web.dart' as web;

typedef TaskSyncCallback = void Function(String taskId);

class TaskSyncBus {
  final web.BroadcastChannel _channel = web.BroadcastChannel('vestaone_tasks_sync');

  TaskSyncBus(TaskSyncCallback onSync) {
    _channel.onmessage = ((web.MessageEvent event) {
      final data = event.data;
      if (data != null) {
        onSync(data.dartify().toString());
      }
    }).toJS;
  }

  void notify(String taskId) {
    _channel.postMessage(taskId.toJS);
  }

  void dispose() {
    _channel.close();
  }
}
