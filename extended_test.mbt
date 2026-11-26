///|
test "drive and volume preserve null zero identifiers and unknown enums" {
  let raw : Json = {
    "CapacityBytes": 0,
    "FailurePredicted": false,
    "Protocol": "FutureProtocol",
    "MediaType": null,
    "SerialNumber": "synthetic-drive",
    "RAIDType": "FutureRAID",
    "Status": { "Health": "FutureHealth" },
    "Oem": { "Synthetic": true },
  }
  let r = @moonredfish.parse_resource("/redfish/v1/Drives/0", raw)
  let d = r.drive()
  assert_eq(d.capacity_bytes.value(), Some(0.0))
  assert_eq(d.failure_predicted.value(), Some(false))
  assert_true(d.media_type is Null)
  assert_true(d.revision is Missing)
  assert_eq(d.protocol.value(), Some("FutureProtocol"))
  assert_eq(d.resource.json, raw)
  assert_eq(r.volume().raid_type.value(), Some("FutureRAID"))
  assert_true(r.volume().volume_type is Missing)
  assert_true(r.storage().status is Value(_))
}

///|
test "saved volume usage, boot capability and LUN preserve independent reported values" {
  let path = "/redfish/v1/Storage/demo/Volumes/A"
  let saved = @moonredfish.parse_resource(path, {
    "VolumeUsage": "SystemData", "IsBootCapable": false, "LogicalUnitNumber": 0,
  }).volume()
  assert_true(saved.volume_usage() is Value("SystemData"))
  assert_true(saved.is_boot_capable() is Value(false))
  assert_true(saved.logical_unit_number() is Value(0L))
  let unknown = @moonredfish.parse_resource(path, { "VolumeUsage": "FutureUsage" }).volume()
  assert_true(unknown.volume_usage() is Value("FutureUsage"))
  assert_true(unknown.is_boot_capable() is Missing && unknown.logical_unit_number() is Missing)
  let body =
    #|{"IsBootCapable":true,"LogicalUnitNumber":9007199254740993}
  let partial = @moonredfish.parse_resource(path, @json.parse(body, preserve_number_repr=true)).volume()
  assert_true(partial.volume_usage() is Missing && partial.is_boot_capable() is Value(true))
  assert_true(partial.logical_unit_number() is Value(9007199254740993L))
  let unset = @moonredfish.parse_resource(path, {
    "VolumeUsage": null, "IsBootCapable": null, "LogicalUnitNumber": null,
  }).volume()
  assert_true(unset.volume_usage() is Null && unset.is_boot_capable() is Null)
  assert_true(unset.logical_unit_number() is Null)
  let omitted = @moonredfish.parse_resource(path, {
    "Id": "7", "Name": "Boot volume", "RAIDType": "RAID1",
    "Links": { "StorageGroups": [{ "@odata.id": "/redfish/v1/Storage/demo/StorageGroups/A" }] },
  }).volume()
  assert_true(omitted.volume_usage() is Missing && omitted.is_boot_capable() is Missing)
  assert_true(omitted.logical_unit_number() is Missing)
}

///|
test "saved volume compression, deduplication and allocation policy are independent" {
  let path = "/redfish/v1/Storage/demo/Volumes/A"
  let saved = @moonredfish.parse_resource(path, {
    "Compressed": false, "Deduplicated": true, "ProvisioningPolicy": "Thin",
  }).volume()
  assert_true(saved.compressed() is Value(false) && saved.deduplicated() is Value(true))
  assert_true(saved.provisioning_policy() is Value("Thin"))
  let other = @moonredfish.parse_resource(path, {
    "Compressed": true, "Deduplicated": false, "ProvisioningPolicy": "FuturePolicy",
  }).volume()
  assert_true(other.compressed() is Value(true) && other.deduplicated() is Value(false))
  assert_true(other.provisioning_policy() is Value("FuturePolicy"))
  let partial = @moonredfish.parse_resource(path, {
    "Compressed": null, "ProvisioningPolicy": "",
  }).volume()
  assert_true(partial.compressed() is Null && partial.deduplicated() is Missing)
  assert_true(partial.provisioning_policy() is Value(""))
  let unset = @moonredfish.parse_resource(path, {
    "Deduplicated": null, "ProvisioningPolicy": null, "CapacityBytes": 4096,
  }).volume()
  assert_true(unset.compressed() is Missing && unset.deduplicated() is Null)
  assert_true(unset.provisioning_policy() is Null)
  let omitted = @moonredfish.parse_resource(path, { "CapacityBytes": 0, "VolumeUsage": "Data" }).volume()
  assert_true(omitted.compressed() is Missing && omitted.deduplicated() is Missing)
  assert_true(omitted.provisioning_policy() is Missing)
}

///|
test "saved volume span, connection and recoverable source counts retain the exact top-level declarations" {
  let path = "/redfish/v1/Storage/demo/Volumes/A"
  let wire = (
    #|{"MediaSpanCount":9007199254740993,"Connections@odata.count":9007199254740995,
    #| "RecoverableCapacitySourceCount":9223372036854775807,
    #| "Connections":[],"RecoverableCapacitySource@odata.count":2,"CapacitySources@odata.count":4}
  )
  let large = @moonredfish.parse_resource(path, @json.parse(wire, preserve_number_repr=true)).volume()
  assert_true(large.media_span_count() is Value(9007199254740993L))
  assert_true(large.connections_count() is Value(9007199254740995L))
  assert_true(large.recoverable_capacity_source_count() is Value(9223372036854775807L))
  assert_true(large.connection_uris() is Value([]))
  let other = @moonredfish.parse_resource(path, {
    "Connections": [{ "@odata.id": "/redfish/v1/StorageServices/demo/Connections/C1" }],
    "Links": { "Connections@odata.count": 8, "Drives": [] },
    "CapacitySources": [{}], "CapacitySources@odata.count": 11,
    "RecoverableCapacitySource@odata.count": 3, "RAIDType": "RAID10",
  }).volume()
  assert_true(other.connections_count() is Missing && other.media_span_count() is Missing)
  assert_true(other.recoverable_capacity_source_count() is Missing)
  let zeros = @moonredfish.parse_resource(path, {
    "MediaSpanCount": 0, "Connections@odata.count": 0, "RecoverableCapacitySourceCount": 0,
  }).volume()
  for field in [zeros.media_span_count(), zeros.connections_count(), zeros.recoverable_capacity_source_count()] {
    assert_true(field is Value(0L))
  }
  let unset = @moonredfish.parse_resource(path, {
    "MediaSpanCount": null, "Connections@odata.count": null, "RecoverableCapacitySourceCount": null,
  }).volume()
  for field in [unset.media_span_count(), unset.connections_count(), unset.recoverable_capacity_source_count()] {
    assert_true(field is Null)
  }
}

///|
test "saved volume identity strings keep their own values and presence" {
  let path = "/redfish/v1/Storage/demo/Volumes/A"
  let reported = @moonredfish.parse_resource(path, {
    "Id": "A", "Name": "Logical volume A", "DisplayName": "  Synthetic archive  ",
    "Manufacturer": "Demo Volume Works", "Model": "0007-VOL",
    "Identifiers": [{ "DurableName": "different-id", "DurableNameFormat": "Vendor" }],
  }).volume()
  assert_eq(reported.resource.name, Some("Logical volume A"))
  assert_true(reported.display_name() is Value("  Synthetic archive  "))
  assert_true(reported.manufacturer() is Value("Demo Volume Works") && reported.model() is Value("0007-VOL"))
  let absent = @moonredfish.parse_resource(path, {
    "Id": "A", "Name": "Logical volume A", "Identifiers": [{ "DurableName": "id-only" }],
    "Links": { "Drives": [{ "@odata.id": "/redfish/v1/Drives/D" }] },
  }).volume()
  for field in [absent.display_name(), absent.manufacturer(), absent.model()] {
    assert_true(field is Missing)
  }
  let empty = @moonredfish.parse_resource(path, {
    "Name": "Logical volume A", "DisplayName": "", "Manufacturer": "", "Model": "",
  }).volume()
  for field in [empty.display_name(), empty.manufacturer(), empty.model()] {
    assert_true(field is Value(""))
  }
  let unset = @moonredfish.parse_resource(path, {
    "Name": "Logical volume A", "DisplayName": null, "Manufacturer": null, "Model": null,
  }).volume()
  for field in [unset.display_name(), unset.manufacturer(), unset.model()] {
    assert_true(field is Null)
  }
}

///|
test "saved volume access capabilities and I/O performance mode retain independent presence" {
  let path = "/redfish/v1/Storage/demo/Volumes/A"
  let volume = @moonredfish.parse_resource(path, {
    "AccessCapabilities": ["Read", null, "", "FutureCapability", "Read"],
    "IOPerfModeEnabled": false,
  }).volume()
  assert_true(
    volume.access_capabilities() is Value([Value("Read"), Null, Value(""), Value("FutureCapability"), Value("Read")]),
  )
  assert_true(volume.io_perf_mode_enabled() is Value(false))
  let empty = @moonredfish.parse_resource(path, { "AccessCapabilities": [], "IOPerfModeEnabled": true }).volume()
  assert_true(empty.access_capabilities() is Value([]) && empty.io_perf_mode_enabled() is Value(true))
  let caps_only = @moonredfish.parse_resource(path, { "AccessCapabilities": ["Streaming"] }).volume()
  assert_true(caps_only.io_perf_mode_enabled() is Missing)
  let mode_only = @moonredfish.parse_resource(path, { "IOPerfModeEnabled": false }).volume()
  assert_true(mode_only.access_capabilities() is Missing)
  let unset = @moonredfish.parse_resource(path, { "AccessCapabilities": null, "IOPerfModeEnabled": null }).volume()
  assert_true(unset.access_capabilities() is Null && unset.io_perf_mode_enabled() is Null)
  let absent = @moonredfish.parse_resource(path, { "VolumeUsage": "Data", "CapacityBytes": 0 }).volume()
  assert_true(absent.access_capabilities() is Missing && absent.io_perf_mode_enabled() is Missing)
}

///|
test "network views distinguish false null missing and unknown link state" {
  let raw : Json = {
    "MACAddress": "02:00:00:00:00:01",
    "InterfaceEnabled": false,
    "FullDuplex": null,
    "SpeedMbps": 0,
    "LinkStatus": "FutureLinkState",
    "Manufacturer": "Synthetic",
  }
  let r = @moonredfish.parse_resource("/redfish/v1/Network/0", raw)
  let n = r.ethernet_interface()
  assert_eq(n.mac_address.value(), Some("02:00:00:00:00:01"))
  assert_eq(n.interface_enabled.value(), Some(false))
  assert_true(n.full_duplex is Null)
  assert_true(n.permanent_mac_address is Missing)
  assert_eq(n.speed_mbps.value(), Some(0.0))
  assert_eq(n.link_status.value(), Some("FutureLinkState"))
  assert_eq(r.network_adapter().manufacturer.value(), Some("Synthetic"))
}

///|
test "logs firmware and BIOS retain structured values without interpreting permissions" {
  let attributes : Json = {
    "BootMode": "Uefi",
    "Retries": 0,
    "Enabled": false,
    "Unset": null,
  }
  let raw : Json = {
    "ServiceEnabled": false,
    "MaxNumberOfRecords": 0,
    "OverWritePolicy": "FuturePolicy",
    "EntryType": "FutureEntryType",
    "Message": "Synthetic private message",
    "MessageArgs": ["Synthetic argument"],
    "Severity": null,
    "Updateable": false,
    "Version": "synthetic-v1",
    "Attributes": attributes,
    "AttributeRegistry": "SyntheticRegistry",
  }
  let r = @moonredfish.parse_resource("/redfish/v1/Synthetic/0", raw)
  assert_eq(r.log_service().max_number_of_records.value(), Some(0.0))
  assert_eq(r.log_service().service_enabled.value(), Some(false))
  assert_eq(r.log_entry().message_args.value(), Some(["Synthetic argument"]))
  assert_true(r.log_entry().severity is Null)
  assert_true(r.log_entry().created is Missing)
  assert_eq(r.software_inventory().updateable.value(), Some(false))
  assert_eq(r.bios().attributes.value(), Some(attributes))
  assert_eq(r.bios().resource.json, raw)
}

///|
test "log entry code and event type come from their own reported properties" {
  let path = "/redfish/v1/Chassis/rack/LogServices/events/Entries/1"
  let sel = @moonredfish.parse_resource(path, {
    "EntryType": "SEL",
    "EntryCode": "Upper Critical - going high",
  }).log_entry()
  assert_true(sel.entry_code() is Value("Upper Critical - going high"))
  assert_true(sel.event_type() is Missing)
  let event = @moonredfish.parse_resource(path, {
    "EntryType": "Event",
    "EventType": "StatusChange",
  }).log_entry()
  assert_true(event.entry_code() is Missing)
  assert_true(event.event_type() is Value("StatusChange"))
  for category in ["SEL", "Event"] {
    let entry = @moonredfish.parse_resource(path, {
      "EntryType": Json::string(category),
      "Severity": "Warning",
      "MessageId": "Example.1.0.ThresholdCrossed",
    }).log_entry()
    assert_eq(entry.entry_type.value(), Some(category))
    assert_true(entry.entry_code() is Missing && entry.event_type() is Missing)
  }
}

///|
test "log entry code and event type preserve null, empty and unlisted strings" {
  let path = "/redfish/v1/Chassis/rack/LogServices/events/Entries/2"
  let blank_code = @moonredfish.parse_resource(path, {
    "EntryCode": "",
    "EventType": null,
  }).log_entry()
  assert_true(
    blank_code.entry_code() is Value("") && blank_code.event_type() is Null,
  )
  let blank_type = @moonredfish.parse_resource(path, {
    "EntryCode": null,
    "EventType": "",
  }).log_entry()
  assert_true(
    blank_type.entry_code() is Null && blank_type.event_type() is Value(""),
  )
  let unlisted = @moonredfish.parse_resource(path, {
    "EntryType": "SEL",
    "EntryCode": "Example Code",
    "EventType": "ExampleEvent",
  }).log_entry()
  assert_true(
    unlisted.entry_code() is Value("Example Code") &&
    unlisted.event_type() is Value("ExampleEvent"),
  )
}

///|
test "extended views reject malformed fields and out of range integer numbers" {
  for
    raw in (
      [
        { "CapacityBytes": -1 },
        { "CapacityBytes": 1.5 },
        { "CapacityBytes": 9007199254740992.0 },
        { "CapacityBytes": "1" },
        { "FailurePredicted": 0 },
        { "Protocol": true },
      ] : Array[Json]) {
    assert_true(
      try {
        ignore(@moonredfish.parse_resource("/redfish/v1/Drives/0", raw).drive())
        false
      } catch {
        @moonredfish.InvalidResponse(_) => true
        _ => false
      },
    )
  }
  let r = @moonredfish.parse_resource("/redfish/v1/Synthetic/0", {
    "InterfaceEnabled": "true",
    "ServiceEnabled": 1,
    "Updateable": [],
    "Attributes": [],
    "MessageArgs": [null],
    "Status": false,
  })
  assert_true(
    try {
      ignore(r.ethernet_interface())
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(r.network_adapter())
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(r.log_service())
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(r.log_entry())
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(r.software_inventory())
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(r.bios())
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    },
  )
}

///|
test "BIOS object and log arguments keep all three states" {
  let absent = @moonredfish.parse_resource("/redfish/v1/Synthetic/0", {})
  let null = @moonredfish.parse_resource("/redfish/v1/Synthetic/0", {
    "Attributes": null,
    "MessageArgs": null,
  })
  let empty = @moonredfish.parse_resource("/redfish/v1/Synthetic/0", {
    "Attributes": {},
    "MessageArgs": [],
  })
  assert_true(absent.bios().attributes is Missing)
  assert_true(null.bios().attributes is Null)
  assert_eq(empty.bios().attributes.value(), Some({}))
  assert_true(absent.log_entry().message_args is Missing)
  assert_true(null.log_entry().message_args is Null)
  assert_eq(empty.log_entry().message_args.value(), Some([]))
}
