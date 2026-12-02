typedef TaskSyncCallback = void Function(String taskId);

class TaskSyncBus {
  TaskSyncBus(TaskSyncCallback onSync);

  void notify(String taskId) {}

  void dispose() {}
}
