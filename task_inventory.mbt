///|
/// Reported task message data; no registry lookup or resolution action is performed.
pub struct Message {
  json : Json
  message : Field[String]
  message_id : Field[String]
  message_severity : Field[String]
  resolution : Field[String]
  severity : Field[String]
  user_authentication_source : Field[String]
  username : Field[String]
  message_args : Field[Array[String]]
  related_properties : Field[Array[String]]
}

///|
fn parse_message(value : Json) -> Message raise RedfishError {
  require_object(value)
  {
    json: value,
    message: read_field(value, "Message", string_value),
    message_id: read_field(value, "MessageId", string_value),
    message_severity: read_field(value, "MessageSeverity", string_value),
    resolution: read_field(value, "Resolution", string_value),
    severity: read_field(value, "Severity", string_value),
    user_authentication_source: read_field(
      value, "UserAuthenticationSource", string_value,
    ),
    username: read_field(value, "Username", string_value),
    message_args: read_array(value, "MessageArgs", string_value),
    related_properties: read_array(value, "RelatedProperties", string_value),
  }
}

///|
/// Read-only reported TaskService data; raw JSON is retained.
pub struct TaskService {
  resource : Resource
  completed_task_overwrite_policy : Field[TaskServiceOverWritePolicy]
  date_time : Field[String]
  life_cycle_event_on_task_state_change : Field[Bool]
  service_enabled : Field[Bool]
  task_auto_delete_timeout_minutes : Field[Int32]
  task_monitor_auto_expiry_seconds : Field[Int32]
  status : Field[Health]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  priv tasks_path : String
}

///|
/// Decodes TaskService metadata while preserving existing Int32 and Field behavior.
///
/// ```mbt check
/// test {
///   let service = @moonredfish.parse_resource("/redfish/v1/TaskService", {
///     "@odata.type": "#TaskService.v1_3_0.TaskService",
///     "CompletedTaskOverWritePolicy": "Manual",
///     "Tasks": { "@odata.id": "/redfish/v1/TaskService/Tasks" },
///   }).task_service()
///   assert_eq(service.odata_type.value(), Some("#TaskService.v1_3_0.TaskService"))
///   assert_eq(
///     service.completed_task_overwrite_policy.value(),
///     Some(@moonredfish.ManualTaskServiceOverWritePolicy),
///   )
///   assert_eq(@moonredfish.OldestTaskServiceOverWritePolicy, "Oldest")
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_task_service(uri))
///     ignore(client.list_referenced_task_services(uri).failures)
///     ignore(service.tasks(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::task_service(
  self : Resource,
) -> TaskService raise RedfishError {
  let tasks_path = match self.json {
    { "Tasks": value, .. } => collection_link(value)
    _ => ""
  }
  {
    resource: self,
    completed_task_overwrite_policy: read_field(
      self.json,
      "CompletedTaskOverWritePolicy",
      string_value,
    ),
    date_time: read_field(self.json, "DateTime", string_value),
    life_cycle_event_on_task_state_change: read_field(
      self.json,
      "LifeCycleEventOnTaskStateChange",
      bool_value,
    ),
    service_enabled: read_field(self.json, "ServiceEnabled", bool_value),
    task_auto_delete_timeout_minutes: read_field(
      self.json,
      "TaskAutoDeleteTimeoutMinutes",
      count_value,
    ),
    task_monitor_auto_expiry_seconds: read_field(
      self.json,
      "TaskMonitorAutoExpirySeconds",
      count_value,
    ),
    status: read_field(self.json, "Status", parse_health),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    tasks_path,
  }
}

///|
/// Read-only reported Task data; raw JSON is retained.
pub struct Task {
  resource : Resource
  end_time : Field[String]
  estimated_duration : Field[String]
  start_time : Field[String]
  task_monitor : Field[String]
  task_state : Field[TaskState]
  task_status : Field[String]
  hide_payload : Field[Bool]
  percent_complete : Field[Int32]
  messages : Field[Array[Message]]
  payload : Payload
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  priv sub_tasks_path : String
}

///|
/// Decodes Task metadata without polling or executing it. Payload exposes only
/// HTTPOperation and TargetURI; HTTPHeaders and JSONBody remain untyped.
///
/// ```mbt check
/// test {
///   let task = @moonredfish.parse_resource("/redfish/v1/TaskService/Tasks/1", {
///     "@odata.type": "#Task.v1_7_4.Task",
///     "TaskState": "Completed",
///     "Payload": { "HttpOperation": "POST", "TargetUri": "/redfish/v1/Systems/1" },
///   }).task()
///   assert_eq(task.task_state.value(), Some(@moonredfish.CompletedTaskState))
///   assert_eq(task.payload.http_operation.value(), Some("POST"))
///   assert_eq(task.payload.target_uri.value(), Some("/redfish/v1/Systems/1"))
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_task(uri))
///     ignore(client.list_referenced_tasks(uri).failures)
///     ignore(task.sub_tasks(client).items)
///     ignore(task.created_resources(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::task(self : Resource) -> Task raise RedfishError {
  let sub_tasks_path = match self.json {
    { "SubTasks": value, .. } => collection_link(value)
    _ => ""
  }
  let payload = model_object(self.json, "Payload")
  {
    resource: self,
    end_time: read_field(self.json, "EndTime", string_value),
    estimated_duration: read_field(self.json, "EstimatedDuration", string_value),
    start_time: read_field(self.json, "StartTime", string_value),
    task_monitor: read_field(self.json, "TaskMonitor", string_value),
    task_state: read_field(self.json, "TaskState", string_value),
    task_status: read_field(self.json, "TaskStatus", string_value),
    hide_payload: read_field(self.json, "HidePayload", bool_value),
    percent_complete: read_field(self.json, "PercentComplete", count_value),
    messages: read_array(self.json, "Messages", parse_message),
    payload: {
      http_operation: model_string(payload, "HttpOperation"),
      target_uri: model_string(payload, "TargetUri"),
    },
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    sub_tasks_path,
  }
}
