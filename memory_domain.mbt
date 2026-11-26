///|
/// A memory domain reported by a system, with its declared capacity in MiB.
pub struct MemoryDomain {
  resource : Resource
  memory_size_mib : Field[Int64]
}

///|
pub fn Resource::memory_domain(
  self : Resource,
) -> MemoryDomain raise RedfishError {
  {
    resource: self,
    memory_size_mib: read_field(self.json, "MemorySizeMiB", model_integer),
  }
}

///|
/// Lists the system's advertised memory domains in service order, with failures by URI.
pub async fn SystemInfo::memory_domains(
  self : SystemInfo,
  client : Client,
) -> TypedCollection[MemoryDomain] {
  let path = self.resource.link("MemoryDomains").unwrap_or("")
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(path, Resource::memory_domain)
}
