///|
/// Selected reported properties of an NVMe controller, including queue counts.
pub struct StorageControllerNvmeQueueInfo {
  controller_type : Field[String]
  nvme_version : Field[String]
  allocated_submission_queues : Field[Int64]
  allocated_completion_queues : Field[Int64]
  max_queue_size : Field[Int64]
}

///|
/// Reads one inline NVMe report. The maximum queue size is the raw zero-based value.
pub fn StorageController::nvme_queue_info(
  self : StorageController,
) -> Field[StorageControllerNvmeQueueInfo] raise RedfishError {
  read_field(self.resource.json, "NVMeControllerProperties", value => {
    {
      controller_type: read_field(value, "ControllerType", string_value),
      nvme_version: read_field(value, "NVMeVersion", string_value),
      allocated_submission_queues: read_field(value, "AllocatedSubmissionQueues", model_integer),
      allocated_completion_queues: read_field(value, "AllocatedCompletionQueues", model_integer),
      max_queue_size: read_field(value, "MaxQueueSize", model_integer),
    }
  })
}
