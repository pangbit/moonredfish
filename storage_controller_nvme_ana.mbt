///|
/// Reported state and volume declaration for one controller-specific ANA row.
pub struct StorageControllerNvmeAnaObservation {
  access_state : Field[String]
  volume_uri : Field[String]
}

///|
/// Returns ordered ANA observations without reading any declared volume.
pub fn StorageController::nvme_ana_observations(
  self : StorageController,
) -> Field[Array[Field[StorageControllerNvmeAnaObservation]]] raise RedfishError {
  nested_field(self.resource.json, "NVMeControllerProperties", "ANACharacteristics", value => {
    guard value is Array(items) else {
      raise InvalidResponse("expected an ANA observation array")
    }
    items.map(item => {
      match item {
        Null => Null
        row => Value({
          access_state: read_field(row, "AccessState", string_value),
          volume_uri: read_field(row, "Volume", link_uri),
        })
      }
    })
  })
}
