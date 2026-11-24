///|
fn typed_certificate_json(item : @moonredfish.Certificate) -> Json {
  guard certificate_json(item) is Object(fields) else {
    abort("certificate projection")
  }
  fields["SPDM.SlotId"] = action_integer_json(item.spdm.slot_id)
  @json.to_json(fields)
}

///|
fn[T] typed_collection_json(
  result : @moonredfish.TypedCollection[T],
  project : (T) -> Json,
) -> Json raise {
  let errors : Map[String, Json] = Map([])
  for uri, error in result.failures {
    errors[uri] = @json.to_json(key_collection_error(error))
  }
  {
    "ok": result.failures.is_empty(),
    "error": @json.to_json(
      if result.failures.is_empty() {
        ""
      } else {
        "collection"
      },
    ),
    "value": {
      "items": match result.items {
        Null => { "state": "nil" }
        Value(items) =>
          { "state": "value", "value": @json.to_json(items.map(project)) }
        Missing => (fail("unexpected missing typed collection") : Json)
      },
      "failures": @json.to_json(errors),
    },
  }
}

///|
fn port_ethernet_interface_json(item : @moonredfish.EthernetInterface) -> Json {
  {
    "uri": @json.to_json(item.resource.uri),
    "id": optional(item.resource.id),
    "speed_mbps": match item.speed_mbps.value() {
      Some(value) => @json.to_json(value)
      None => @json.null
    },
    "mtu_bytes": match item.mtu_size_bytes.value() {
      Some(value) => Json::number(value.to_double(), repr=value.to_string())
      None => @json.null
    },
  }
}

///|
async fn port_ethernet_links_json(
  c : @moonredfish.Client,
  uri : String,
) -> Json {
  let port = c.get(uri).port()
  guard port.ethernet_interface_links() is Value(paths) else {
    fail("expected advertised Port EthernetInterface links")
  }
  let result = c.get_objects(paths, @moonredfish.Resource::ethernet_interface)
  let items : Array[Json] = result.items
    .value()
    .unwrap_or([])
    .map(port_ethernet_interface_json)
  {
    "items": @json.to_json(items),
    "failures": collection_http_failures(result.failures),
  }
}

///|
fn collection_http_failures(errors : Map[String, Error]) -> Json raise {
  let failures : Map[String, Int32] = Map([])
  for path, error in errors {
    failures[path] = match error {
      @moonredfish.HttpStatus(status) => status
      @moonredfish.DetailedHttpStatus(diagnostic) => diagnostic.status
      _ => fail("unexpected collection read failure")
    }
  }
  @json.to_json(failures)
}

///|
fn[T] collection_uris_json(
  result : @moonredfish.TypedCollection[T],
  uri : (T) -> String,
) -> Json raise {
  let items : Json = match result.items {
    Value(items) => @json.to_json(items.map(uri))
    Null => @json.null
    Missing => fail("unexpected missing typed collection")
  }
  { "items": items, "failures": collection_http_failures(result.failures) }
}

///|
async fn chassis_network_paths(c : @moonredfish.Client, uri : String) -> Json {
  let result = c.get(uri).chassis_info().network_adapters(c)
  guard result.failures.is_empty() && result.items is Value(adapters) else {
    fail("expected readable chassis network adapters")
  }
  let paths : Array[Json] = []
  for adapter in adapters {
    let ports = adapter.ports(c)
    guard ports.failures.is_empty() && ports.items is Value(items) else {
      fail("expected readable ports")
    }
    for port in items {
      guard port.ethernet_interface_links() is Value(links) else {
        fail("expected advertised Ethernet interfaces")
      }
      let interfaces = c.get_objects(
        links,
        @moonredfish.Resource::ethernet_interface,
      )
      guard interfaces.failures.is_empty() && interfaces.items is Value(items) else {
        fail("expected readable Ethernet interfaces")
      }
      for iface in items {
        paths.push(
          @json.to_json([
            adapter.resource.uri,
            port.resource.uri,
            iface.resource.uri,
          ]),
        )
      }
    }
  }
  @json.to_json(paths)
}

///|
async fn typed_collection_inventory(c : @moonredfish.Client) -> Json {
  guard c.get("/redfish/v1/TypedCollectionTests").json
    is { "Cases": Array(cases), .. } else {
    fail("typed collection manifest")
  }
  let out : Map[String, Json] = Map([])
  for probe in cases {
    guard probe
      is { "ID": String(id), "URI": String(uri), "Kind": String(kind), .. } else {
      fail("typed collection case")
    }
    out[id] = match kind {
      "account" =>
        typed_collection_json(
          c.list_referenced_manager_accounts(uri),
          account_manager_account_json,
        )
      "role" =>
        typed_collection_json(c.list_referenced_roles(uri), account_role_json)
      "certificate" =>
        typed_collection_json(
          c.list_referenced_certificates(uri),
          typed_certificate_json,
        )
      "port-ethernet-links" => port_ethernet_links_json(c, uri)
      "chassis-network-paths" => chassis_network_paths(c, uri)
      "chassis-adapters" => {
        let result = c.get(uri).chassis_info().network_adapters(c)
        collection_uris_json(result, adapter => adapter.resource.uri)
      }
      "chassis-pcie-devices" => {
        let result = c.get(uri).chassis_info().pcie_devices(c)
        collection_uris_json(result, device => device.resource.uri)
      }
      "device-pcie-functions" => {
        let result = c.get(uri).pcie_device().pcie_functions(c)
        collection_uris_json(result, item => item.resource.uri)
      }
      "system-pcie-devices" => {
        let result = c.get(uri).system_info().pcie_devices(c)
        collection_uris_json(result, device => device.resource.uri)
      }
      "system-pcie-functions" => {
        let result = c.get(uri).system_info().pcie_functions(c)
        collection_uris_json(result, item => item.resource.uri)
      }
      "strict-chassis-adapters" => {
        let chassis = c.get(uri)
        try c.network_adapters(chassis) catch {
          @moonredfish.HttpStatus(code) => { "status": @json.to_json(code) }
          @moonredfish.DetailedHttpStatus(info) =>
            { "status": @json.to_json(info.status) }
          error => raise error
        } noraise {
          field =>
            @json.to_json(field.value().unwrap_or([]).map(a => a.resource.uri))
        }
      }
      "adapter-ports" => {
        let adapter = c.get(uri).network_adapter()
        typed_collection_json(adapter.ports(c), port => {
          "uri": @json.to_json(port.resource.uri),
          "id": optional(port.resource.id),
          "link_status": field_json(port.link_status),
          "speed_gbps": field_json(port.current_speed_gbps),
        })
      }
      _ => fail("unexpected collection family")
    }
  }
  { "cases": @json.to_json(out) }
}
