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
fn storage_capacity_source_count(value : Json) -> Int64 raise RedfishError {
  let count = model_integer(value)
  guard count >= 0L else {
    raise InvalidResponse("expected nonnegative capacity source count")
  }
  count
}
