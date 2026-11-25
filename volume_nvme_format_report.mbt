///|
/// Reported NVMe format code, number and option names, not an active format selection.
pub struct VolumeNvmeLbaFormatReport {
  formatted_size_code : Field[String]
  number_lba_formats : Field[UInt64]
  supported_formats : Field[Array[Field[String]]]
}

///|
/// Returns independent format metadata without interpreting the code or selecting a format.
pub fn Volume::nvme_lba_format_report(
  self : Volume,
) -> Field[VolumeNvmeLbaFormatReport] raise RedfishError {
  read_field(self.resource.json, "NVMeNamespaceProperties", value => {
    {
      formatted_size_code: read_field(value, "FormattedLBASize", string_value),
      number_lba_formats: read_field(value, "NumberLBAFormats", model_unsigned),
      supported_formats: read_array(value, "LBAFormatsSupported", item => {
        match item {
          Null => Null
          name => Value(string_value(name))
        }
      }),
    }
  })
}
