///|
/// A memory domain reported by a system, with its declared capacity in MiB.
pub struct MemoryDomain {
  resource : Resource
  memory_size_mib : Field[Int64]
  status : Field[Health]
}

///|
pub fn Resource::memory_domain(
  self : Resource,
) -> MemoryDomain raise RedfishError {
  {
    resource: self,
    memory_size_mib: read_field(self.json, "MemorySizeMiB", model_integer),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads the domain's reported support for creating mirrored memory chunks.
pub fn MemoryDomain::allows_mirroring(
  self : MemoryDomain,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "AllowsMirroring", bool_value)
}

///|
/// Reads the domain's reported support for creating chunks with sparing enabled.
pub fn MemoryDomain::allows_sparing(
  self : MemoryDomain,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "AllowsSparing", bool_value)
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
  status : Field[Health]
}

///|
pub fn Resource::memory_chunk(
  self : Resource,
) -> MemoryChunk raise RedfishError {
  {
    resource: self,
    size_mib: read_field(self.json, "MemoryChunkSizeMiB", model_integer),
    status: read_field(self.json, "Status", parse_health),
  }
}

///|
/// Reads whether this saved chunk reports that mirroring is enabled.
pub fn MemoryChunk::is_mirror_enabled(
  self : MemoryChunk,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "IsMirrorEnabled", bool_value)
}

///|
/// Reads the sparing state reported by this saved chunk.
pub fn MemoryChunk::is_spare(
  self : MemoryChunk,
) -> Field[Bool] raise RedfishError {
  read_field(self.resource.json, "IsSpare", bool_value)
}

///|
/// Returns MediaLocation exactly as reported by this chunk.
pub fn MemoryChunk::media_location(
  self : MemoryChunk,
) -> Field[String] raise RedfishError {
  read_field(self.resource.json, "MediaLocation", string_value)
}

///|
/// An interleave entry's declared DIMM URI and its reported region size in MiB.
pub struct MemoryInterleaveSet {
  memory_uri : Field[String]
  size_mib : Field[Int64]
}

///|
/// Reads InterleaveSets in declaration order from this saved chunk.
pub fn MemoryChunk::interleave_sets(
  self : MemoryChunk,
) -> Field[Array[Field[MemoryInterleaveSet]]] raise RedfishError {
  read_array(self.resource.json, "InterleaveSets", item => {
    match item {
      Null => Null
      row =>
        Value({
          memory_uri: read_field(row, "Memory", link_uri),
          size_mib: read_field(row, "SizeMiB", model_integer),
        })
    }
  })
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
