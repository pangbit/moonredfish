///|
fn link(uri : String) -> Json {
  { "@odata.id": @json.to_json(uri) }
}

///|
fn collection(uris : Array[String]) -> Json {
  { "Members": @json.to_json(uris.map(link)) }
}

///|
fn inventory_snapshot() -> Map[String, Json] {
  let systems = "/redfish/v1/Systems"
  let system = systems + "/node"
  let peer = systems + "/peer"
  let cpus = system + "/Processors"
  let memory = system + "/Memory"
  let storage = system + "/Storage"
  let array = storage + "/array"
  let volumes = array + "/Volumes"
  let disk = "/redfish/v1/Chassis/rack/Drives/disk"
  let spare = "/redfish/v1/Chassis/rack/Drives/spare"
  let controller = array + "/Controllers/primary"
  let chassis = "/redfish/v1/Chassis"
  let rack = chassis + "/rack"
  let bay = chassis + "/bay"
  let shared = chassis + "/shared"
  let bay_power = bay + "/PowerSubsystem"
  let bay_supplies = bay_power + "/PowerSupplies"
  let device = rack + "/PCIeDevices/card"
  let functions = device + "/PCIeFunctions"
  let power = rack + "/PowerSubsystem"
  let supplies = power + "/PowerSupplies"
  let thermal = rack + "/ThermalSubsystem"
  let fans = thermal + "/Fans"
  let next_fans = fans + "?$skip=2"
  let sensors = rack + "/Sensors"
  let logs = rack + "/LogServices"
  let environment = logs + "/environment"
  let entries = environment + "/Entries"
  Map([
    ("/redfish/v1/", { "Systems": link(systems), "Chassis": link(chassis) }),
    (systems, collection([systems + "/unavailable", system, peer])),
    (
      system,
      {
        "Id": "node",
        "Links": { "Chassis": [link(rack), link(shared)] },
        "Processors": link(cpus),
        "Memory": link(memory),
        "PCIeDevices": [link(device)],
        "Storage": link(storage),
      },
    ),
    (peer, { "Id": "peer", "Links": { "Chassis": [link(bay), link(shared)] } }),
    (cpus, collection([cpus + "/cpu0"])),
    (
      cpus + "/cpu0",
      {
        "Id": "cpu0",
        "ProcessorType": "CPU",
        "Model": "Demo CPU",
        "TotalCores": 16,
      },
    ),
    (memory, collection([memory + "/dimm0"])),
    (
      memory + "/dimm0",
      { "Id": "dimm0", "DeviceLocator": "A1", "CapacityMiB": 32768 },
    ),
    (device, { "Id": "card", "PCIeFunctions": link(functions) }),
    (functions, collection([functions + "/0"])),
    (
      functions + "/0",
      {
        "Id": "0",
        "Links": {
          "Drives": [
            link(disk + "1"),
            link(rack + "/Drives/unavailable"),
            link(disk + "0"),
          ],
        },
      },
    ),
    (storage, collection([array])),
    (array, { "Id": "array", "Volumes": link(volumes) }),
    (volumes, collection([volumes + "/data"])),
    (
      volumes + "/data",
      {
        "Id": "data",
        "RAIDType": "RAID1",
        "Links": {
          "Drives": [link(disk + "0"), link(disk + "1")],
          "DedicatedSpareDrives": [link(spare)],
          "Controllers": [link(controller)],
        },
      },
    ),
    (
      disk + "0",
      { "Id": "disk0", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 },
    ),
    (
      disk + "1",
      { "Id": "disk1", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 },
    ),
    (
      spare,
      { "Id": "spare", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 },
    ),
    (
      controller,
      { "Id": "primary", "Model": "Demo controller", "FirmwareVersion": "2.1" },
    ),
    (chassis, collection([chassis + "/unavailable", bay, shared, rack])),
    (
      bay,
      {
        "Id": "bay",
        "Status": { "Health": "OK" },
        "PowerSubsystem": link(bay_power),
      },
    ),
    (bay_power, { "PowerSupplies": link(bay_supplies) }),
    (bay_supplies, collection([bay_supplies + "/C"])),
    (
      bay_supplies + "/C",
      { "Id": "C", "PowerCapacityWatts": 800, "Status": { "Health": "OK" } },
    ),
    (shared, { "Id": "shared", "Status": { "Health": "OK" } }),
    (
      rack,
      {
        "Id": "rack",
        "Status": { "Health": "OK" },
        "PowerSubsystem": link(power),
        "ThermalSubsystem": link(thermal),
        "Sensors": link(sensors),
        "LogServices": link(logs),
      },
    ),
    (
      power,
      {
        "Id": "PowerSubsystem",
        "PowerSupplies": link(supplies),
        "PowerSupplyRedundancy": [
          {
            "GroupName": "Main",
            "RedundancyType": "NPlusM",
            "MinNeededInGroup": 2,
            "Status": { "Health": "OK" },
            "RedundancyGroup": [
              link(supplies + "/A"),
              link(supplies + "/unavailable"),
              link(supplies + "/B"),
              link(supplies + "/C"),
            ],
          },
        ],
      },
    ),
    (
      supplies,
      collection([supplies + "/B", supplies + "/unavailable", supplies + "/A"]),
    ),
    (
      supplies + "/B",
      {
        "Id": "B",
        "PowerCapacityWatts": 1600,
        "Status": { "State": "Enabled", "Health": "OK" },
      },
    ),
    (
      supplies + "/A",
      {
        "Id": "A",
        "PowerCapacityWatts": 750.5,
        "Status": { "State": "Enabled", "Health": "Warning" },
      },
    ),
    (
      thermal,
      {
        "Id": "ThermalSubsystem",
        "Fans": link(fans),
        "FanRedundancy": [
          {
            "GroupName": "Exhaust",
            "RedundancyType": "NPlusM",
            "MinNeededInGroup": 2,
            "Status": { "Health": "OK" },
            "RedundancyGroup": [
              link(fans + "/A"),
              link(fans + "/unavailable"),
              link(fans + "/B"),
            ],
          },
          {
            "GroupName": "Intake",
            "RedundancyType": "NotRedundant",
            "MinNeededInGroup": 1,
            "Status": { "State": "Enabled" },
            "RedundancyGroup": [link(fans + "/C")],
          },
        ],
      },
    ),
    (
      fans,
      {
        "Members": [link(fans + "/B"), link(fans + "/unavailable")],
        "Members@odata.nextLink": Json::string(next_fans),
      },
    ),
    (next_fans, collection([fans + "/A"])),
    (
      fans + "/B",
      {
        "Id": "B",
        "SpeedPercent": { "Reading": 42.5 },
        "Status": { "Health": "OK" },
      },
    ),
    (
      fans + "/A",
      {
        "Id": "A",
        "SpeedPercent": { "Reading": 0 },
        "Status": { "Health": "Warning" },
      },
    ),
    (logs, collection([environment])),
    (environment, { "Id": "environment", "Entries": link(entries) }),
    (
      entries,
      {
        "Members": [link(entries + "/9"), link(entries + "/unavailable")],
        "Members@odata.nextLink": @json.to_json(entries + "?$skip=2"),
      },
    ),
    (entries + "?$skip=2", collection([entries + "/2"])),
    (
      entries + "/9",
      {
        "Id": "9",
        "EntryType": "Event",
        "Created": "2026-01-06T09:00:00Z",
        "Severity": "Warning",
        "Message": "Inlet temperature above range.",
      },
    ),
    (
      entries + "/2",
      {
        "Id": "2",
        "EntryType": "Event",
        "Created": "2026-01-06T09:05:00Z",
        "Severity": "OK",
        "Message": "Inlet temperature returned to range.",
      },
    ),
    (sensors, collection([sensors + "/inlet"])),
    (
      sensors + "/inlet",
      {
        "Id": "inlet",
        "ReadingType": "Temperature",
        "Reading": 23.5,
        "ReadingUnits": "Cel",
      },
    ),
  ])
}
