///|
/// A durable name and its format, as reported by the resource.
pub struct VolumeIdentifier {
  durable_name : Field[String]
  durable_name_format : Field[String]
}

///|
/// Reads the durable names declared on this storage subsystem, in order.
pub fn Storage::identifiers(
  self : Storage,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  storage_identifiers(self.resource.json)
}

///|
/// Decodes the inline Identifiers array in order, preserving duplicate and null rows.
pub fn Volume::identifiers(
  self : Volume,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  storage_identifiers(self.resource.json)
}

///|
/// Reads the identifiers reported inline by this physical drive in declaration order.
pub fn Drive::identifiers(
  self : Drive,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  storage_identifiers(self.resource.json)
}

///|
/// Reads the identifiers reported inline by this storage controller.
pub fn StorageController::identifiers(
  self : StorageController,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  storage_identifiers(self.resource.json)
}

///|
/// Reads only the identifiers declared by this network adapter, in order.
pub fn NetworkAdapter::identifiers(
  self : NetworkAdapter,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  storage_identifiers(self.resource.json)
}

///|
fn decode_durable_identifier(row : Json) -> VolumeIdentifier raise RedfishError {
  {
    durable_name: read_field(row, "DurableName", string_value),
    durable_name_format: read_field(row, "DurableNameFormat", string_value),
  }
}

///|
fn storage_identifiers(
  resource : Json,
) -> Field[Array[Field[VolumeIdentifier]]] raise RedfishError {
  read_array(resource, "Identifiers", row => {
    match row {
      Null => Null
      _ => Value(decode_durable_identifier(row))
    }
  })
}
