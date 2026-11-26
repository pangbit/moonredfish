///|
/// Reported capacity categories on a single inline capacity-source row.
pub struct StorageCapacitySource {
  provided_capacity : Field[StoragePoolCapacity]
}

///|
fn parse_storage_capacity_source(value : Json) -> StorageCapacitySource raise RedfishError {
  {
    provided_capacity: read_field(
      value, "ProvidedCapacity", parse_storage_pool_capacity,
    ),
  }
}

///|
fn storage_inventory_count(value : Json) -> Int64 raise RedfishError {
  let count = model_integer(value)
  guard count >= 0L else {
    raise InvalidResponse("expected nonnegative storage inventory count")
  }
  count
}

///|
/// An inventory count above the safe Double range requires the saved integer token.
fn exact_storage_inventory_count(value : Json) -> Int64 raise RedfishError {
  if value is Number(_, repr=None) {
    return safe_integer_value(value).to_int64()
  }
  storage_inventory_count(value)
}

///|
/// Returns the capacity-source rows supplied on this volume, without reading providers.
pub fn Volume::capacity_sources(
  self : Volume,
) -> Field[Array[StorageCapacitySource]] raise RedfishError {
  read_array(self.resource.json, "CapacitySources", parse_storage_capacity_source)
}

///|
/// Returns the volume's reported source count independently of the supplied rows.
pub fn Volume::capacity_sources_count(
  self : Volume,
) -> Field[Int64] raise RedfishError {
  read_field(
    self.resource.json, "CapacitySources@odata.count", storage_inventory_count,
  )
}

///|
/// Reads the reported number of available sources that can replace a failed equivalent source.
pub fn Volume::recoverable_capacity_source_count(self : Volume) -> Field[Int64] raise RedfishError {
  read_field(self.resource.json, "RecoverableCapacitySourceCount", exact_storage_inventory_count)
}
