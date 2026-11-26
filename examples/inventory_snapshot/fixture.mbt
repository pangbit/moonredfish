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
  let facilities = "/redfish/v1/Facilities/catalog"
  let facility_page = facilities + "?cursor=next"
  let facility_reading = facilities + "/B/Telemetry/facility"
  let outdoor_reading = facilities + "/B/Telemetry/outdoors"
  let facility_domains = facilities + "/B/Power/Inventory"
  let managers = "/redfish/v1/Managers"
  let manager_page = managers + "?cursor=peers"
  let manager = managers + "/demo"
  let managed_peer = managers + "/managed-peer"
  let managing_peer = managers + "/managing-peer"
  let manager_diagnostics = manager + "/Telemetry/diagnostics"
  let manager_active = "/redfish/v1/UpdateService/FirmwareInventory/manager-current"
  let manager_applicable = "/redfish/v1/UpdateService/FirmwareInventory/manager-available"
  let root_storage = "/redfish/v1/Storage/catalog"
  let root_storage_page = root_storage + "?cursor=next"
  let root_luns = root_storage + "/B/Luns/current"
  let root_media = "/redfish/v1/Chassis/root-array/Drives"
  let storage_services = "/redfish/v1/StorageServices/catalog"
  let service_metrics = storage_services + "/B/Telemetry/current"
  let service_media = storage_services + "/B/Media"
  let service_exports = storage_services + "/B/Exports"
  let service_pools = storage_services + "/B/Pools"
  let service_classes = storage_services + "/B/Policy/options"
  let service_spares = storage_services + "/B/SpareProfile/present"
  let service_file_systems = storage_services + "/B/Files/Inventory"
  let fs_metrics = service_file_systems + "/demofs/Telemetry/current"
  let pool_volumes = service_pools + "/B/Allocated"
  let pool_metrics = service_pools + "/B/Telemetry/live"
  let registries = "/redfish/v1/Registries/catalog"
  let job_service = "/redfish/v1/JobService"
  let jobs = job_service + "/History/current"
  let event_service = "/redfish/v1/EventService"
  let telemetry = "/redfish/v1/TelemetryService"
  let reports = telemetry + "/Archive/current"
  let report_defs = telemetry + "/Policy/definitions"
  let metric_defs = telemetry + "/MetricCatalog/current"
  let equipment = "/redfish/v1/ThermalEquipment/plant"
  let power_equipment = "/redfish/v1/PowerEquipment/site"
  let rack_pdus = power_equipment + "/Rack"
  let rack_pdu_metrics = rack_pdus + "/B/Telemetry/live"
  let rack_mains = rack_pdus + "/B/Inputs"
  let rack_branches = rack_pdus + "/B/BranchOutputs"
  let rack_outlets = rack_pdus + "/B/Receptacles"
  let rack_outlet_groups = rack_pdus + "/B/OutletGroups"
  let floor_pdus = power_equipment + "/Floor"
  let floor_feeders = floor_pdus + "/B/FeederOutputs"
  let floor_subfeeds = floor_pdus + "/B/AuxiliaryOutputs"
  let power_shelves = power_equipment + "/Shelves"
  let power_buses = power_equipment + "/Buses"
  let power_switchgear = power_equipment + "/Switches"
  let power_transfers = power_equipment + "/Transfer"
  let equipment_loops = equipment + "/CoolingLoops"
  let cdus = equipment + "/LiquidModules"
  let exchangers = equipment + "/AirRejectors"
  let immersion = equipment + "/Tanks"
  let rpus = equipment + "/ReservoirPumps"
  let unit_filters = cdus + "/B/Strainers"
  let unit_pumps = cdus + "/B/PumpRack"
  let unit_supply = cdus + "/B/Supply"
  let unit_return = cdus + "/B/Return"
  let unit_reservoirs = cdus + "/B/Vessels"
  let reservoir_filters = unit_reservoirs + "/B/Strainers"
  let primary_ports = equipment_loops + "/B/SupplyPorts"
  let secondary_ports = equipment_loops + "/B/ReturnPorts"
  let systems = "/redfish/v1/Systems"
  let system = systems + "/node"
  let peer = systems + "/peer"
  let storage_systems = "/redfish/v1/StorageSystems/catalog"
  let storage_host = storage_systems + "/host"
  let cpus = system + "/Processors"
  let cpu_metrics = cpus + "/cpu0/Telemetry/current"
  let cpu_environment = cpus + "/cpu0/Telemetry/environment"
  let cpu_assembly = cpus + "/cpu0" + "/Parts/catalog"
  let memory = system + "/Memory"
  let memory_metrics = memory + "/dimm0/Telemetry/summary"
  let memory_environment = memory + "/dimm0/Telemetry/environment"
  let memory_assembly = memory + "/dimm0" + "/Parts/catalog"
  let storage = system + "/Storage"
  let shelf = storage + "/shelf"
  let shelf_modules = shelf + "/Modules"
  let shelf_disk = "/redfish/v1/Chassis/rack/Drives/bay"
  let array = storage + "/array"
  let volumes = array + "/Volumes"
  let local_pools = array + "/Pools"
  let local_allocations = local_pools + "/B/Allocation/current"
  let local_spare_sets = array + "/Spares/sets"
  let local_classes = local_pools + "/B/Policy/options"
  let subsystem_metrics = array + "/Telemetry/current"
  let volume_metrics = volumes + "/data/Telemetry/measurements"
  let disk = "/redfish/v1/Chassis/rack/Drives/disk"
  let disk_active_software = "/redfish/v1/UpdateService/FirmwareInventory/disk-current"
  let disk_applicable_software = "/redfish/v1/UpdateService/FirmwareInventory/disk-available"
  let spare = "/redfish/v1/Chassis/rack/Drives/spare"
  let raid5_a = "/redfish/v1/Chassis/rack/Drives/raid5-a-"
  let raid5_b = "/redfish/v1/Chassis/rack/Drives/raid5-b-"
  let drive_metrics = disk + "0/Telemetry/counters"
  let drive_environment = disk + "0/Telemetry/environment"
  let drive_assembly = disk + "0" + "/Parts/catalog"
  let controller = array + "/Controllers/primary"
  let controller_metrics = controller + "/Telemetry/errors"
  let controller_environment = controller + "/Telemetry/environment"
  let controller_assembly = controller + "/Parts/catalog"
  let chassis = "/redfish/v1/Chassis"
  let rack = chassis + "/rack"
  let bay = chassis + "/bay"
  let shared = chassis + "/shared"
  let chassis_environment = rack + "/Telemetry/environment"
  let rack_assembly = rack + "/Parts/catalog"
  let bay_power = bay + "/PowerSubsystem"
  let bay_supplies = bay_power + "/PowerSupplies"
  let bay_logs = bay + "/LogServices"
  let bay_history = bay_logs + "/environment"
  let bay_entries = bay_history + "/Entries"
  let shared_sensors = shared + "/Sensors"
  let device = rack + "/PCIeDevices/card"
  let absent_device = rack + "/PCIeDevices/empty-slot"
  let pci_assembly = device + "/Parts/catalog"
  let pcie_environment = device + "/Telemetry/environment"
  let remote_pcie_port = "/redfish/v1/Fabrics/pcie/Switches/root/Ports/0"
  let remote_pcie_metrics = remote_pcie_port + "/Telemetry/wire"
  let adapters = rack + "/NetworkAdapters"
  let nic = adapters + "/0"
  let nic_assembly = nic + "/Parts/catalog"
  let nic_metrics = nic + "/Telemetry/counters"
  let nic_environment = nic + "/Telemetry/environment"
  let nic_functions = nic + "/Functions"
  let function_metrics = nic_functions + "/0/Telemetry/live"
  let nic_ports = nic + "/Ports"
  let nic_port = nic_ports + "/0"
  let port_metrics = nic_port + "/Telemetry/wire"
  let port_environment = nic_port + "/Telemetry/environment"
  let functions = device + "/PCIeFunctions"
  let power = rack + "/PowerSubsystem"
  let supplies = power + "/PowerSupplies"
  let batteries = power + "/EnergyStorage"
  let battery_metrics = batteries + "/B/Telemetry/live"
  let supply_metrics = supplies + "/B/Telemetry/live"
  let thermal = rack + "/ThermalSubsystem"
  let leak_detectors = rack + "/CoolingSafety/current"
  let leak_detection = thermal + "/Telemetry/leak-status"
  let thermal_metrics = thermal + "/Telemetry/summary"
  let fans = thermal + "/Fans"
  let supply_assembly = supplies + "/B" + "/Parts/catalog"
  let battery_assembly = batteries + "/B" + "/Parts/catalog"
  let fan_assembly = fans + "/B" + "/Parts/catalog"
  let filters = thermal + "/LiquidFilters/current"
  let pumps = thermal + "/CoolingPumps/current"
  let heaters = thermal + "/LocalHeaters/current"
  let heater_metrics = heaters + "/B/Telemetry/heating"
  let coolant_connectors = thermal + "/LiquidConnections/current"
  let next_fans = fans + "?$skip=2"
  let sensors = rack + "/Sensors"
  let logs = rack + "/LogServices"
  let environment = logs + "/environment"
  let entries = environment + "/Entries"
  Map([
    (
      supply_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo PSU FRU",
            "PartNumber": "DEMO-PSU-FRU",
            "BinaryDataURI": Json::string(supplies + "/B" + "/Parts/image"),
          },
        ],
      },
    ),
    (
      battery_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo battery FRU",
            "PartNumber": "DEMO-BATTERY-FRU",
            "BinaryDataURI": Json::string(batteries + "/B" + "/Parts/image"),
          },
        ],
      },
    ),
    (
      fan_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo fan FRU",
            "PartNumber": "DEMO-FAN-FRU",
            "BinaryDataURI": Json::string(fans + "/B" + "/Parts/image"),
          },
        ],
      },
    ),
    (
      cpu_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo CPU package",
            "PartNumber": "DEMO-CPU-FRU",
            "BinaryDataURI": Json::string(cpus + "/cpu0" + "/Parts/image"),
          },
        ],
      },
    ),
    (
      memory_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo DIMM board",
            "PartNumber": "DEMO-DIMM-FRU",
            "BinaryDataURI": Json::string(memory + "/dimm0" + "/Parts/image"),
          },
        ],
      },
    ),
    (
      drive_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo drive FRU",
            "PartNumber": "DEMO-DISK-FRU",
            "BinaryDataURI": Json::string(disk + "0" + "/Parts/image"),
          },
        ],
      },
    ),
    (
      controller_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo cache board",
            "PartNumber": "DEMO-CACHE-FRU",
            "BinaryDataURI": Json::string(controller + "/Parts/image"),
          },
        ],
      },
    ),
    (
      cpu_environment,
      {
        "TemperatureCelsius": { "Reading": 57.25 },
        "PowerWatts": { "Reading": 123.25 },
      },
    ),
    (
      memory_environment,
      {
        "TemperatureCelsius": { "Reading": 46.5 },
        "PowerWatts": { "Reading": 5.25 },
      },
    ),
    (
      drive_environment,
      {
        "TemperatureCelsius": { "Reading": 33.625 },
        "PowerWatts": { "Reading": 8.125 },
      },
    ),
    (
      controller_environment,
      {
        "TemperatureCelsius": { "Reading": 48 },
        "PowerWatts": { "Reading": 11.5 },
      },
    ),
    (
      "/redfish/v1/",
      {
        "Systems": link(systems),
        "Chassis": link(chassis),
        "Managers": link(managers),
        "Links": { "ManagerProvidingService": link(manager) },
        "Facilities": link(facilities),
        "ThermalEquipment": link(equipment),
        "PowerEquipment": link(power_equipment),
        "JobService": link(job_service),
        "EventService": link(event_service),
        "TelemetryService": link(telemetry),
        "Registries": link(registries),
        "Storage": link(root_storage),
        "StorageServices": link(storage_services),
        "StorageSystems": link(storage_systems),
      },
    ),
    (facilities, {"Members":[link(facilities + "/B"),link(facilities + "/unavailable")],"Members@odata.nextLink":Json::string(facility_page)}),
    (facility_page, collection([facilities + "/A"])),
    (facilities + "/B", {"Id":"B","Name":"Demo building","FacilityType":"Building","Status":{"Health":"OK","HealthRollup":"Warning","State":"Enabled"},"Links":{"ContainsChassis":[link(rack)],"ContainsFacilities":[link(facilities + "/A")],"ManagedBy":[link(manager)],"CDUs":[link(cdus + "/B")],"CoolingLoops":[link(equipment_loops + "/B")],"ImmersionUnits":[link(immersion + "/0")],"RackPDUs":[link(rack_pdus + "/A")],"FloorPDUs":[link(floor_pdus + "/B")],"ElectricalBuses":[link(power_buses + "/B")],"PowerShelves":[link(power_shelves + "/A")],"Switchgear":[link(power_switchgear + "/B")],"TransferSwitches":[link(power_transfers + "/B")]},"PowerDomains":link(facility_domains),"EnvironmentMetrics":link(facility_reading),"AmbientMetrics":{"@odata.id":Json::string(outdoor_reading),"Id":"outdoors","TemperatureCelsius":{"Reading":0,"DataSourceUri":Json::string(facilities + "/B/Sensors/unrequested-outdoor-sensor")},"HumidityPercent":{"Reading":null}}}),
    (facility_reading, {"Id":"facility","TemperatureCelsius":{"Reading":25.75},"HumidityPercent":{"Reading":40.5}}),
    (facility_domains, collection([facility_domains + "/B", facility_domains + "/A"])),
    (facility_domains + "/B", {"Id":"B","Name":"Demo primary domain","Status":{"Health":"OK","HealthRollup":"Warning","State":"Enabled"},"Links":{"RackPDUs":[link(rack_pdus + "/B")],"FloorPDUs":[link(floor_pdus + "/B")],"ElectricalBuses":[link(power_buses + "/B")],"PowerShelves":[link(power_shelves + "/B")],"Switchgear":[link(power_switchgear + "/B")],"TransferSwitches":[link(power_transfers + "/B")]}}),
    (facility_domains + "/A", {"Id":"A","Name":"Demo secondary domain","Status":{"Health":null,"State":"VendorStandby"},"Links":{"ManagedBy":[link(manager)]}}),
    (facilities + "/A", {"Id":"A","Name":"Demo room","FacilityType":"Room","Status":{"Health":null},"Links":{"ContainedByFacility":link(facilities + "/B")}}),
    (managers, {"Members":[link(manager),link(managers + "/unavailable")],"Members@odata.nextLink":Json::string(manager_page)}),
    (manager_page, collection([managed_peer, managing_peer])),
    (managed_peer, { "Id": "managed-peer", "ManagerType": "EnclosureManager" }),
    (managing_peer, { "Id": "managing-peer", "ManagerType": "ManagementController" }),
    (
      manager,
      {
        "Id": "demo",
        "ManagerType": "BMC",
        "FirmwareVersion": "vendor-man-01",
        "Status": { "Health": "OK" },
        "ManagerDiagnosticData": link(manager_diagnostics),
        "Links": {
          "ManagerForServers": [link(system)],
          "ManagerForManagers": [link(managed_peer)],
          "ManagedBy": [link(managing_peer)],
          "ManagerForChassis": [link(rack), link(shared)],
          "ManagerInChassis": link(shared),
          "ActiveSoftwareImage": link(manager_active),
          "SoftwareImages": [link(manager_applicable)],
        },
      },
    ),
    (manager_active, {"Id":"manager-current","Version":"07.009","Updateable":false,"ImageURI":"https://example.invalid/unreported-manager-firmware-payload"}),
    (manager_applicable, {"Id":"manager-available","Version":"08.0","Updateable":true}),
    (
      manager_diagnostics,
      {
        "ServiceRootUptimeSeconds":3600.25,"FreeStorageSpaceKiB":524288,
        "BootTimeStatistics":{"FirmwareTimeSeconds":2.25,"InitrdTimeSeconds":null,"KernelTimeSeconds":0,"LoaderTimeSeconds":1.5},
        "MemoryStatistics":{
          "TotalBytes":1073741824,"AvailableBytes":335544320,"FreeBytes":134217728,
          "UsedBytes":671088640,"SharedBytes":null,"BuffersAndCacheBytes":268435456,
        },
        "MemoryECCStatistics":{"CorrectableECCErrorCount":3,"UncorrectableECCErrorCount":0},
        "ProcessorStatistics":{"KernelPercent":0,"UserPercent":12.5},
        "I2CBuses":[
          {"I2CBusName":"shared-label","BusErrorCount":0,"NACKCount":null,"TotalTransactionCount":18},
          {"I2CBusName":"shared-label","NACKCount":3,"TotalTransactionCount":9},
        ],
        "TopProcesses":[{"CommandLine":"synthetic-private-process-details"}],
      },
    ),
    (
      storage_services,
      {
        "Members": [link(storage_services + "/B"), link(storage_services + "/unavailable")],
        "Members@odata.nextLink": Json::string(storage_services + "?$skiptoken=second"),
      },
    ),
    (storage_services + "?$skiptoken=second", collection([storage_services + "/A"])),
    (
      storage_services + "/B",
      {
        "Id":"B", "Status": { "Health":"OK", "HealthRollup":"Warning" },
        "Drives": link(service_media),
        "StoragePools": link(service_pools),
        "Volumes": link(service_exports),
        "Metrics": link(service_metrics),
        "ClassesOfService": link(service_classes),
        "SpareResourceSets": [link(service_spares)],
        "FileSystems": link(service_file_systems),
        "DefaultClassOfService": {
          "@odata.id": Json::string(service_classes + "/current"),
          "Id": "current",
          "ClassOfServiceVersion": "01.02.000",
        },
      },
    ),
    (storage_services + "/A", { "Id":"A", "Status":{"Health":"Warning"}, "StoragePools":null }),
    (service_classes, collection([service_classes + "/other", service_classes + "/current"])),
    (service_spares, { "Id": "present", "OnLine": true, "ResourceType": "Drive", "TimeToProvision": "PT00H02M" }),
    (service_file_systems, collection([service_file_systems + "/demofs"])),
    (
      fs_metrics,
      {
        "CompressionSavingsBytes": 0,
        "DeduplicationSavingsBytes": Json::number(9007199254740993L.to_double(), repr="9007199254740993"),
        "ThinProvisioningSavingsBytes": null,
        "IOStatistics": { "ReadIORequests": 0, "WriteIOKiBytes": 33, "WriteIORequestTime": "PT0.003S" },
      },
    ),
    (
      service_file_systems + "/demofs",
      {
        "Id": "demofs",
        "BlockSizeBytes": 4096,
        "ClusterSizeBytes": 65536,
        "MaxFileNameLengthBytes": 255,
        "CasePreserved": true,
        "CaseSensitive": false,
        "AccessCapabilities": ["Read", null, "Append"],
        "CharacterCodeSet": ["UTF_8", "Unicode", null],
        "Capacity": {
          "Data": {
            "AllocatedBytes": Json::number(9007199254740993L.to_double(), repr="9007199254740993"),
            "ConsumedBytes": 0,
          },
        },
        "RemainingCapacity": {
          "Data": { "AllocatedBytes": Json::number(9007199254740993L.to_double(), repr="9007199254740993") },
        },
        "RemainingCapacityPercent": 100,
        "LowSpaceWarningThresholdPercents": [15, null, 5],
        "CapacitySources@odata.count": 3,
        "CapacitySources": [
          {
            "ProvidedCapacity": {
              "Data": { "AllocatedBytes": Json::number(9007199254740993L.to_double(), repr="9007199254740993"), "ConsumedBytes": 0 },
              "Metadata": null,
            },
            "ProvidingPools": link(service_file_systems + "/unrequested-provider-pools"),
          },
          {
            "ProvidedCapacity": { "Snapshot": { "AllocatedBytes": 8192 } },
            "ProvidingVolumes": link(service_file_systems + "/unrequested-provider-volumes"),
          },
        ],
        "ReplicationEnabled": false,
        "ReplicaTargets@odata.count": 2,
        "ReplicaTargets": [
          link(service_file_systems + "/unrequested-replica"),
          link("https://replica.example.invalid/redfish/v1/StorageServices/target/FileSystems/demofs"),
        ],
        "Links": { "ClassOfService": link(service_file_systems + "/Policies/assigned") },
        "ExportedShares": link(service_file_systems + "/unreported-file-share-location"),
        "Metrics": link(fs_metrics),
      },
    ),
    (
      service_file_systems + "/Policies/assigned",
      {
        "Id": "assigned",
        "ClassOfServiceVersion": "00.07.02",
        "DataProtectionLinesOfService": [link(service_file_systems + "/unused-file-class-protection-detail")],
      },
    ),
    (service_classes + "/other", { "Id": "other", "ClassOfServiceVersion": "09.0.0" }),
    (service_classes + "/current", { "Id": "current", "ClassOfServiceVersion": "01.02.000" }),
    (
      service_metrics,
      {
        "CompressionSavingsBytes":0, "DeduplicationSavingsBytes":32768,
        "ThinProvisioningSavingsBytes":null,
        "IOStatistics":{"ReadIOKiBytes":3072,"WriteIORequests":16,"NonIORequests":null,"WriteIORequestTime":"PT3.25S"},
      },
    ),
    (
      service_media,
      {
        "Members": [link(service_media + "/disk0"), link(service_media + "/unavailable")],
        "Members@odata.nextLink": Json::string(service_media + "?$skiptoken=second"),
      },
    ),
    (service_media + "?$skiptoken=second", collection([service_media + "/disk1"])),
    (
      service_media + "/disk0",
      {
        "Id": "disk0", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096,
        "Protocol": "NVMe", "MediaType": "SSD",
        "EncryptionAbility": "SelfEncryptingDrive", "EncryptionStatus": "Unlocked",
      },
    ),
    (service_media + "/disk1", {"Id":"disk1", "CapacityBytes":null}),
    (service_exports, collection([service_exports + "/disk0"])),
    (
      service_exports + "/disk0",
      {
        "Id": "disk0", "CapacityBytes": 536870912, "RAIDType": "RAID1", "VolumeType": "Mirrored",
        "Encrypted": true,
        "EncryptionTypes": ["NativeDriveEncryption"],
        "Capacity": {
          "Data": { "AllocatedBytes": 536870912, "ConsumedBytes": 268435456 },
          "Metadata": null,
          "Snapshot": { "AllocatedBytes": 0 },
          "IsThinProvisioned": false,
        },
        "RemainingCapacityPercent": 50,
        "LowSpaceWarningThresholdPercents": [10, 5, 0],
        "NVMeNamespaceProperties": {
          "NamespaceId": "0x0000000A",
          "NamespaceType": "Block",
          "LBAFormat": { "LBADataSizeBytes": 4096, "LBAMetadataSizeBytes": 0 },
          "LBAFormats": [{ "LBADataSizeBytes": 512, "LBAMetadataSizeBytes": 8 }],
          "FormattedLBASize": "0x03",
          "NumberLBAFormats": 4,
          "LBAFormatsSupported": ["LBAFormat3", null, "LBAFormat0"],
          "NamespaceFeatures": {
            "SupportsAtomicTransactionSize": true,
            "SupportsDeallocatedOrUnwrittenLBError": false,
            "SupportsIOPerformanceHints": null,
            "SupportsNGUIDReuse": false,
            "SupportsThinProvisioning": true,
          },
          "NVMeVersion": "2.0c",
          "IsShareable": false,
        },
        "BlockSizeBytes": 4096,
        "MaxBlockSizeBytes": 8192,
        "OptimumIOSizeBytes": 32768,
        "ReadCachePolicy": "ReadAhead",
        "WriteCachePolicy": "WriteThrough",
        "WriteCacheState": null,
        "WriteHoleProtectionPolicy": "Off",
        "CapacitySources@odata.count": 1,
        "ReplicationEnabled": true,
        "ReplicaTargets@odata.count": 1,
        "ReplicaTargets": [link(service_exports + "/unrequested-replica")],
        "RemoteReplicaTargets": ["https://replica.example.invalid/redfish/v1/StorageServices/target/Volumes/disk0", null],
        "CapacitySources": [
          {
            "ProvidedCapacity": { "Data": { "AllocatedBytes": 536870912 } },
            "ProvidingPools": link(service_pools + "/unrequested-volume-source-pools"),
          },
        ],
        "Links": {
          "Drives": [link(service_media + "/disk0")],
          "ProvidingStoragePool": link(service_pools + "/B"),
          "ClassOfService": link(service_exports + "/Policy/assigned"),
        },
      },
    ),
    (
      service_pools,
      {
        "Members": [link(service_pools + "/B"), link(service_pools + "/unavailable")],
        "Members@odata.nextLink": Json::string(service_pools + "?$skiptoken=second"),
      },
    ),
    (
      service_exports + "/Policy/assigned",
      {
        "Id": "assigned",
        "ClassOfServiceVersion": "00.08.03",
        "DataSecurityLinesOfService": [link(service_exports + "/unrequested-volume-class-detail")],
      },
    ),
    (service_pools + "?$skiptoken=second", collection([service_pools + "/A"])),
    (
      service_pools + "/B",
      {
        "Id":"B", "Status":{"Health":"Warning"}, "AllocatedVolumes":link(pool_volumes),
        "Metrics":link(pool_metrics),
        "RemainingCapacityPercent": 50,
        "LowSpaceWarningThresholdPercents": [20, 10],
        "ReplicationEnabled": true,
        "RecoverableCapacitySourceCount": 0,
        "CapacitySources@odata.count": 1,
        "CapacitySources": [
          {
            "ProvidedCapacity": { "Data": { "AllocatedBytes": 1073741824, "ConsumedBytes": 536870912 } },
            "ProvidingDrives": link(service_pools + "/unrequested-provider-media"),
          },
        ],
        "Capacity": {
          "Data": {"AllocatedBytes":1073741824, "ConsumedBytes":536870912, "GuaranteedBytes":0, "ProvisionedBytes":null},
          "Metadata": {"ConsumedBytes":32}, "Snapshot":null, "IsThinProvisioned":false,
        },
      },
    ),
    (service_pools + "/A", {"Id":"A", "Capacity":null, "RemainingCapacityPercent":null, "AllocatedVolumes":null}),
    (
      pool_metrics,
      {
        "Id":"pool-live", "CorrectableIOReadErrorCount":3, "CorrectableIOWriteErrorCount":0,
        "UncorrectableIOReadErrorCount":null, "CompressionSavingsBytes":1024,
        "DeduplicationSavingsBytes":64, "ThinProvisioningSavingsBytes":0,
        "IOStatistics":{
          "ReadIORequests":8, "WriteIORequests":0, "NonIORequests":null,
          "ReadHitIORequests":2, "WriteHitIORequests":0, "ReadIOKiBytes":1024, "WriteIOKiBytes":0,
          "ReadIORequestTime":"PT1H3.125S", "WriteIORequestTime":"PT0S",
        },
      },
    ),
    (
      pool_volumes,
      {
        "Members": [link(service_exports + "/disk0"), link(pool_volumes + "/unavailable")],
        "Members@odata.nextLink": Json::string(pool_volumes + "?cursor=second"),
      },
    ),
    (pool_volumes + "?cursor=second", collection([pool_volumes + "/disk1"])),
    (pool_volumes + "/disk1", {"Id":"disk1", "CapacityBytes":null, "VolumeType":"VendorLayout"}),
    (
      registries,
      {
        "Members": [link(registries + "/Base"), link(registries + "/unavailable")],
        "Members@odata.nextLink": Json::string(registries + "?$skiptoken=second"),
      },
    ),
    (registries + "?$skiptoken=second", collection([registries + "/DemoOps"])),
    (
      registries + "/Base",
      {
        "Id": "Base", "Registry": "Base.1.20", "Languages": ["en-US", "zh-Hans"],
        "Location": [
          { "Language": "en-US", "Uri": "/redfish/v1/RegistryFiles/Base.en.json", "PublicationUri": "https://registry.example.invalid/public/Base.en.json" },
          { "Language": "zh-Hans", "ArchiveUri": "/redfish/v1/RegistryFiles/Base-locales.zip", "ArchiveFile": "Base.zh-Hans.json" },
        ],
      },
    ),
    (
      registries + "/DemoOps",
      { "Id": "DemoOps", "Registry": "Acme.Operations.2.3", "Languages": [], "Location": null },
    ),
    (
      job_service,
      {
        "Id": "job", "DateTime": "2026-01-06T10:01:02+08:00",
        "ServiceEnabled": false, "ValidationPolicy": "Manual",
        "Status": { "State": "Disabled", "Health": "Warning" },
        "Jobs": link(jobs),
      },
    ),
    (
      jobs,
      {
        "Members": [link(jobs + "/B"), link(jobs + "/unavailable")],
        "Members@odata.nextLink": Json::string(jobs + "?$skiptoken=second"),
      },
    ),
    (jobs + "?$skiptoken=second", collection([jobs + "/A", jobs + "/C"])),
    (
      jobs + "/B",
      {
        "Id": "B", "JobState": "Running", "JobStatus": "Warning", "PercentComplete": 0,
        "StartTime": "2026-01-06T10:00:00Z", "JobType": "DocumentBased",
        "Parameters": { "example": "synthetic-parameter-not-for-output" },
        "Messages": [{ "Message": "synthetic-message-not-for-output", "Severity": "Warning" }],
      },
    ),
    (
      jobs + "/A",
      {
        "Id": "A", "JobState": "Completed", "JobStatus": "OK", "PercentComplete": null,
        "StartTime": "2026-01-06T09:00:00Z", "EndTime": "2026-01-06T09:05:00Z",
        "JobType": "UserSpecified",
        "Payload": { "HttpHeaders": ["X-Demo: synthetic-header-not-for-output"], "JsonBody": "synthetic-payload-not-for-output" },
      },
    ),
    (jobs + "/C", { "Id": "C", "JobState": "VendorWaiting", "JobStatus": null }),
    (
      event_service,
      {
        "Id": "event", "ServiceEnabled": false,
        "DeliveryRetryAttempts": 0, "DeliveryRetryIntervalSeconds": 15,
        "EventFormatTypes": ["Event", null, "MetricReport"],
        "RegistryPrefixes": ["Base", "DemoOps"], "ResourceTypes": ["Chassis", "Sensor"],
        "ServerSentEventUri": Json::string(event_service + "/Events"),
        "Status": { "State": "Disabled", "Health": "Warning" },
      },
    ),
    (
      telemetry,
      {
        "Id": "telemetry",
        "ServiceEnabled": false,
        "MinCollectionInterval": "PT5.25S",
        "MaxReports": 8,
        "Status": { "State": "Disabled", "Health": "Warning" },
        "MetricReports": link(reports),
        "MetricReportDefinitions": link(report_defs),
        "MetricDefinitions": link(metric_defs),
      },
    ),
    (
      reports,
      {
        "Members": [{
          "@odata.id": Json::string(reports + "/B"),
          "Id": "B",
          "Timestamp": "2026-01-06T10:00:00Z",
          "MetricReportDefinition": link(report_defs + "/d1"),
          "MetricValues": [
            {"MetricId":"counter", "MetricProperty": Json::string(rack + "/Sensors/flow#/Reading"), "MetricValue":"9007199254740993", "Timestamp":"2026-01-06T09:02:00Z"},
            {"MetricId":"counter", "MetricProperty": Json::string(rack + "/Sensors/flow#/Reading"), "MetricValue":"9007199254740992", "Timestamp":"2026-01-06T09:00:00Z"},
            {"MetricId":"null-text", "MetricValue":"null", "Timestamp":"2026-01-06T09:01:00Z"},
            {"MetricId":"json-null", "MetricValue":null, "Timestamp":null},
            {"MetricId":"not-reported"},
            {"MetricId":"reported-id", "MetricValue":"21.5", "MetricProperty": Json::string(rack + "/Sensors/flow#/Reading"), "MetricDefinition":link(telemetry + "/MetricCatalog/legacy/source")},
          ],
        }, link(reports + "/unclassified")],
        "Members@odata.nextLink": Json::string(reports + "?$skiptoken=second"),
      },
    ),
    (
      reports + "?$skiptoken=second",
      {
        "Members": [{ "@odata.id": Json::string(reports + "/A"), "Id": "A", "Timestamp": null, "MetricValues": [] }],
      },
    ),
    (
      report_defs,
      {
        "Members": [link(report_defs + "/d1"), link(report_defs + "/unavailable")],
        "Members@odata.nextLink": Json::string(report_defs + "?$skiptoken=second"),
      },
    ),
    (report_defs + "?$skiptoken=second", collection([report_defs + "/request"])),
    (
      report_defs + "/d1",
      {
        "Id": "d1", "MetricReportDefinitionType": "Periodic", "MetricReportDefinitionEnabled": false,
        "Schedule": { "RecurrenceInterval": "PT5.25S", "MaxOccurrences": 0 },
        "ReportUpdates": "AppendStopsWhenFull", "ReportTimespan": "PT10M",
        "MetricReport": link(reports + "/B"), "Status": { "Health": "OK" },
      },
    ),
    (
      report_defs + "/request",
      {
        "Id": "request", "MetricReportDefinitionType": "OnRequest", "MetricReportDefinitionEnabled": null,
        "Schedule": null, "MetricReport": link(reports + "/unclassified"),
      },
    ),
    (
      metric_defs,
      {
        "Members": [link(metric_defs + "/temperature"), link(metric_defs + "/unavailable")],
        "Members@odata.nextLink": Json::string(metric_defs + "?$skiptoken=second"),
      },
    ),
    (metric_defs + "?$skiptoken=second", collection([metric_defs + "/state"])),
    (
      metric_defs + "/temperature",
      {
        "Id": "temperature", "MetricType": "Gauge", "MetricDataType": "Decimal",
        "Units": "Cel", "Implementation": "Calculated", "IsLinear": false, "Precision": 0,
        "PhysicalContext": "Intake", "SensingInterval": "PT0.5S",
        "CalculationAlgorithm": "Average",
        "CalculationParameters": [{ "SourceMetric": "/redfish/v1/Chassis/{Rack}/Sensors/inlet#/Reading" }],
      },
    ),
    (
      metric_defs + "/state",
      {
        "Id": "state", "MetricType": "Discrete", "MetricDataType": "Enumeration",
        "Implementation": "VendorMeter", "Precision": null, "Units": null,
      },
    ),
    (
      power_equipment,
      {
        "Id": "site", "Status": { "Health": "OK", "HealthRollup": "Warning" },
        "RackPDUs": link(rack_pdus),
        "PowerShelves": link(power_shelves),
        "FloorPDUs": link(floor_pdus),
        "ElectricalBuses": link(power_buses),
        "Switchgear": link(power_switchgear),
        "TransferSwitches": link(power_transfers),
      },
    ),
    (
      rack_pdus,
      {
        "Members": [link(rack_pdus + "/B"), link(rack_pdus + "/unavailable")],
        "Members@odata.nextLink": Json::string(rack_pdus + "?$skiptoken=second"),
      },
    ),
    (rack_pdus + "?$skiptoken=second", collection([rack_pdus + "/A"])),
    (floor_pdus, collection([floor_pdus + "/B"])),
    (
      rack_pdus + "/B",
      {
        "Id": "B", "EquipmentType": "RackPDU", "Manufacturer": "Demo Power", "Model": "Rack-6", "FirmwareVersion": "1.1",
        "PowerCapacityVA": 6000, "Status": {"Health":"Warning"},
        "Metrics": link(rack_pdu_metrics),
        "Mains": link(rack_mains),
        "MainsRedundancy": {"GroupName":"Input pair", "RedundancyGroup":[link(rack_mains + "/A"), link(rack_mains + "/B")], "Status":{"Health":"Warning"}},
        "PowerDistributionRedundancy": [{"GroupName":"Backup unit", "RedundancyGroup":[link(rack_pdus + "/B"), link(rack_pdus + "/A")], "Status":{"Health":"OK"}}],
        "Branches": link(rack_branches),
        "Outlets": link(rack_outlets),
        "OutletGroups": link(rack_outlet_groups),
      },
    ),
    (
      rack_pdu_metrics,
      {
        "Id": "live",
        "PowerWatts": { "Reading": 5400, "ApparentVA": 5800 },
        "EnergykWh": { "Reading": 1, "LifetimeReading": 13 },
        "PowerLoadPercent": { "Reading": 82.5 },
        "TemperatureCelsius": { "Reading": 31.2 },
      },
    ),
    (
      rack_mains,
      {
        "Members": [link(rack_mains + "/B"), link(rack_mains + "/unavailable")],
        "Members@odata.nextLink": Json::string(rack_mains + "?$skiptoken=second"),
      },
    ),
    (rack_mains + "?$skiptoken=second", collection([rack_mains + "/A"])),
    (rack_branches, collection([rack_branches + "/B"])),
    (
      rack_mains + "/B",
      {
        "Id":"B", "CircuitType":"Mains", "NominalVoltage":"AC200To240V", "NominalFrequencyHz":50,
        "RatedCurrentAmps":16.25, "Status":{"Health":"Warning"},
        "Voltage": { "Reading":209.5 }, "CurrentAmps": { "Reading":3.25 },
        "FrequencyHz": { "Reading":49.8 }, "PowerWatts": { "Reading":640 },
        "PowerLoadPercent": { "Reading":null }, "EnergykWh": { "Reading":1.25 },
      },
    ),
    (rack_mains + "/A", { "Id": "A", "RatedCurrentAmps": null }),
    (
      rack_branches + "/B",
      {
        "Id":"B", "CircuitType":"Branch", "NominalVoltage":"AC230V", "RatedCurrentAmps":0,
        "Links": { "Outlets": [link(rack_outlets + "/B"), link(rack_outlets + "/outside")] },
      },
    ),
    (
      rack_outlets,
      {
        "Members": [link(rack_outlets + "/B"), link(rack_outlets + "/unavailable")],
        "Members@odata.nextLink": Json::string(rack_outlets + "?$skiptoken=second"),
      },
    ),
    (rack_outlets + "?$skiptoken=second", collection([rack_outlets + "/A"])),
    (
      rack_outlets + "/B",
      {
        "Id":"B", "OutletType":"IEC_60320_C13", "VoltageType":"AC", "NominalVoltage":"AC230V",
        "PhaseWiringType":"OnePhase3Wire", "RatedCurrentAmps":9.5, "Status":{"Health":"Warning"},
        "Links": { "BranchCircuit": link(rack_branches + "/B") },
        "Voltage": { "Reading":227.5 }, "CurrentAmps": { "Reading":0 },
        "FrequencyHz": { "Reading":49.95 }, "PowerWatts": { "Reading":0 },
        "PowerLoadPercent": { "Reading":null }, "EnergykWh": { "Reading":2.25 },
      },
    ),
    (rack_outlets + "/A", { "Id":"A", "OutletType":"VendorReceptacle", "RatedCurrentAmps":null }),
    (
      rack_outlet_groups,
      {
        "Members": [link(rack_outlet_groups + "/B"), link(rack_outlet_groups + "/unavailable")],
        "Members@odata.nextLink": Json::string(rack_outlet_groups + "?$skiptoken=second"),
      },
    ),
    (rack_outlet_groups + "?$skiptoken=second", collection([rack_outlet_groups + "/A"])),
    (
      rack_outlet_groups + "/B",
      {
        "Id": "B", "OutletGroupType": "HardwareDefined", "Status": {"Health":"Warning"},
        "Links": {"Outlets": [link(rack_outlets + "/B"), link(rack_outlets + "/A")],
          "OutletGroups": [link(rack_outlet_groups + "/outside")]},
      },
    ),
    (rack_outlet_groups + "/A", { "Id": "A", "OutletGroupType": "UserDefined", "Links": {"Outlets": [], "OutletGroups":null} }),
    (rack_pdus + "/A", { "Id": "A", "PowerCapacityVA": null }),
    (
      floor_pdus + "/B",
      { "Id": "B", "EquipmentType": "FloorPDU", "PowerCapacityVA": 0,
        "Feeders": link(floor_feeders), "Subfeeds": link(floor_subfeeds) },
    ),
    (
      floor_feeders,
      {
        "Members": [link(floor_feeders + "/B"), link(floor_feeders + "/unavailable")],
        "Members@odata.nextLink": Json::string(floor_feeders + "?$skiptoken=second"),
      },
    ),
    (floor_feeders + "?$skiptoken=second", collection([floor_feeders + "/A"])),
    (floor_subfeeds, collection([floor_subfeeds + "/B"])),
    (floor_feeders + "/B", { "Id":"B", "CircuitType":"Feeder", "NominalVoltage":"AC400V", "RatedCurrentAmps":63, "Status":{"Health":"OK"} }),
    (floor_feeders + "/A", { "Id":"A", "RatedCurrentAmps":null }),
    (floor_subfeeds + "/B", { "Id":"B", "CircuitType":"Subfeed", "NominalVoltage":"AC230V", "RatedCurrentAmps":0 }),
    (
      power_shelves,
      {
        "Members": [link(power_shelves + "/B"), link(power_shelves + "/unavailable")],
        "Members@odata.nextLink": Json::string(power_shelves + "?$skiptoken=second"),
      },
    ),
    (power_shelves + "?$skiptoken=second", collection([power_shelves + "/A"])),
    (power_shelves + "/B", { "Id": "B", "EquipmentType": "PowerShelf", "PowerCapacityVA": 12000 }),
    (power_shelves + "/A", { "Id": "A", "PowerCapacityVA": null }),
    (power_buses, collection([power_buses + "/B"])),
    (power_buses + "/B", { "Id": "B", "EquipmentType": "Bus", "PowerCapacityVA": 0 }),
    (power_switchgear, collection([power_switchgear + "/B"])),
    (power_switchgear + "/B", { "Id": "B", "EquipmentType": "Switchgear" }),
    (power_transfers, collection([power_transfers + "/B"])),
    (power_transfers + "/B", { "Id": "B", "EquipmentType": "AutomaticTransferSwitch" }),
    (
      equipment,
      {
        "Id": "plant",
        "Status": { "Health": "OK", "HealthRollup": "Warning" },
        "CoolingLoops": link(equipment_loops),
        "CDUs": link(cdus),
        "HeatExchangers": link(exchangers),
        "ImmersionUnits": link(immersion),
        "RPUs": link(rpus),
        "CoolingLoopRedundancy": [
          {
            "GroupName": "Liquid Loop A",
            "Status": { "Health": "Warning" },
            "RedundancyGroup": [
              link(equipment_loops + "/B"),
              link(equipment_loops + "/unavailable"),
              link(equipment_loops + "/A"),
            ],
          },
        ],
      },
    ),
    (
      equipment_loops,
      {
        "Members": [
          link(equipment_loops + "/B"),
          link(equipment_loops + "/unavailable"),
        ],
        "Members@odata.nextLink": Json::string(
          equipment_loops + "?$skiptoken=next",
        ),
      },
    ),
    (equipment_loops + "?$skiptoken=next", collection([equipment_loops + "/A"])),
    (
      equipment_loops + "/B",
      {
        "Id": "B",
        "CoolingLoopType": "TCS",
        "Links": { "Chassis": link(bay), "Facility": link(facilities + "/B"), "ManagedBy": [link(manager)] },
        "SupplyEquipmentNames": ["Demo CDU 2", null, "", "Demo CDU 1"],
        "ConsumingEquipmentNames": ["Demo chassis B", "Demo chassis A"],
        "CoolantLevelPercent": { "Reading": 89.5 },
        "CoolantLevelStatus": "OK",
        "CoolantQuality": "Warning",
        "RatedFlowLitersPerMinute": 12.5,
        "RatedPressurekPa": 100,
        "PrimaryCoolantConnectors": link(primary_ports),
        "SecondaryCoolantConnectors": link(secondary_ports),
        "CoolingManagerURI": "https://cooling-manager.example.invalid",
        "Status": { "Health": "OK" },
      },
    ),
    (
      equipment_loops + "/A",
      {
        "Id": "A",
        "CoolingLoopType": "RowTCS",
        "CoolantLevelPercent": null,
        "RatedFlowLitersPerMinute": 0,
        "Status": { "Health": "Warning" },
      },
    ),
    (
      primary_ports,
      {
        "Members": [link(primary_ports + "/0"), link(primary_ports + "/unavailable")],
        "Members@odata.nextLink": Json::string(primary_ports + "?$skiptoken=second"),
      },
    ),
    (primary_ports + "?$skiptoken=second", collection([primary_ports + "/1"])),
    (secondary_ports, collection([secondary_ports + "/0"])),
    (
      primary_ports + "/0",
      {
        "Id": "0",
        "FlowLitersPerMinute": { "Reading": 7.25 },
        "HeatRemovedkW": { "Reading": 1.5 },
        "Status": { "Health": "OK" },
      },
    ),
    (primary_ports + "/1", { "Id": "1", "FlowLitersPerMinute": null }),
    (
      secondary_ports + "/0",
      {
        "Id": "0",
        "FlowLitersPerMinute": { "Reading": 0 },
        "HeatRemovedkW": null,
        "Status": { "Health": "Warning" },
      },
    ),
    (
      cdus,
      {
        "Members": [link(cdus + "/B"), link(cdus + "/unavailable")],
        "Members@odata.nextLink": Json::string(cdus + "?$skiptoken=second"),
      },
    ),
    (cdus + "?$skiptoken=second", collection([cdus + "/A"])),
    (exchangers, collection([exchangers + "/B"])),
    (immersion, collection([immersion + "/0"])),
    (rpus, collection([rpus + "/0"])),
    (
      cdus + "/B",
      {
        "Id": "B",
        "EquipmentType": "CDU",
        "Manufacturer": "Demo Cooling",
        "Model": "CDU-2",
        "FirmwareVersion": "1.4.0",
        "CoolingCapacityWatts": 24000,
        "RatedThermalLossToAirWatts": 125,
        "Assembly": link(cdus + "/B/Parts/catalog"),
        "EnvironmentMetrics": {
          "@odata.id": Json::string(cdus + "/B/Telemetry/live"),
          "Id": "live",
          "TemperatureCelsius": { "Reading": 21.5 },
          "PowerWatts": { "Reading": 0 },
        },
        "LeakDetection": link(cdus + "/B/Telemetry/spill"),
        "Filters": link(unit_filters),
        "Pumps": link(unit_pumps),
        "PrimaryCoolantConnectors": link(unit_supply),
        "SecondaryCoolantConnectors": link(unit_return),
        "Reservoirs": link(unit_reservoirs),
        "Links": {
          "Chassis": [link(shared), link(chassis + "/outside")],
          "Facility": link(facilities + "/B"),
          "ManagedBy": [link(manager)],
        },
        "CoolingUnitRedundancy": [{
          "GroupName": "Shared load",
          "RedundancyGroup": [link(cdus + "/B"), link(cdus + "/A")],
          "Status": { "Health": "Warning" },
        }],
        "CoolantConnectorRedundancy": [{
          "GroupName": "Liquid ports",
          "RedundancyGroup": [link(unit_return + "/0"), link(unit_supply + "/0")],
          "Status": { "Health": "OK" },
        }],
        "FilterRedundancy": [{"GroupName": "Strainers", "RedundancyGroup": [link(unit_filters + "/B")]}],
        "PumpRedundancy": [{"GroupName": "Pump bay", "RedundancyGroup": [link(unit_pumps + "/B")]}],
        "Status": { "Health": "OK" },
      },
    ),
    (
      cdus + "/B/Parts/catalog",
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [{"MemberId": "0", "Model": "Demo liquid module FRU"}],
      },
    ),
    (
      cdus + "/B/Telemetry/spill",
      {
        "Id": "spill",
        "LeakDetectorGroups": [{"GroupName": "Liquid module tray", "Status": {"Health": "Warning"}}],
        "Status": {"Health": "OK"},
      },
    ),
    (
      cdus + "/A",
      {
        "Id": "A",
        "CoolingCapacityWatts": 0,
        "RatedThermalLossToAirWatts": null,
      },
    ),
    (
      exchangers + "/B",
      {
        "Id": "B",
        "EquipmentType": "HeatExchanger",
        "CoolingCapacityWatts": 8000,
      },
    ),
    (immersion + "/0", { "Id": "0", "EquipmentType": "ImmersionUnit" }),
    (rpus + "/0", { "Id": "0", "Status": { "Health": "Warning" } }),
    (unit_filters, collection([unit_filters + "/B", unit_filters + "/unavailable"])),
    (unit_filters + "/B", { "Id": "B", "RatedServiceHours": 4000, "Status": { "Health": "OK" } }),
    (unit_pumps, collection([unit_pumps + "/B"])),
    (unit_pumps + "/B", { "Id": "B", "PumpSpeedPercent": { "Reading": 35 }, "Status": { "Health": "OK" } }),
    (unit_supply, collection([unit_supply + "/0"])),
    (
      unit_supply + "/0",
      {
        "Id": "0",
        "CoolingLoopName": "Operator label only",
        "CoolingManagerURI": "https://cooling-manager.example.invalid",
        "FlowLitersPerMinute": { "Reading": 7.25 },
        "Links": {
          "ConnectedChassis": [link(rack), link(chassis + "/outside")],
          "ConnectedCoolingLoop": link(equipment_loops + "/B"),
          "ConnectedCoolingUnit": link(cdus + "/A"),
        },
      },
    ),
    (unit_return, collection([unit_return + "/0"])),
    (unit_return + "/0", { "Id": "0", "FlowLitersPerMinute": { "Reading": 0 } }),
    (
      unit_reservoirs,
      {
        "Members": [link(unit_reservoirs + "/B"), link(unit_reservoirs + "/unavailable")],
        "Members@odata.nextLink": Json::string(unit_reservoirs + "?$skiptoken=second"),
      },
    ),
    (unit_reservoirs + "?$skiptoken=second", collection([unit_reservoirs + "/A"])),
    (
      unit_reservoirs + "/B",
      {
        "Id": "B", "ReservoirType": "Inline", "CapacityLiters": 47.25,
        "FluidLevelPercent": { "Reading": 36.5 }, "FluidLevelStatus": "Warning",
        "InternalPressurekPa": { "Reading": 0 },
        "Assembly": {
          "@odata.id": Json::string(unit_reservoirs + "/B/PartCatalog"),
          "Id": "catalog",
          "Assemblies@odata.count": 1,
          "Assemblies": [{ "MemberId": "0", "Model": "Demo vessel part" }],
        },
        "Filters": link(reservoir_filters),
        "Status": { "Health": "OK" },
      },
    ),
    (unit_reservoirs + "/A", { "Id": "A", "CapacityLiters": 0, "FluidLevelPercent": null }),
    (reservoir_filters, collection([reservoir_filters + "/B", reservoir_filters + "/unavailable"])),
    (reservoir_filters + "/B", { "Id": "B", "ServiceHours": 0, "DeltaLiquidPressurekPa": { "Reading": 0.25 } }),
    (
      root_storage,
      {
        "Members": [link(root_storage + "/B"), link(root_storage + "/unavailable")],
        "Members@odata.nextLink": Json::string(root_storage_page),
      },
    ),
    (root_storage_page, collection([root_storage + "/A"])),
    (
      root_storage + "/B",
      {
        "Id": "B", "Status": { "Health": "OK", "HealthRollup": "Warning" },
        "Volumes": link(root_luns), "Drives": [link(root_media + "/unrequested-array-drive")],
      },
    ),
    (root_storage + "/A", { "Id": "A", "Status": { "Health": "Warning", "HealthRollup": null } }),
    (root_luns, collection([root_luns + "/public"])),
    (
      root_luns + "/public",
      {
        "Id": "public", "RAIDType": "RAID5", "CapacityBytes": 3221225472,
        "Links": {
          "Drives": [link(root_media + "/B"), link(root_media + "/member-unavailable"), link(root_media + "/A")],
          "DedicatedSpareDrives": [link(root_media + "/S")],
        },
      },
    ),
    (root_media + "/B", { "Id": "B", "CapacityBytes": 2147483648, "BlockSizeBytes": 4096 }),
    (root_media + "/A", { "Id": "A", "CapacityBytes": 2147483648, "BlockSizeBytes": 4096 }),
    (root_media + "/S", { "Id": "S", "CapacityBytes": 2147483648, "BlockSizeBytes": 4096 }),
    (storage_systems, collection([storage_host])),
    (storage_host, { "Id": "host", "Model": "Demo storage host", "HostingRoles": ["StorageServer", "VendorStorage"], "Status": { "Health": "OK" } }),
    (systems, collection([systems + "/unavailable", system, peer])),
    (
      system,
      {
        "Id": "node",
        "Links": { "Chassis": [link(rack), link(shared)], "ManagedBy": [link(manager)] },
        "Processors": link(cpus),
        "Memory": link(memory),
        "PCIeDevices": [link(device), link(absent_device)],
        "Storage": link(storage),
      },
    ),
    (peer, { "Id": "peer", "Links": { "Chassis": [link(bay), link(shared)] } }),
    (
      cpus,
      {
        "Members": [link(cpus + "/cpu0"), link(cpus + "/cpu-unavailable")],
        "Members@odata.nextLink": Json::string(cpus + "?cursor=cpu-next"),
      },
    ),
    (cpus + "?cursor=cpu-next", collection([cpus + "/cpu2"])),
    (cpus + "/cpu2", { "Id": "cpu2", "ProcessorType": "CPU", "Model": "Demo CPU second page", "TotalCores": 8 }),
    (
      cpus + "/cpu0",
      {
        "Id": "cpu0",
        "ProcessorType": "CPU",
        "Model": "Demo CPU",
        "MaxSpeedMHz": 3300,
        "Metrics": link(cpu_metrics),
        "EnvironmentMetrics": link(cpu_environment),
        "Assembly": link(cpu_assembly),
        "TotalCores": 16,
      },
    ),
    (
      cpu_metrics,
      {
        "Id": "current",
        "OperatingSpeedMHz": 2850,
        "AverageFrequencyMHz": 2675.5,
        "ThrottlingCelsius": 6.5,
        "PowerLimitThrottleDuration": "PT2.5S",
        "ThermalLimitThrottleDuration": "PT0S",
        "CorrectableCoreErrorCount": 3,
        "UncorrectableCoreErrorCount": 0,
      },
    ),
    (
      memory,
      {
        "Members": [link(memory + "/dimm0"), link(memory + "/dimm-unavailable")],
        "Members@odata.nextLink": Json::string(memory + "?cursor=dimm-next"),
      },
    ),
    (memory + "?cursor=dimm-next", collection([memory + "/dimm2"])),
    (memory + "/dimm2", { "Id": "dimm2", "DeviceLocator": "B2", "CapacityMiB": 16384 }),
    (
      memory + "/dimm0",
      {
        "Id": "dimm0",
        "DeviceLocator": "A1",
        "CapacityMiB": 32768,
        "Metrics": link(memory_metrics),
        "EnvironmentMetrics": link(memory_environment),
        "Assembly": link(memory_assembly),
      },
    ),
    (
      memory_metrics,
      {
        "Id": "summary",
        "BandwidthPercent": 36.5,
        "OperatingSpeedMHz": 4800,
        "CurrentPeriod": {
          "CorrectableECCErrorCount": 3,
          "UncorrectableECCErrorCount": 0,
        },
        "LifeTime": {
          "CorrectableECCErrorCount": 21,
          "UncorrectableECCErrorCount": 1,
        },
      },
    ),
    (
      device,
      {
        "Id": "card",
        "Status":{"State":"Enabled"},
        "PCIeInterface":{"PCIeType":"Gen4","LanesInUse":8,"MaxLanes":16},
        "Slot":{
          "Location":{"PartLocation":{"ServiceLabel":"SLOT 1"}},"SlotType":"FullLength",
          "PCIeType":"Gen5","Lanes":16,"LaneSplitting":"Bifurcated","HotPluggable":false,
        },
        "PCIeFunctions": link(functions),
        "Assembly": link(pci_assembly),
        "EnvironmentMetrics": link(pcie_environment),
        "Links": {"ConnectedPCIePorts":[link(remote_pcie_port)]},
      },
    ),
    (
      pcie_environment,
      {
        "TemperatureCelsius":{"Reading":46.25,"DataSourceUri":Json::string(rack + "/Sensors/not-requested")},
        "PowerWatts":{"Reading":14.5},
      },
    ),
    (
      absent_device,
      {
        "Id":"empty-slot","Status":{"State":"Absent"},
        "Slot":{
          "Location":{"PartLocation":{"ServiceLabel":"SLOT 2"}},"SlotType":"LowProfile",
          "PCIeType":"Gen4","Lanes":8,"HotPluggable":null,
        },
      },
    ),
    (remote_pcie_port, {"Id":"0","LinkStatus":"LinkUp","CurrentSpeedGbps":32,"Metrics":link(remote_pcie_metrics)}),
    (
      remote_pcie_metrics,
      {
        "PCIeMetrics":{
          "OutboundReadTLPBytes":4096,"OutboundReadTLPCount":16,
          "OutboundWriteTLPBytes":1024,"OutboundWriteTLPCount":12,
          "OutboundCompletionTLPBytes":256,"OutboundCompletionTLPCount":7,
          "CompletionCreditExhaustionDrops":0,"NPCreditExhaustionDrops":null,"TagUnavailabilityDrops":1,
        },
        "PCIeErrors":{
          "CorrectableErrorCount":11,"NonFatalErrorCount":0,"FatalErrorCount":null,
          "BadDLLPCount":2,"BadTLPCount":1,"FlowControlTimeoutErrors":0,
          "L0ToRecoveryCount":1,"NAKReceivedCount":3,"NAKSentCount":2,"ReplayCount":9,"ReplayRolloverCount":0,
        },
      },
    ),
    (adapters, collection([nic])),
    (
      nic,
      {
        "Id":"nic", "Assembly":link(nic_assembly), "Metrics":link(nic_metrics),
        "NetworkDeviceFunctions":link(nic_functions),
        "Ports":link(nic_ports),
        "EnvironmentMetrics":link(nic_environment),
      },
    ),
    (nic_ports, collection([nic_port])),
    (
      nic_port,
      {
        "Id":"0","LinkStatus":"LinkUp","CurrentSpeedGbps":25,"Metrics":link(port_metrics),
        "EnvironmentMetrics":link(port_environment),
      },
    ),
    (
      nic_environment,
      {
        "TemperatureCelsius":{"Reading":49.75,"DataSourceUri":Json::string(rack + "/Sensors/not-requested")},
        "PowerWatts":{"Reading":8.5},
      },
    ),
    (
      port_environment,
      {
        "TemperatureCelsius":{"Reading":43.25,"DataSourceUri":Json::string(rack + "/Sensors/not-requested")},
        "PowerWatts":{"Reading":1.25},
      },
    ),
    (
      port_metrics,
      {
        "RXBytes":262144,"TXBytes":131072,"RXErrors":0,"TXErrors":null,
        "Networking":{
          "RXFrames":42,"TXFrames":31,"RXBroadcastFrames":4,"TXBroadcastFrames":1,
          "RXUnicastFrames":30,"TXUnicastFrames":20,"RXMulticastFrames":4,"TXMulticastFrames":5,
          "RXDiscards":2,"TXDiscards":null,"RXFCSErrors":0,
        },
        "Transceivers":[
          {
            "RXInputPowerMilliWatts":0.375,"TXOutputPowerMilliWatts":0.65,"TXBiasCurrentMilliAmps":7.25,
            "SupplyVoltage":3.31,"WavelengthNanometers":"01310.0",
            "ByLane":[
              {"LaneId":2,"RXInputPowerMilliWatts":0.125,"TXOutputPowerMilliWatts":0.25,"TXBiasCurrentMilliAmps":3.125},
              {"LaneId":0,"RXInputPowerMilliWatts":0,"TXOutputPowerMilliWatts":null},
            ],
          },
          {
            "RXInputPowerMilliWatts":null,"TXOutputPowerMilliWatts":0,"SupplyVoltage":3.28,
            "ByLane":[{"LaneId":0,"RXInputPowerMilliWatts":0.375}],
          },
        ],
      },
    ),
    (
      nic_functions,
      {
        "Members":[link(nic_functions + "/0"),link(nic_functions + "/unavailable")],
        "Members@odata.nextLink":Json::string(nic_functions + "?cursor=second"),
      },
    ),
    (nic_functions + "?cursor=second", collection([nic_functions + "/1"])),
    (
      nic_functions + "/0",
      {
        "Id":"0","NetDevFuncType":"Ethernet","NetDevFuncCapabilities":["Ethernet",null,"VendorTransport"],
        "DeviceEnabled":false,"VirtualFunctionsEnabled":true,"MaxVirtualFunctions":64,
        "Status":{"Health":"OK"},"Metrics":link(function_metrics),
        "Links":{"PhysicalNetworkPortAssignment":link(nic_port),"PCIeFunction":link(functions + "/0")},
      },
    ),
    (
      nic_functions + "/1",
      {
        "Id":"1","NetDevFuncType":"VendorTransport","DeviceEnabled":null,"MaxVirtualFunctions":0,
        "Links":{"PhysicalNetworkPortAssignment":null,"PCIeFunction":null},
      },
    ),
    (
      function_metrics,
      {
        "RXBytes":32768,"TXBytes":8192,"RXFrames":16,"TXFrames":12,
        "RXUnicastFrames":12,"TXUnicastFrames":8,"RXMulticastFrames":2,"TXMulticastFrames":1,
        "RXAvgQueueDepthPercent":13.25,"TXAvgQueueDepthPercent":0,
        "RXQueuesFull":0,"TXQueuesFull":null,"RXQueuesEmpty":false,
      },
    ),
    (
      nic_metrics,
      {
        "CPUCorePercent":23.5,"HostBusRXPercent":0,"HostBusTXPercent":null,
        "RXBytes":1048576,"TXBytes":524288,"RXUnicastFrames":16,"TXUnicastFrames":17,
        "RXMulticastFrames":3,"TXMulticastFrames":0,"NCSIRXBytes":256,"NCSIRXFrames":2,"NCSITXBytes":null,
      },
    ),
    (
      pci_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo PCIe card",
            "PartNumber": "DEMO-PCIE-FRU",
            "BinaryDataURI": Json::string(device + "/Parts/image"),
          },
        ],
      },
    ),
    (
      nic_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 1,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo network adapter",
            "PartNumber": "DEMO-NIC-FRU",
            "BinaryDataURI": Json::string(nic + "/Parts/image"),
          },
        ],
      },
    ),
    (functions, collection([functions + "/0"])),
    (
      functions + "/0",
      {
        "Id": "0",
        "Links": {
          "NetworkDeviceFunctions": [link(nic_functions + "/0"), link(nic_functions + "/1")],
          "Drives": [
            link(disk + "1"),
            link(rack + "/Drives/unavailable"),
            link(disk + "0"),
          ],
        },
      },
    ),
    (
      storage,
      {
        "Members": [link(shelf), link(storage + "/unavailable")],
        "Members@odata.nextLink": @json.to_json(storage + "?$skip=2"),
      },
    ),
    (storage + "?$skip=2", collection([array])),
    (
      shelf,
      {
        "Id": "shelf",
        "Controllers": link(shelf_modules),
        "Drives": [
          link(shelf_disk + "2"),
          link(shelf_disk + "3"),
          link(shelf_disk + "1"),
        ],
      },
    ),
    (
      shelf_modules,
      collection([
        shelf_modules + "/B", shelf_modules + "/unavailable", shelf_modules + "/A",
      ]),
    ),
    (shelf_modules + "/B", { "Id": "B", "Model": "Shelf B", "FirmwareVersion": "02.01" }),
    (shelf_modules + "/A", { "Id": "A", "Model": "Shelf A", "FirmwareVersion": "01.08" }),
    (shelf_disk + "2", { "Id": "bay2", "BlockSizeBytes": 512 }),
    (
      shelf_disk + "1",
      {
        "Id": "bay1",
        "BlockSizeBytes": 4096,
        "Metrics": link(shelf_disk + "1/Telemetry/unavailable"),
      },
    ),
    (
      array,
      {
        "Id":"array", "Volumes":link(volumes), "StoragePools":link(local_pools),
        "Links": { "Enclosures": [link(rack)], "HostingStorageSystems": [link(storage_host)] },
        "Metrics":link(subsystem_metrics),
      },
    ),
    (
      subsystem_metrics,
      {
        "CompressionSavingsBytes":16384, "DeduplicationSavingsBytes":0,
        "ThinProvisioningSavingsBytes":null,
        "IOStatistics":{"ReadIORequests":55,"ReadIOKiBytes":128,"WriteIORequests":0,"ReadIORequestTime":"PT2S"},
      },
    ),
    (local_pools, collection([local_pools + "/B"])),
    (local_allocations, collection([local_allocations + "/thin"])),
    (local_classes, collection([local_classes + "/balanced"])),
    (local_classes + "/balanced", {"Id":"balanced","Name":"Demo service class","ClassOfServiceVersion":"01.02.003","DataSecurityLinesOfService":[link(local_classes + "/unused-class-policy-detail")]}),
    (local_spare_sets + "/B", {"Id":"B","OnLine":false,"ResourceType":"Drive","TimeToProvision":"PT0S","TimeToReplenish":"PT2H","OnHandLocation":{"Info":"unreported-storage-location-sentinel"}}),
    (local_spare_sets + "/A", {"Id":"A","OnLine":null,"ResourceType":"VendorSpare","TimeToProvision":null}),
    (
      local_allocations + "/thin",
      { "Id": "thin", "Status": { "Health": "OK" }, "Capacity": { "Data": { "AllocatedBytes": Json::number(9007199254740993L.to_double(), repr="9007199254740993") } } },
    ),
    (rack + "/Drives/pool-spare", { "Id": "pool-spare", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 }),
    (
      local_pools + "/B",
      {
        "Id":"B", "Status":{"Health":"OK"},
        "Capacity":{"Data":{"AllocatedBytes":3221225472,"ConsumedBytes":1073741824}},
        "RemainingCapacityPercent": 67,
        "ReplicationEnabled": null,
        "RecoverableCapacitySourceCount": 3,
        "CapacitySources@odata.count": 2,
        "CapacitySources": [
          {
            "ProvidedCapacity": { "Metadata": { "GuaranteedBytes": 0 } },
            "ProvidingPools": link(local_pools + "/unrequested-provider-pools"),
          },
        ],
        "Links": {
          "DedicatedSpareDrives": [link(rack + "/Drives/pool-spare")],
          "SpareResourceSets": [link(local_spare_sets + "/B"), link(local_spare_sets + "/A")],
          "OwningStorageResource": link(array),
        },
        "AllocatedPools": link(local_allocations),
        "ClassesOfService": link(local_classes),
      },
    ),
    (
      volumes,
      collection([volumes + "/data", volumes + "/raid5-member-404", volumes + "/raid5-spare-404"]),
    ),
    (
      volumes + "/data",
      {
        "Id": "data",
        "RAIDType": "RAID1",
        "Metrics": link(volume_metrics),
        "ALUA": { "ANAGroupId": 7 },
        "Encrypted": false,
        "EncryptionTypes": [],
        "BlockSizeBytes": 4096,
        "MaxBlockSizeBytes": null,
        "OptimumIOSizeBytes": 65536,
        "ReadCachePolicy": "AdaptiveReadAhead",
        "WriteCachePolicy": "ProtectedWriteBack",
        "WriteCacheState": "Degraded",
        "WriteHoleProtectionPolicy": "Journaling",
        "Operations": [
          {
            "Operation": "Rebuild",
            "OperationName": "Legacy reported name",
            "PercentageComplete": 0,
            "AssociatedFeaturesRegistry": link(volumes + "/unrequested-volume-operation-details"),
          },
          { "OperationName": "Old reported scrub", "PercentageComplete": null },
        ],
        "ReplicationEnabled": false,
        "ReplicaTargets@odata.count": 0,
        "ReplicaTargets": [],
        "RemoteReplicaTargets": null,
        "CapacitySources@odata.count": 2,
        "CapacitySources": [
          { "ProvidedCapacity": { "Snapshot": { "AllocatedBytes": 0, "ConsumedBytes": null } } },
        ],
        "Links": {
          "Drives": [link(disk + "0"), link(disk + "1")],
          "DedicatedSpareDrives": [link(spare)],
          "Controllers": [link(controller)],
          "ProvidingStoragePool": link(local_pools + "/B"),
        },
      },
    ),
    (
      volumes + "/raid5-member-404",
      {
        "Id": "raid5-member-404", "RAIDType": "RAID5",
        "Links": {
          "Drives": [link(raid5_a + "m3"), link(raid5_a + "m1"), link(raid5_a + "m2")],
          "DedicatedSpareDrives": [link(raid5_a + "s1")],
        },
      },
    ),
    (
      volumes + "/raid5-spare-404",
      {
        "Id": "raid5-spare-404", "RAIDType": "RAID5",
        "Links": {
          "Drives": [link(raid5_b + "m2"), link(raid5_b + "m3"), link(raid5_b + "m1")],
          "DedicatedSpareDrives": [link(raid5_b + "s1"), link(raid5_b + "s2")],
        },
      },
    ),
    (raid5_a + "m3", { "Id": "raid5-a-m3", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 }),
    (raid5_a + "m2", { "Id": "raid5-a-m2", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 }),
    (raid5_a + "s1", { "Id": "raid5-a-s1", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 }),
    (raid5_b + "m2", { "Id": "raid5-b-m2", "CapacityBytes": 2147483648, "BlockSizeBytes": 4096 }),
    (raid5_b + "m3", { "Id": "raid5-b-m3", "CapacityBytes": 2147483648, "BlockSizeBytes": 4096 }),
    (raid5_b + "m1", { "Id": "raid5-b-m1", "CapacityBytes": 2147483648, "BlockSizeBytes": 4096 }),
    (raid5_b + "s2", { "Id": "raid5-b-s2", "CapacityBytes": 2147483648, "BlockSizeBytes": 4096 }),
    (
      volume_metrics,
      {
        "Id":"live", "CorrectableIOReadErrorCount":4, "CorrectableIOWriteErrorCount":0,
        "UncorrectableIOReadErrorCount":null, "UncorrectableIOWriteErrorCount":1,
        "CompressionSavingsBytes":null, "DeduplicationSavingsBytes":8192,
        "IOStatistics":{
          "ReadIORequests":11, "WriteIORequests":0, "ReadIOKiBytes":1024,
          "ReadIORequestTime":"PT1.5S",
        },
      },
    ),
    (
      disk + "0",
      {
        "Id": "disk0",
        "EncryptionAbility": "Other",
        "EncryptionStatus": "Unecrypted",
        "HotspareType": "None",
        "StatusIndicator": "OK",
        "Operations": [
          {
            "Operation": "Rebuild", "PercentageComplete": 0,
            "AssociatedTask": link("/redfish/v1/TaskService/Tasks/unrequested-drive-rebuild"),
          },
          { "OperationName": "Legacy verify", "PercentageComplete": null },
        ],
        "Links": {
          "Chassis": link(rack),
          "Storage": link(array),
          "StoragePools": [link(local_pools + "/B")],
          "PCIeFunctions": [link(functions + "/0")],
          "NetworkDeviceFunctions": [link(nic_functions + "/1")],
          "ActiveSoftwareImage": link(disk_active_software),
          "SoftwareImages": [link(disk_applicable_software)],
        },
        "Metrics": link(drive_metrics),
        "EnvironmentMetrics": link(drive_environment),
        "Assembly": link(drive_assembly),
        "CapacityBytes": 1073741824,
        "BlockSizeBytes": 4096,
      },
    ),
    (disk_active_software, { "Id": "disk-current", "Version": "01.02", "Updateable": false, "ImageURI": "https://example.invalid/unused-firmware-download" }),
    (disk_applicable_software, { "Id": "disk-available", "Version": "02.01", "Updateable": true }),
    (
      drive_metrics,
      {
        "Id": "counters",
        "BadBlockCount": 0,
        "CorrectableIOReadErrorCount": 7,
        "UncorrectableIOWriteErrorCount": null,
        "ReadIOKiBytes": 204800,
        "WriteIOKiBytes": 102400,
        "PowerOnHours": 341.5,
        "NVMeSMART": {
          "PercentageUsed": 112.5,
          "AvailableSparePercent": 7.5,
          "MediaAndDataIntegrityErrors": 0,
        },
      },
    ),
    (
      disk + "1",
      { "Id": "disk1", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096 },
    ),
    (
      spare,
      {
        "Id": "spare", "CapacityBytes": 1073741824, "BlockSizeBytes": 4096,
        "HotspareType": "Dedicated", "StatusIndicator": "Hotspare",
      },
    ),
    (
      controller,
      {
        "Id": "primary",
        "Model": "Demo controller",
        "FirmwareVersion": "2.1",
        "Metrics": link(controller_metrics),
        "SupportedControllerProtocols": ["PCIe"],
        "SupportedDeviceProtocols": ["SAS", "SATA"],
        "NVMeControllerProperties": {
          "ControllerType": "IO",
          "NVMeVersion": "2.0c",
          "AllocatedSubmissionQueues": 8,
          "AllocatedCompletionQueues": 4,
          "MaxQueueSize": 63,
          "MaxAttachedNamespaces": 64,
          "ANACharacteristics": [
            { "AccessState": "Optimized", "Volume": link(volumes + "/data") },
            null,
            { "AccessState": "NonOptimized", "Volume": link(volumes + "/data") },
          ],
          "NVMeControllerAttributes": {
            "ReportsNamespaceGranularity": true,
            "SupportsNVMSets": false,
            "SupportsEnduranceGroups": true,
          },
        },
        "ControllerRates": {
          "ConsistencyCheckRatePercent": 0,
          "RebuildRatePercent": 35,
          "TransformationRatePercent": null,
        },
        "CacheSummary": {
          "TotalCacheSizeMiB": 2048, "PersistentCacheSizeMiB": 0,
          "Status": { "Health": "Warning" },
        },
        "SupportedRAIDTypes": ["RAID1", null, "RAID5"],
        "EnvironmentMetrics": link(controller_environment),
        "Assembly": link(controller_assembly),
      },
    ),
    (
      controller_metrics,
      {
        "Id": "errors",
        "CorrectableECCErrorCount": 19,
        "UncorrectableECCErrorCount": 0,
        "CorrectableParityErrorCount": 2,
        "UncorrectableParityErrorCount": null,
        "StateChangeCount": 3,
        "LifetimeStartDateTime": "2025-01-01T00:00:00Z",
        "NVMeSMART": {
          "PercentageUsed": 2,
          "AvailableSparePercent": 99,
          "MediaAndDataIntegrityErrors": 3,
        },
      },
    ),
    (chassis, collection([chassis + "/unavailable", bay, shared, rack])),
    (
      bay,
      {
        "Id": "bay",
        "Status": { "Health": "OK" },
        "PowerSubsystem": link(bay_power),
        "EnvironmentMetrics": link(bay + "/Telemetry/unavailable"),
        "LogServices": link(bay_logs),
      },
    ),
    (bay_power, { "PowerSupplies": link(bay_supplies) }),
    (bay_supplies, collection([bay_supplies + "/C"])),
    (
      bay_supplies + "/C",
      { "Id": "C", "PowerCapacityWatts": 800, "Status": { "Health": "OK" } },
    ),
    (
      shared,
      {
        "Id": "shared",
        "Status": { "Health": "OK" },
        "Links": {
          "CoolingUnits": [link(cdus + "/B")],
          "ManagersInChassis": [link(manager)],
          "ContainedBy": link(rack),
          "Fans": [link(fans + "/B")],
          "PowerSupplies": [link(supplies + "/B")],
        },
        "Sensors": link(shared_sensors),
      },
    ),
    (shared_sensors, collection([shared_sensors + "/outlet"])),
    (
      shared_sensors + "/outlet",
      {
        "Id": "outlet",
        "ReadingType": "Temperature",
        "Reading": 21,
        "ReadingUnits": "Cel",
      },
    ),
    (
      rack,
      {
        "Id": "rack",
        "Status": { "Health": "OK", "HealthRollup": "Warning" },
        "Links": {
          "CoolingUnits": [link(cdus + "/B"), link(cdus + "/unavailable"), link(equipment + "/Unlisted/B")],
          "CooledBy": [link(fans + "/B")],
          "ManagedBy": [link(manager)],
          "Contains": [link(shared)],
          "ComputerSystems": [link(system)],
          "Facility": link(facilities + "/B"),
          "PowerDistribution": link(rack_pdus + "/B"),
          "PowerOutlets": [link(floor_pdus + "/B/ExternalOutlets/0")],
          "ConnectedCoolingLoops": [link(equipment_loops + "/B")],
        },
        "PowerSubsystem": link(power),
        "ThermalSubsystem": link(thermal),
        "Assembly": link(rack_assembly),
        "NetworkAdapters": link(adapters),
        "LeakDetectors": link(leak_detectors),
        "EnvironmentMetrics": link(chassis_environment),
        "Sensors": link(sensors),
        "LogServices": link(logs),
      },
    ),
    (
      power,
      {
        "Id": "PowerSubsystem",
        "PowerSupplies": link(supplies),
        "Batteries": link(batteries),
        "CapacityWatts": 1500.5,
        "Allocation": { "AllocatedWatts": 1100.25, "RequestedWatts": 1300 },
        "Status": {
          "State": "Enabled",
          "Health": "OK",
          "HealthRollup": "Warning",
        },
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
        "Assembly": link(supply_assembly),
        "Metrics": link(supply_metrics),
        "Status": { "State": "Enabled", "Health": "OK" },
      },
    ),
    (
      supplies + "/A",
      {
        "Id": "A",
        "PowerCapacityWatts": 750.5,
        "Metrics": link(supplies + "/A/Telemetry/unavailable"),
        "Status": { "State": "Enabled", "Health": "Warning" },
      },
    ),
    (
      batteries,
      {
        "Members": [link(batteries + "/B"), link(batteries + "/unavailable")],
        "Members@odata.nextLink": Json::string(batteries + "?$skiptoken=next"),
      },
    ),
    (batteries + "?$skiptoken=next", collection([batteries + "/A"])),
    (
      batteries + "/B",
      {
        "Id": "B",
        "EnergyStorageType": "Battery",
        "ChargeState": "Charging",
        "Assembly": link(battery_assembly),
        "Metrics": link(battery_metrics),
        "Links": {
          "Memory": [
            link(memory + "/dimm0"),
            link(memory + "/outside-snapshot"),
          ],
          "StorageControllers": [link(controller)],
        },
        "CapacityActualWattHours": 81,
        "CapacityRatedWattHours": 96,
        "StateOfHealthPercent": { "Reading": 84.5 },
        "Status": { "Health": "OK" },
      },
    ),
    (
      batteries + "/A",
      {
        "Id": "A",
        "EnergyStorageType": "Supercapacitor",
        "ChargeState": "Idle",
        "CapacityActualWattHours": 0,
        "CapacityRatedWattHours": null,
        "Status": { "Health": "Warning" },
      },
    ),
    (
      battery_metrics,
      {
        "Id": "live",
        "ChargePercent": { "Reading": 67.5 },
        "StoredChargeAmpHours": { "Reading": 5.25 },
        "StoredEnergyWattHours": { "Reading": 63 },
        "TemperatureCelsius": { "Reading": 27.75 },
      },
    ),
    (
      supply_metrics,
      {
        "Id": "live",
        "InputPowerWatts": { "Reading": 632.5 },
        "OutputPowerWatts": { "Reading": 580.25 },
        "TemperatureCelsius": { "Reading": 42.25 },
        "RailPowerWatts": [{ "Reading": 486 }, { "Reading": 0 }],
        "RailPowerWatts@odata.count": 2,
        "Status": { "Health": "Warning" },
      },
    ),
    (
      thermal,
      {
        "Id": "ThermalSubsystem",
        "ThermalMetrics": link(thermal_metrics),
        "LeakDetection": link(leak_detection),
        "Fans": link(fans),
        "Filters": link(filters),
        "Pumps": link(pumps),
        "Heaters": link(heaters),
        "CoolantConnectors": link(coolant_connectors),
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
      rack_assembly,
      {
        "Id": "catalog",
        "Assemblies@odata.count": 2,
        "Assemblies": [
          {
            "MemberId": "0",
            "Model": "Demo system board",
            "PartNumber": "DEMO-B-1",
            "SKU": "DEMO-BOARD-SKU",
            "BinaryDataURI": Json::string(rack + "/Parts/board-image"),
            "Status": { "Health": "OK" },
          },
          {
            "MemberId": "1",
            "Model": "Demo backplane",
            "PartNumber": "DEMO-BP-1",
            "SKU": null,
            "Status": { "Health": "Warning" },
          },
        ],
      },
    ),
    (
      chassis_environment,
      {
        "Id": "rack-environment",
        "AmbientTemperatureCelsius": { "Reading": 19.75 },
        "TemperatureCelsius": { "Reading": 26 },
        "HumidityPercent": { "Reading": 40 },
        "PowerWatts": { "Reading": 825.5 },
        "EnergyJoules": { "Reading": 18000 },
        "EnergykWh": { "Reading": 0.005 },
      },
    ),
    (
      leak_detectors,
      {
        "Members": [
          link(leak_detectors + "/return"),
          link(leak_detectors + "/unavailable"),
        ],
        "Members@odata.nextLink": Json::string(
          leak_detectors + "?$skiptoken=next",
        ),
      },
    ),
    (
      leak_detectors + "?$skiptoken=next",
      collection([leak_detectors + "/inlet"]),
    ),
    (
      leak_detectors + "/return",
      {
        "Id": "return",
        "LeakDetectorType": "Moisture",
        "DetectorState": "Warning",
        "Enabled": true,
        "CurrentAmps": { "Reading": 0.125 },
        "Voltage": { "Reading": 5 },
        "Status": { "Health": "Warning" },
      },
    ),
    (
      leak_detectors + "/inlet",
      {
        "Id": "inlet",
        "LeakDetectorType": "FloatSwitch",
        "DetectorState": "Unavailable",
        "Enabled": false,
        "Voltage": null,
        "Status": { "Health": "OK" },
      },
    ),
    (
      leak_detection,
      {
        "Id": "status",
        "Status": { "Health": "Warning" },
        "LeakDetectorGroups": [
          {
            "GroupName": "Loop return",
            "Status": { "Health": "Warning" },
            "HumidityPercent": { "Reading": 42.25 },
            "Detectors@odata.count": 2,
            "Detectors": [
              {
                "DetectorState": "Critical",
                "DeviceName": "Return sensor",
                "DataSourceUri": Json::string(leak_detectors + "/return"),
              },
              { "DetectorState": "Unavailable", "DeviceName": "Inlet detector" },
            ],
          },
        ],
      },
    ),
    (
      thermal_metrics,
      {
        "Id": "thermal-summary",
        "TemperatureSummaryCelsius": {
          "Intake": {
            "Reading": 23.5,
            "DataSourceUri": Json::string(sensors + "/inlet"),
          },
          "Exhaust": { "Reading": null },
        },
        "TemperatureReadingsCelsius": [
          { "Reading": 23.5, "DataSourceUri": Json::string(sensors + "/inlet") },
          {
            "Reading": null,
            "DataSourceUri": Json::string(sensors + "/outlet"),
          },
        ],
        "TemperatureReadingsCelsius@odata.count": 2,
        "HeaterSummary": {
          "TotalPrePowerOnHeatingTimeSeconds": 32,
          "TotalRuntimeHeatingTimeSeconds": 47,
        },
        "AirFlowCubicMetersPerMinute": { "Reading": 4.25 },
      },
    ),
    (
      coolant_connectors,
      {
        "Members": [
          link(coolant_connectors + "/B"),
          link(coolant_connectors + "/unavailable"),
        ],
        "Members@odata.nextLink": Json::string(
          coolant_connectors + "?$skiptoken=next",
        ),
      },
    ),
    (
      coolant_connectors + "?$skiptoken=next",
      collection([coolant_connectors + "/A"]),
    ),
    (
      coolant_connectors + "/B",
      {
        "Id": "B",
        "CoolantConnectorType": "Pair",
        "CoolingLoopName": "Loop demo",
        "FlowLitersPerMinute": { "Reading": 8.25 },
        "DeltaTemperatureCelsius": { "Reading": 4.5 },
        "DeltaPressurekPa": { "Reading": 12.75 },
        "HeatRemovedkW": { "Reading": 2.3 },
        "ValvePositionPercent": { "Reading": 64.5 },
        "CoolingManagerURI": "https://cooling-manager.example.invalid",
        "ValvePositionControlPercent": { "SetPoint": 70 },
        "Status": { "Health": "OK" },
      },
    ),
    (
      coolant_connectors + "/A",
      {
        "Id": "A",
        "CoolantConnectorType": "Return",
        "FlowLitersPerMinute": { "Reading": 0 },
        "ValvePositionPercent": { "Reading": 0 },
        "DeltaTemperatureCelsius": null,
        "Status": { "Health": "Warning" },
      },
    ),
    (
      heaters,
      {
        "Members": [link(heaters + "/B"), link(heaters + "/unavailable")],
        "Members@odata.nextLink": Json::string(heaters + "?$skiptoken=next"),
      },
    ),
    (heaters + "?$skiptoken=next", collection([heaters + "/A"])),
    (
      heaters + "/B",
      {
        "Id": "B",
        "Model": "Demo CPU heater",
        "Metrics": link(heater_metrics),
        "PartNumber": "DEMO-HEATER-B",
        "PhysicalContext": "CPU",
        "HotPluggable": false,
        "Status": { "Health": "OK" },
      },
    ),
    (
      heaters + "/A",
      {
        "Id": "A",
        "Model": "Demo board heater",
        "PhysicalContext": "SystemBoard",
        "HotPluggable": null,
        "Status": { "Health": "Warning" },
      },
    ),
    (
      heater_metrics,
      {
        "Id": "heat",
        "PrePowerOnHeatingTimeSeconds": 12,
        "RuntimeHeatingTimeSeconds": 0,
        "PowerWatts": { "Reading": 24.75 },
        "TemperatureReadingsCelsius": [
          { "Reading": 25.25 },
          { "Reading": null },
        ],
        "TemperatureReadingsCelsius@odata.count": 2,
      },
    ),
    (
      pumps,
      {
        "Members": [link(pumps + "/B"), link(pumps + "/unavailable")],
        "Members@odata.nextLink": Json::string(pumps + "?$skiptoken=next"),
      },
    ),
    (pumps + "?$skiptoken=next", collection([pumps + "/A"])),
    (
      pumps + "/B",
      {
        "Id": "B",
        "PumpType": "Liquid",
        "PumpSpeedPercent": { "Reading": 72.5, "SpeedRPM": 1200 },
        "InletPressurekPa": {
          "Reading": 156.25,
          "DataSourceUri": Json::string(sensors + "/pump-inlet"),
        },
        "Status": { "Health": "OK" },
      },
    ),
    (
      pumps + "/A",
      {
        "Id": "A",
        "PumpType": "Compressor",
        "PumpSpeedPercent": { "Reading": 0 },
        "InletPressurekPa": null,
        "Status": { "Health": "Warning" },
      },
    ),
    (
      filters,
      {
        "Members": [link(filters + "/B"), link(filters + "/unavailable")],
        "Members@odata.nextLink": Json::string(filters + "?$skiptoken=next"),
      },
    ),
    (filters + "?$skiptoken=next", collection([filters + "/A"])),
    (
      filters + "/B",
      {
        "Id": "B",
        "Model": "Demo coolant filter",
        "ServiceHours": 1200.5,
        "RatedServiceHours": 5000,
        "DeltaLiquidPressurekPa": {
          "Reading": 1.45,
          "DataSourceUri": Json::string(sensors + "/filter-pressure"),
        },
        "Status": { "Health": "OK" },
      },
    ),
    (
      filters + "/A",
      {
        "Id": "A",
        "Model": "Demo inlet filter",
        "ServiceHours": 0,
        "RatedServiceHours": null,
        "Status": { "Health": "Warning" },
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
        "Assembly": link(fan_assembly),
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
    (bay_logs, collection([bay_history])),
    (bay_history, { "Id": "environment", "Entries": link(bay_entries) }),
    (
      bay_entries,
      collection([
        bay_entries + "/1",
        bay_entries + "/2",
        bay_entries + "/3",
        bay_entries + "/4",
      ]),
    ),
    (
      bay_entries + "/1",
      {
        "Id": "1",
        "EntryType": "Event",
        "Created": "2026-01-06T08:00:00Z",
        "Severity": "Warning",
        "Message": "Outlet temperature crossed its threshold.",
        "Resolved": false,
        "Links": { "OriginOfCondition": link(shared_sensors + "/outlet") },
      },
    ),
    (
      bay_entries + "/2",
      {
        "Id": "2",
        "EntryType": "Event",
        "Created": "2026-01-06T08:05:00Z",
        "Severity": "Warning",
        "Message": "Fan speed below range.",
        "Links": { "OriginOfCondition": link(fans + "/unavailable") },
      },
    ),
    (
      bay_entries + "/3",
      {
        "Id": "3",
        "EntryType": "Event",
        "Created": "2026-01-06T08:10:00Z",
        "Severity": "OK",
        "Message": "Sensor replacement recorded.",
        "OriginOfConditionUnavailable": true,
        "Links": { "OriginOfCondition": link(sensors + "/inlet") },
      },
    ),
    (
      bay_entries + "/4",
      {
        "Id": "4",
        "EntryType": "Event",
        "Created": "2026-01-06T09:10:00Z",
        "Severity": "OK",
        "Message": "Ambient reading recorded.",
        "Links": {
          "OriginOfCondition": link(shared_sensors + "/ambient"),
          "RelatedLogEntries": [link(entries + "/2")],
        },
      },
    ),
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
        "Resolved": true,
        "Links": { "OriginOfCondition": link(sensors + "/inlet") },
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
        "Resolved": false,
        "Links": {
          "RelatedLogEntries": [
            link(entries + "/9"),
            link(entries + "/unavailable"),
            link(entries + "/archived"),
          ],
        },
      },
    ),
    (
      sensors,
      collection([
        sensors + "/inlet",
        sensors + "/temperature-unavailable",
        sensors + "/cold-plate-zero",
        sensors + "/probe-unreported",
        sensors + "/probe-null",
      ]),
    ),
    (
      sensors + "/inlet",
      {
        "Id": "inlet",
        "ReadingType": "Temperature",
        "Reading": 23.5,
        "ReadingUnits": "Cel",
      },
    ),
    (
      sensors + "/cold-plate-zero",
      {
        "Id": "cold-plate-zero", "ReadingType": "Temperature",
        "Reading": 0, "ReadingUnits": "Cel",
      },
    ),
    (
      sensors + "/probe-unreported",
      { "Id": "probe-unreported", "ReadingType": "Temperature", "ReadingUnits": "Cel" },
    ),
    (
      sensors + "/probe-null",
      {
        "Id": "probe-null", "ReadingType": "Temperature",
        "Reading": null, "ReadingUnits": "Cel",
      },
    ),
  ])
}
