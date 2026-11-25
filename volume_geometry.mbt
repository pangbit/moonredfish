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
