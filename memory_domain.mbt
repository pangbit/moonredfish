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

///|
/// A memory chunk and the size it reports in MiB.
pub struct MemoryChunk {
  resource : Resource
  size_mib : Field[Int64]
}

///|
pub fn Resource::memory_chunk(
  self : Resource,
) -> MemoryChunk raise RedfishError {
  {
    resource: self,
    size_mib: read_field(self.json, "MemoryChunkSizeMiB", model_integer),
  }
}

///|
/// Reads this domain's declared MemoryChunks collection, retaining per-URI failures.
pub async fn MemoryDomain::memory_chunks(
  self : MemoryDomain,
  client : Client,
) -> TypedCollection[MemoryChunk] {
  let path = self.resource.link("MemoryChunks").unwrap_or("")
  let navigation = { ..client, default_query_options: [], }
  navigation.get_collection_objects(path, Resource::memory_chunk)
}
