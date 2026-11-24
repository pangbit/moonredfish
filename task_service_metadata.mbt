///|
/// Reads one TaskService with existing byte, operation, path and transport limits.
pub async fn Client::get_task_service(
  self : Client,
  path : String,
) -> TaskService {
  self.read_service_resource(path).task_service()
}

///|
/// Reads TaskService collections through the shared partial-result reader.
pub async fn Client::list_referenced_task_services(
  self : Client,
  path : String,
) -> TypedCollection[TaskService] {
  self.read_typed_collection(path, Resource::task_service)
}

///|
/// Reads the explicit Tasks collection with the existing Task decoder and limits.
pub async fn TaskService::tasks(
  self : TaskService,
  client : Client,
) -> TypedCollection[Task] {
  client.list_referenced_tasks(self.tasks_path)
}
