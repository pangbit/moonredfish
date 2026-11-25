///|
/// Reported job service metadata and its declared Jobs collection address.
pub struct JobService {
  resource : Resource
  date_time : Field[String]
  service_enabled : Field[Bool]
  validation_policy : Field[String]
  jobs_uri : Field[String]
  status : Field[Health]
}

///|
/// Decodes job service metadata without validating jobs or reading the collection.
pub fn Resource::job_service(self : Resource) -> JobService raise RedfishError {
  let json = self.json
  {
    resource: self,
    date_time: read_field(json, "DateTime", string_value),
    service_enabled: read_field(json, "ServiceEnabled", bool_value),
    validation_policy: read_field(json, "ValidationPolicy", string_value),
    jobs_uri: read_field(json, "Jobs", link_uri),
    status: read_field(json, "Status", parse_health),
  }
}

///|
/// Reads a job service summary at its known URI.
pub async fn Client::get_job_service(self : Client, path : String) -> JobService {
  self.get(path).job_service()
}

///|
/// Reads only the JobService explicitly advertised by the service root.
pub async fn Client::job_service(self : Client, root : Resource) -> Field[JobService] {
  self.linked_inventory_singleton(root, "JobService", Resource::job_service)
}
