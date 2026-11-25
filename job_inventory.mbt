///|
/// Reported state, health, progress and timestamps for an existing job.
pub struct Job {
  resource : Resource
  job_state : Field[String]
  job_status : Field[String]
  percent_complete : Field[Int32]
  start_time : Field[String]
  end_time : Field[String]
}

///|
/// Decodes reported job status without interpreting requests, messages or actions.
pub fn Resource::job(self : Resource) -> Job raise RedfishError {
  let json = self.json
  {
    resource: self,
    job_state: read_field(json, "JobState", string_value),
    job_status: read_field(json, "JobStatus", string_value),
    percent_complete: read_field(json, "PercentComplete", count_value),
    start_time: read_field(json, "StartTime", string_value),
    end_time: read_field(json, "EndTime", string_value),
  }
}

///|
/// Reads an existing job at a known URI. No action or related resource is read.
pub async fn Client::get_job(self : Client, path : String) -> Job {
  self.get(path).job()
}

///|
/// Reads only existing jobs from the explicitly advertised Jobs collection.
pub async fn JobService::jobs(
  self : JobService,
  client : Client,
) -> TypedCollection[Job] {
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(self.jobs_uri.value().unwrap_or(""), Resource::job)
}
