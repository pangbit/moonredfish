///|
/// Reported boot configuration. Lists retain order and strings are not executed.
pub struct Boot {
  json : Json
  automatic_retry_config : Field[String]
  boot_next : Field[String]
  boot_order_property_selection : Field[String]
  boot_source_override_enabled : Field[String]
  boot_source_override_mode : Field[String]
  boot_source_override_target : Field[String]
  http_boot_uri : Field[String]
  stop_boot_on_fault : Field[String]
  trusted_module_required_to_boot : Field[String]
  uefi_target_boot_source_override : Field[String]
  alias_boot_order : Field[Array[String]]
  boot_order : Field[Array[String]]
  allowable_boot_source_override_target_values : Field[Array[String]]
  allowable_uefi_target_boot_source_override_values : Field[Array[String]]
}

///|
fn parse_boot(value : Json) -> Boot raise RedfishError {
  require_object(value)
  {
    json: value,
    automatic_retry_config: read_field(
      value, "AutomaticRetryConfig", string_value,
    ),
    boot_next: read_field(value, "BootNext", string_value),
    boot_order_property_selection: read_field(
      value, "BootOrderPropertySelection", string_value,
    ),
    boot_source_override_enabled: read_field(
      value, "BootSourceOverrideEnabled", string_value,
    ),
    boot_source_override_mode: read_field(
      value, "BootSourceOverrideMode", string_value,
    ),
    boot_source_override_target: read_field(
      value, "BootSourceOverrideTarget", string_value,
    ),
    http_boot_uri: read_field(value, "HttpBootUri", string_value),
    stop_boot_on_fault: read_field(value, "StopBootOnFault", string_value),
    trusted_module_required_to_boot: read_field(
      value, "TrustedModuleRequiredToBoot", string_value,
    ),
    uefi_target_boot_source_override: read_field(
      value, "UefiTargetBootSourceOverride", string_value,
    ),
    alias_boot_order: read_array(value, "AliasBootOrder", string_value),
    boot_order: read_array(value, "BootOrder", string_value),
    allowable_boot_source_override_target_values: read_array(
      value, "BootSourceOverrideTarget@Redfish.AllowableValues", string_value,
    ),
    allowable_uefi_target_boot_source_override_values: read_array(
      value, "UefiTargetBootSourceOverride@Redfish.AllowableValues", string_value,
    ),
  }
}

///|
/// Reads ComputerSystem.Boot without changing the existing SystemInfo view.
pub fn Resource::boot(self : Resource) -> Field[Boot] raise RedfishError {
  read_field(self.json, "Boot", parse_boot)
}

///|
pub struct BootOption {
  resource : Resource
  boot_alias : Field[String]
  boot_option_reference : Field[String]
  display_name : Field[String]
  uefi_device_path : Field[String]
  boot_option_enabled : Field[Bool]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  related_item_count : Field[Int64]
}

///|
/// Decodes BootOption metadata without enabling it or changing boot order.
/// RelatedItemCount uses the fixed Go int zero default on 64-bit hosts.
///
/// ```mbt check
/// test {
///   let option = @moonredfish.parse_resource(
///     "/redfish/v1/Systems/1/BootOptions/1",
///     {
///       "@odata.type": "#BootOption.v1_0_6.BootOption",
///       "Alias": "Pxe",
///       "RelatedItem@odata.count": 1,
///       "RelatedItem": [{ "@odata.id": "/redfish/v1/Systems/1" }],
///     },
///   ).boot_option()
///   assert_eq(option.odata_type.value(), Some("#BootOption.v1_0_6.BootOption"))
///   assert_eq(option.related_item_count.value(), Some(1L))
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_boot_option(uri))
///     ignore(client.list_referenced_boot_options(uri).failures)
///     ignore(option.related_item(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::boot_option(self : Resource) -> BootOption raise RedfishError {
  {
    resource: self,
    boot_alias: read_field(self.json, "Alias", string_value),
    boot_option_reference: read_field(
      self.json,
      "BootOptionReference",
      string_value,
    ),
    display_name: read_field(self.json, "DisplayName", string_value),
    uefi_device_path: read_field(self.json, "UefiDevicePath", string_value),
    boot_option_enabled: read_field(self.json, "BootOptionEnabled", bool_value),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    related_item_count: Value(
      read_field(self.json, "RelatedItem@odata.count", model_integer)
      .value()
      .unwrap_or(0L),
    ),
  }
}

///|
/// Current-boot state and next-boot enablement remain distinct reported fields.
pub struct SecureBoot {
  resource : Resource
  secure_boot_current_boot : Field[SecureBootCurrentBootType]
  secure_boot_mode : Field[SecureBootModeType]
  secure_boot_enable : Field[Bool]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  priv databases_path : String
}

///|
/// Decodes SecureBoot metadata without updating it or resetting key databases.
///
/// ```mbt check
/// test {
///   let boot = @moonredfish.parse_resource("/redfish/v1/Systems/1/SecureBoot", {
///     "@odata.type": "#SecureBoot.v1_1_2.SecureBoot",
///     "SecureBootCurrentBoot": "Enabled",
///     "SecureBootMode": "UserMode",
///     "SecureBootEnable": true,
///   }).secure_boot()
///   assert_eq(
///     boot.secure_boot_current_boot.value(),
///     Some(@moonredfish.EnabledSecureBootCurrentBootType),
///   )
///   assert_eq(
///     boot.secure_boot_mode.value(),
///     Some(@moonredfish.UserModeSecureBootModeType),
///   )
///   assert_eq(boot.secure_boot_enable.value(), Some(true))
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_secure_boot(uri))
///     ignore(client.list_referenced_secure_boots(uri).failures)
///     ignore(boot.secure_boot_databases(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::secure_boot(self : Resource) -> SecureBoot raise RedfishError {
  let databases_path = match self.json {
    { "SecureBootDatabases": value, .. } => collection_link(value)
    _ => ""
  }
  {
    resource: self,
    secure_boot_current_boot: read_field(
      self.json,
      "SecureBootCurrentBoot",
      string_value,
    ),
    secure_boot_mode: read_field(self.json, "SecureBootMode", string_value),
    secure_boot_enable: read_field(self.json, "SecureBootEnable", bool_value),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    databases_path,
  }
}

///|
pub struct SecureBootDatabase {
  resource : Resource
  database_id : Field[String]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  priv certificates_path : String
  priv signatures_path : String
}

///|
/// Decodes SecureBootDatabase metadata without adding signatures or resetting keys.
///
/// ```mbt check
/// test {
///   let database = @moonredfish.parse_resource(
///     "/redfish/v1/SecureBoot/Databases/PK",
///     {
///       "@odata.type": "#SecureBootDatabase.v1_0_3.SecureBootDatabase",
///       "DatabaseId": "PK",
///       "Signatures": {
///         "@odata.id": "/redfish/v1/SecureBoot/Databases/PK/Signatures",
///       },
///     },
///   ).secure_boot_database()
///   assert_eq(database.database_id.value(), Some("PK"))
///   assert_eq(
///     database.odata_type.value(),
///     Some("#SecureBootDatabase.v1_0_3.SecureBootDatabase"),
///   )
///   assert_eq(
///     @moonredfish.ResetAllKeysToDefaultSecureBootDatabaseResetKeysType,
///     "ResetAllKeysToDefault",
///   )
///   assert_eq(
///     @moonredfish.DeleteAllKeysSecureBootDatabaseResetKeysType,
///     "DeleteAllKeys",
///   )
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_secure_boot_database(uri))
///     ignore(client.list_referenced_secure_boot_databases(uri).failures)
///     ignore(database.certificates(client).items)
///     ignore(database.signatures(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::secure_boot_database(
  self : Resource,
) -> SecureBootDatabase raise RedfishError {
  let certificates_path = match self.json {
    { "Certificates": value, .. } => collection_link(value)
    _ => ""
  }
  let signatures_path = match self.json {
    { "Signatures": value, .. } => collection_link(value)
    _ => ""
  }
  {
    resource: self,
    database_id: read_field(self.json, "DatabaseId", string_value),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
    certificates_path,
    signatures_path,
  }
}

///|
/// Signature contents remain caller data; no verification or signing is performed.
pub struct Signature {
  resource : Resource
  signature_string : Field[String]
  signature_type : Field[String]
  signature_type_registry : Field[SignatureTypeRegistry]
  uefi_signature_owner : Field[String]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
}

///|
/// Decodes Signature metadata without verifying, parsing or applying its contents.
///
/// ```mbt check
/// test {
///   let signature = @moonredfish.parse_resource("/redfish/v1/Signatures/1", {
///     "@odata.type": "#Signature.v1_0_3.Signature",
///     "SignatureType": "EFI_CERT_SHA256_GUID",
///     "SignatureTypeRegistry": "UEFI",
///   }).signature()
///   assert_eq(signature.signature_type.value(), Some("EFI_CERT_SHA256_GUID"))
///   assert_eq(
///     signature.signature_type_registry.value(),
///     Some(@moonredfish.UEFISignatureTypeRegistry),
///   )
///   assert_eq(signature.odata_type.value(), Some("#Signature.v1_0_3.Signature"))
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     ignore(client.get_signature(uri))
///     ignore(client.list_referenced_signatures(uri).failures)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::signature(self : Resource) -> Signature raise RedfishError {
  {
    resource: self,
    signature_string: read_field(self.json, "SignatureString", string_value),
    signature_type: read_field(self.json, "SignatureType", string_value),
    signature_type_registry: read_field(
      self.json,
      "SignatureTypeRegistry",
      string_value,
    ),
    uefi_signature_owner: read_field(
      self.json,
      "UefiSignatureOwner",
      string_value,
    ),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
  }
}
