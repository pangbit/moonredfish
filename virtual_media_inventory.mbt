///|
/// Reported virtual media metadata. Image URIs are data, never fetched or mounted.
pub struct VirtualMedia {
  resource : Resource
  connected_via : Field[ConnectedVia]
  eject_policy : Field[EjectPolicy]
  eject_timeout : Field[String]
  image : Field[String]
  image_name : Field[String]
  media_type : Field[VirtualMediaType]
  transfer_method : Field[TransferMethod]
  transfer_protocol_type : Field[VirtualMediaTransferProtocolType]
  user_name : Field[String]
  inserted : Field[Bool]
  verify_certificate : Field[Bool]
  write_protected : Field[Bool]
  media_types : Field[Array[VirtualMediaType]]
  status : Field[Health]
  odata_context : Field[String]
  odata_type : Field[String]
  oem : Field[Json]
  /// Nonempty advertised action target only; not authorization or target validation.
  supports_media_eject : Bool
  /// Nonempty advertised action target only; not authorization or target validation.
  supports_media_insert : Bool
}

///|
fn virtual_media_advertises(
  json : Json,
  action : String,
) -> Bool raise RedfishError {
  match read_field(json, "Actions", object_value) {
    Missing | Null => false
    Value(actions) =>
      match nested_field(actions, action, "target", string_value) {
        Missing | Null => false
        Value(target) => !target.is_empty()
      }
  }
}

///|
/// Go scalar, pointer and slice defaults; original presence remains in Resource.json.
/// Full Status, Password and action metadata validation remain gaps.
///
/// ```mbt check
/// test {
///   let media = @moonredfish.parse_resource(
///     "/redfish/v1/Systems/1/VirtualMedia/1",
///     {
///       "@odata.type": "#VirtualMedia.v1_6_5.VirtualMedia",
///       "ConnectedVia": "URI",
///       "EjectPolicy": "Timed",
///       "MediaTypes": ["CD", "DVD"],
///       "TransferMethod": "Stream",
///       "TransferProtocolType": "HTTPS",
///     },
///   ).virtual_media()
///   assert_eq(media.connected_via.value(), Some(@moonredfish.URIConnectedVia))
///   assert_eq(media.eject_policy.value(), Some(@moonredfish.TimedEjectPolicy))
///   assert_eq(
///     media.media_types.value(),
///     Some([@moonredfish.CDVirtualMediaType, @moonredfish.DVDVirtualMediaType]),
///   )
///   assert_eq(
///     media.transfer_method.value(),
///     Some(@moonredfish.StreamTransferMethod),
///   )
///   assert_eq(
///     media.transfer_protocol_type.value(),
///     Some(@moonredfish.HTTPSVirtualMediaTransferProtocolType),
///   )
///   let read = async fn(client : @moonredfish.Client) {
///     ignore(media.certificates(client).items)
///     ignore(media.client_certificates(client).items)
///   }
///   ignore(read)
/// }
/// ```
pub fn Resource::virtual_media(
  self : Resource,
) -> VirtualMedia raise RedfishError {
  let status = model_object(self.json, "Status")
  {
    resource: self,
    connected_via: model_string(self.json, "ConnectedVia"),
    eject_policy: model_string(self.json, "EjectPolicy"),
    eject_timeout: model_string(self.json, "EjectTimeout"),
    image: model_string(self.json, "Image"),
    image_name: model_string(self.json, "ImageName"),
    media_type: model_string(self.json, "MediaType"),
    transfer_method: model_string(self.json, "TransferMethod"),
    transfer_protocol_type: model_string(self.json, "TransferProtocolType"),
    user_name: model_string(self.json, "UserName"),
    inserted: model_optional(read_field(self.json, "Inserted", bool_value)),
    verify_certificate: model_bool(self.json, "VerifyCertificate"),
    write_protected: model_optional(
      read_field(self.json, "WriteProtected", bool_value),
    ),
    media_types: model_strings(self.json, "MediaTypes"),
    status: Value({
      json: status,
      state: model_string(status, "State"),
      health: model_string(status, "Health"),
      health_rollup: model_string(status, "HealthRollup"),
    }),
    supports_media_eject: virtual_media_advertises(
      self.json,
      "#VirtualMedia.EjectMedia",
    ),
    supports_media_insert: virtual_media_advertises(
      self.json,
      "#VirtualMedia.InsertMedia",
    ),
    odata_context: model_string(self.json, "@odata.context"),
    odata_type: model_string(self.json, "@odata.type"),
    oem: read_field(self.json, "Oem", value => value),
  }
}

///|
/// Fetches one advertised VirtualMedia URI and decodes its reported read model.
/// Image, user name and action URLs remain data; no image or action is requested.
///
/// ```mbt check
/// test {
///   let read = async fn(client : @moonredfish.Client, uri : String) {
///     let media = client.get_virtual_media(uri)
///     ignore(media.inserted)
///     ignore(media.resource.json)
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::get_virtual_media(
  self : Client,
  path : String,
) -> VirtualMedia {
  self.get(path).virtual_media()
}
