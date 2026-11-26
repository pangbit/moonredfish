///|
/// Component versions reported under SoftwareInventory.AdditionalVersions.
pub struct SoftwareAdditionalVersions {
  boot_parameters : Field[String]
  bootloader : Field[String]
  factory_configuration : Field[String]
  kernel : Field[String]
  microcode : Field[String]
  os_distribution : Field[String]
  oem : Field[Json]
}

///|
/// Reads the saved component versions independently of the image's primary Version.
pub fn SoftwareInventory::additional_versions(
  self : SoftwareInventory,
) -> Field[SoftwareAdditionalVersions] raise RedfishError {
  read_field(self.resource.json, "AdditionalVersions", object => {
    boot_parameters: read_field(object, "BootParameters", string_value),
    bootloader: read_field(object, "Bootloader", string_value),
    factory_configuration: read_field(
      object, "FactoryConfiguration", string_value,
    ),
    kernel: read_field(object, "Kernel", string_value),
    microcode: read_field(object, "Microcode", string_value),
    os_distribution: read_field(object, "OSDistribution", string_value),
    oem: read_field(object, "Oem", value => value),
  })
}
