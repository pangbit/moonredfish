///|
/// Reads one Task with existing byte, operation, path and transport limits.
pub async fn Client::get_task(self : Client, path : String) -> Task {
  self.read_service_resource(path).task()
}

///|
/// Reads Task collections through the shared partial-result reader.
pub async fn Client::list_referenced_tasks(
  self : Client,
  path : String,
) -> TypedCollection[Task] {
  self.read_typed_collection(path, Resource::task)
}

///|
/// Reads only the explicit SubTasks collection, without recursive descendants.
pub async fn Task::sub_tasks(
  self : Task,
  client : Client,
) -> TypedCollection[Task] {
  client.list_referenced_tasks(self.sub_tasks_path)
}

///|
/// Reads CreatedResources in link order as generic Entity resources.
pub async fn Task::created_resources(
  self : Task,
  client : Client,
) -> TypedCollection[Resource] {
  client.get_objects(
    certificate_link_paths(self.resource, "CreatedResources"),
    resource => resource,
  )
}
