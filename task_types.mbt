///|
pub type TaskState = String

///|
pub const NewTaskState : TaskState = "New"

///|
pub const StartingTaskState : TaskState = "Starting"

///|
pub const RunningTaskState : TaskState = "Running"

///|
pub const SuspendedTaskState : TaskState = "Suspended"

///|
pub const InterruptedTaskState : TaskState = "Interrupted"

///|
pub const PendingTaskState : TaskState = "Pending"

///|
pub const StoppingTaskState : TaskState = "Stopping"

///|
pub const CompletedTaskState : TaskState = "Completed"

///|
pub const KilledTaskState : TaskState = "Killed"

///|
pub const ExceptionTaskState : TaskState = "Exception"

///|
pub const ServiceTaskState : TaskState = "Service"

///|
pub const CancellingTaskState : TaskState = "Cancelling"

///|
pub const CancelledTaskState : TaskState = "Cancelled"

///|
/// Non-secret task payload metadata. HTTPHeaders and JSONBody are deliberately
/// excluded because they may contain credentials or other sensitive values.
pub struct Payload {
  http_operation : Field[String]
  target_uri : Field[String]
}
