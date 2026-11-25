///|
fn read_low_space_thresholds(
  value : Json,
) -> Field[Array[Field[Int64]]] raise RedfishError {
  read_array(value, "LowSpaceWarningThresholdPercents", item => {
    match item {
      Null => Null
      number => Value(model_integer(number))
    }
  })
}

///|
/// Returns only the file system's reported warning thresholds.
pub fn FileSystem::low_space_warning_threshold_percents(
  self : FileSystem,
) -> Field[Array[Field[Int64]]] raise RedfishError {
  read_low_space_thresholds(self.resource.json)
}

///|
/// Returns only the pool's reported warning thresholds.
pub fn StoragePool::low_space_warning_threshold_percents(
  self : StoragePool,
) -> Field[Array[Field[Int64]]] raise RedfishError {
  read_low_space_thresholds(self.resource.json)
}

///|
/// Returns only the volume's reported warning thresholds.
pub fn Volume::low_space_warning_threshold_percents(
  self : Volume,
) -> Field[Array[Field[Int64]]] raise RedfishError {
  read_low_space_thresholds(self.resource.json)
}
