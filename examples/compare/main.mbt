///|
/// Test-only adapter. The runner supplies public samples or synthetic loopback data.
fn optional(value : String?) -> Json {
  match value {
    Some(value) => @json.to_json(value)
    None => @json.null
  }
}

///|
fn project(resource : @moonredfish.Resource) -> Json {
  {
    "uri": @json.to_json(resource.uri),
    "id": optional(resource.id),
    "name": optional(resource.name),
    "type": optional(resource.resource_type),
    "power": optional(resource.string("PowerState")),
  }
}

///|
async fn protocol(c : @moonredfish.Client) -> Json {
  let wrong = try {
    c.login("synthetic-user", "synthetic-wrong")
    0
  } catch {
    @moonredfish.DetailedHttpStatus(info) => info.status
    _ => 0
  }
  c.with_session("synthetic-user", "synthetic-password", async fn(client) {
    let systems = client.systems().map(project)
    let empty = client.chassis().length()
    let forbidden : Json = try {
      ignore(client.get("/redfish/v1/Forbidden"))
      @json.null
    } catch {
      @moonredfish.DetailedHttpStatus(info) =>
        {
          "status": @json.to_json(info.status),
          "code": optional(info.code),
          "message_ids": @json.to_json(info.message_ids),
        }
      _ => @json.null
    }
    let missing = try {
      ignore(client.get("/redfish/v1/Missing"))
      0
    } catch {
      @moonredfish.DetailedHttpStatus(info) => info.status
      _ => 0
    }
    let invalid = try {
      ignore(client.get("/redfish/v1/Invalid"))
      false
    } catch {
      @moonredfish.InvalidResponse(_) => true
      _ => false
    }
    let cycle = try {
      ignore(client.members("/redfish/v1/Cycle"))
      false
    } catch {
      @moonredfish.PaginationCycle => true
      _ => false
    }
    {
      "wrong_password": @json.to_json(wrong),
      "systems": @json.to_json(systems),
      "empty_chassis": @json.to_json(empty),
      "forbidden": forbidden,
      "missing": @json.to_json(missing),
      "invalid_json": @json.to_json(invalid),
      "pagination_cycle": @json.to_json(cycle),
    }
  })
}

///|
async fn main {
  let args = @env.args()
  if args.length() == 3 && args[1] == "drive-media-life" {
    println(drive_media_life_cases(args[2]).stringify())
    return
  }
  guard args.length() == 4 else { fail("run via python3 tools/test_gofish.py") }
  // Never turn this synthetic-credential test adapter into a device CLI.
  let port = if args[2].has_prefix("http://127.0.0.1:") {
    args[2][17:]
  } else if args[2].has_prefix("https://127.0.0.1:") {
    args[2][18:]
  } else {
    fail("comparison requires numeric loopback")
  }
  guard !port.is_empty() else { fail("comparison requires a port") }
  for c in port {
    guard c >= '0' && c <= '9' else { fail("invalid comparison port") }
  }
  let ca = if args[3] == "-" { None } else { Some(args[3]) }
  let c = @moonredfish.Client::new(
    args[2],
    ca_file?=ca,
    allow_loopback_http=true,
    detailed_errors=true,
  )
  let result : Json = match args[1] {
    "inventory" =>
      {
        "root": project(c.service_root()),
        "systems": @json.to_json(c.systems().map(project)),
        "chassis": @json.to_json(c.chassis().map(project)),
        "managers": @json.to_json(c.managers().map(project)),
      }
    "hardware" => hardware(c)
    "extended" => extended(c)
    "parity" => parity(c)
    "network-config" => network_config(c)
    "pcie" => pcie(c)
    "boot" => boot_inventory(c)
    "boot-option" => boot_option_metadata_inventory(c)
    "secure-boot" => secure_boot_metadata_inventory(c)
    "secure-boot-database" => secure_boot_database_metadata_inventory(c)
    "signature-metadata" => signature_metadata_inventory(c)
    "simple-storage" => simple_storage_inventory(c)
    "task" => task_inventory(c)
    "task-service" => task_service_metadata_inventory(c)
    "task-read" => task_metadata_inventory(c)
    "certificate" => certificate_inventory(c)
    "certificate-service" => certificate_service_inventory(c)
    "resource-read" => resource_read_inventory(c)
    "service-links" => service_link_inventory(c)
    "certificate-navigation" => certificate_navigation_inventory(c)
    "certificate-link-arrays" => certificate_link_array_inventory(c)
    "account-navigation" => account_navigation_inventory(c)
    "typed-collection" => typed_collection_inventory(c)
    "virtual-media-metadata" => virtual_media_metadata_inventory(c)
    "virtual-media" => virtual_media_inventory(c)
    "virtual-media-navigation" => virtual_media_navigation_inventory(c)
    "virtual-media-read" =>
      virtual_media_inventory(c, manifest="/redfish/v1/VirtualMediaReadTests")
    "action-info" => action_info_inventory(c)
    "account" => account_inventory(c)
    "account-service" => account_service_inventory(c)
    "account-policy" => account_policy_inventory(c)
    "account-mfa" => account_mfa_inventory(c)
    "external-provider" => external_provider_inventory(c)
    "account-settings" => account_settings_inventory(c)
    "key" => key_inventory(c)
    "key-policy" => key_policy_inventory(c)
    "key-service" => key_service_inventory(c)
    "session-service" => session_service_inventory(c)
    "settings" => settings_inventory(c)
    "settings-attributes" => settings_attributes_inventory(c)
    "key-collection" => key_collection_inventory(c)
    "protocol" => protocol(c)
    "reject_tls" => {
      let rejected = try {
        ignore(c.service_root())
        false
      } catch {
        @tls.TlsError(_) => true
        _ => false
      }
      { "tls_rejected": @json.to_json(rejected) }
    }
    _ => fail("unknown comparison mode")
  }
  println(result.stringify())
}
