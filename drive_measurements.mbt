///|
/// Independent readings from one drive's inventory payload.
pub struct DriveMeasurements {
  priv json : Json
}

///|
/// Selects drive measurements without decoding unrelated inventory fields.
pub fn Resource::drive_measurements(self : Resource) -> DriveMeasurements {
  { json: self.json, }
}

///|
pub fn DriveMeasurements::capacity_bytes(
  self : DriveMeasurements,
) -> Field[Double] raise RedfishError {
  read_field(self.json, "CapacityBytes", safe_integer_value)
}

///|
/// Reads the raw capacity byte count without changing the legacy Double field.
/// Preserve the original JSON number spelling to read counts at or above 2^53.
pub fn DriveMeasurements::capacity_bytes_exact(
  self : DriveMeasurements,
) -> Field[Int64] raise RedfishError {
  read_field(self.json, "CapacityBytes", value => {
    if value is Number(number, repr=None) && number >= 9007199254740992.0 {
      raise InvalidResponse("large capacity requires the original JSON integer")
    }
    let amount = model_integer(value)
    guard amount >= 0L else {
      raise InvalidResponse("expected nonnegative capacity")
    }
    amount
  })
}

///|
pub fn DriveMeasurements::block_size_bytes(
  self : DriveMeasurements,
) -> Field[Int64] raise RedfishError {
  read_field(self.json, "BlockSizeBytes", value => {
    if value is Number(n, repr=None) && n.abs() >= 9007199254740992.0 {
      raise InvalidResponse(
        "large block size requires the original JSON integer",
      )
    }
    model_integer(value)
  })
}

///|
pub fn DriveMeasurements::capable_speed_gbps(
  self : DriveMeasurements,
) -> Field[Double] raise RedfishError {
  read_field(self.json, "CapableSpeedGbs", number_value)
}

///|
pub fn DriveMeasurements::negotiated_speed_gbps(
  self : DriveMeasurements,
) -> Field[Double] raise RedfishError {
  read_field(self.json, "NegotiatedSpeedGbs", number_value)
}
