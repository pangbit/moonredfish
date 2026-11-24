///|
test "virtual media metadata and enum constants" {
  let raw : Json = {
    "@odata.context": "/redfish/v1/$metadata#VirtualMedia.VirtualMedia",
    "@odata.type": "#VirtualMedia.v1_6_5.VirtualMedia",
    "Oem": { "Synthetic": true },
    "ConnectedVia": "URI",
    "EjectPolicy": "Timed",
    "MediaTypes": ["CD", "DVD"],
    "TransferMethod": "Stream",
    "TransferProtocolType": "HTTPS",
  }
  let media = @moonredfish.parse_resource("/redfish/v1/VirtualMedia/1", raw).virtual_media()
  assert_eq(media.resource.json, raw)
  assert_eq(media.connected_via.value(), Some("URI"))
  assert_eq(media.eject_policy.value(), Some("Timed"))
  assert_eq(media.media_types.value(), Some(["CD", "DVD"]))
  assert_eq(media.transfer_method.value(), Some("Stream"))
  assert_eq(media.transfer_protocol_type.value(), Some("HTTPS"))
  assert_eq(
    media.odata_context.value(),
    Some("/redfish/v1/$metadata#VirtualMedia.VirtualMedia"),
  )
  assert_eq(media.odata_type.value(), Some("#VirtualMedia.v1_6_5.VirtualMedia"))
  assert_eq(media.oem.value(), Some({ "Synthetic": true }))
  assert_eq(
    [
      @moonredfish.NotConnectedConnectedVia,
      @moonredfish.URIConnectedVia,
      @moonredfish.AppletConnectedVia,
      @moonredfish.OemConnectedVia,
    ],
    ["NotConnected", "URI", "Applet", "Oem"],
  )
  assert_eq(
    [
      @moonredfish.OnPowerOffEjectPolicy,
      @moonredfish.SessionEjectPolicy,
      @moonredfish.TimedEjectPolicy,
      @moonredfish.AfterUseEjectPolicy,
      @moonredfish.PersistentEjectPolicy,
    ],
    ["OnPowerOff", "Session", "Timed", "AfterUse", "Persistent"],
  )
  assert_eq(
    [
      @moonredfish.CDVirtualMediaType,
      @moonredfish.FloppyVirtualMediaType,
      @moonredfish.USBStickVirtualMediaType,
      @moonredfish.DVDVirtualMediaType,
    ],
    ["CD", "Floppy", "USBStick", "DVD"],
  )
  assert_eq(
    [@moonredfish.StreamTransferMethod, @moonredfish.UploadTransferMethod],
    ["Stream", "Upload"],
  )
  assert_eq(
    [
      @moonredfish.CIFSVirtualMediaTransferProtocolType,
      @moonredfish.FTPVirtualMediaTransferProtocolType,
      @moonredfish.SFTPVirtualMediaTransferProtocolType,
      @moonredfish.HTTPVirtualMediaTransferProtocolType,
      @moonredfish.HTTPSVirtualMediaTransferProtocolType,
      @moonredfish.NFSVirtualMediaTransferProtocolType,
      @moonredfish.SCPVirtualMediaTransferProtocolType,
      @moonredfish.TFTPVirtualMediaTransferProtocolType,
      @moonredfish.OEMVirtualMediaTransferProtocolType,
    ],
    ["CIFS", "FTP", "SFTP", "HTTP", "HTTPS", "NFS", "SCP", "TFTP", "OEM"],
  )
}

///|
test "virtual media defaults unknown values and malformed metadata" {
  let media = @moonredfish.parse_resource("/redfish/v1/VirtualMedia/1", {
    "ConnectedVia": null,
    "EjectPolicy": null,
    "Inserted": null,
    "MediaTypes": null,
    "Status": null,
    "WriteProtected": null,
  }).virtual_media()
  assert_eq(media.connected_via.value(), Some(""))
  assert_eq(media.eject_policy.value(), Some(""))
  assert_true(media.inserted is Null)
  assert_true(media.write_protected is Null)
  assert_true(media.media_types is Null)
  assert_eq(
    media.status.value().map(status => status.health.value()),
    Some(Some("")),
  )
  assert_true(media.oem is Missing)
  let future = @moonredfish.parse_resource("/redfish/v1/VirtualMedia/1", {
    "ConnectedVia": "FutureConnection",
    "EjectPolicy": "FuturePolicy",
    "MediaTypes": ["FutureMedia"],
    "TransferMethod": "FutureMethod",
    "TransferProtocolType": "FutureProtocol",
  }).virtual_media()
  assert_eq(future.connected_via.value(), Some("FutureConnection"))
  assert_eq(future.eject_policy.value(), Some("FuturePolicy"))
  assert_eq(future.media_types.value(), Some(["FutureMedia"]))
  assert_eq(future.transfer_method.value(), Some("FutureMethod"))
  assert_eq(future.transfer_protocol_type.value(), Some("FutureProtocol"))
  for
    raw in ([{ "@odata.type": false }, { "MediaTypes": [false] }] : Array[Json]) {
    assert_true(
      try {
        ignore(
          @moonredfish.parse_resource("/redfish/v1/VirtualMedia/1", raw).virtual_media(),
        )
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
}

///|
async test "virtual media raw bytes and separate typed certificate navigation" {
  let body = "{\"Id\":\"Media\",\"@odata.type\":\"#VirtualMedia.v1_6_5.VirtualMedia\",\"ConnectedVia\":\"URI\"}"
  with_account_service_response(body, 0, async fn(endpoint) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let media = client.get_virtual_media("/redfish/v1/AccountServiceBudgetTest")
    assert_eq(media.connected_via.value(), Some("URI"))
    assert_eq(media.resource.raw_data(), @utf8.encode(body))
  })
  let empty_client = @moonredfish.Client::new(
    "http://127.0.0.1:1",
    allow_loopback_http=true,
  )
  let empty = @moonredfish.parse_resource("/redfish/v1/VirtualMedia/1", {}).virtual_media()
  assert_true(empty.certificates(empty_client).items is Null)
  assert_true(empty.client_certificates(empty_client).items is Null)
  let server_collection = "/redfish/v1/VirtualMedia/ServerCertificates"
  let client_collection = "/redfish/v1/VirtualMedia/ClientCertificates"
  let media = @moonredfish.parse_resource("/redfish/v1/VirtualMedia/1", {
    "Certificates": { "@odata.id": @json.to_json(server_collection) },
    "ClientCertificates": { "@odata.id": @json.to_json(client_collection) },
  }).virtual_media()
  let routes : Map[String, (Int32, String)] = Map([])
  routes[server_collection] = (
    200, "{\"Members\":[{\"Id\":\"server\",\"CertificateString\":\"synthetic-server\"}]}",
  )
  routes[client_collection] = (
    200, "{\"Members\":[{\"Id\":\"client\",\"CertificateString\":\"synthetic-client\"}]}",
  )
  with_query_routes(routes, [server_collection, client_collection], async fn(
    endpoint,
  ) {
    let client = @moonredfish.Client::new(endpoint, allow_loopback_http=true)
    let server = media.certificates(client)
    let client_identity = media.client_certificates(client)
    guard server.items is Value(server_items) &&
      client_identity.items is Value(client_items) else {
      fail("expected certificate collections")
    }
    assert_eq(server_items.map(item => item.resource.id), [Some("server")])
    assert_eq(client_items.map(item => item.resource.id), [Some("client")])
    assert_true(
      server.failures.is_empty() && client_identity.failures.is_empty(),
    )
  })
}
