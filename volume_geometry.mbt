///|
/// Returns the reported size of the volume's smallest addressable block in bytes.
pub fn Volume::block_size_bytes(self : Volume) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "BlockSizeBytes", model_integer)
}

///|
/// Returns the reported maximum addressable block size in bytes.
pub fn Volume::max_block_size_bytes(
  self : Volume,
) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "MaxBlockSizeBytes", model_integer)
}

///|
/// Returns the reported byte size of a single member strip, not stripe width.
pub fn Volume::strip_size_bytes(self : Volume) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "StripSizeBytes", model_integer)
}

///|
/// Reads capacity bytes directly from an already fetched volume resource.
/// Unlike Volume's Double view, needs original number spelling at or above 2^53.
pub fn Resource::volume_capacity_bytes_exact(
  self : Resource,
) -> Field[Int64] raise RedfishError {
  read_field(self.json, "CapacityBytes", exact_capacity_byte_count)
}
