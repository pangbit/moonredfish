"""Run a packaged offline inventory example from an independent MoonBit module."""

import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[1]


def module_version(directory):
    manifest = (directory / "moon.mod").read_text(encoding="utf-8")
    return re.search(r'^version = "([^"]+)"$', manifest, re.MULTILINE).group(1)


def run_packaged_example(name, sources, test_file, additional_tests=(), *, archive_check=None):
    subprocess.run(["moon", "package", "--frozen"], cwd=ROOT, check=True)
    version = module_version(ROOT)
    archive = ROOT / "_build" / "publish" / f"pangbit-moonredfish-{version}.zip"
    with tempfile.TemporaryDirectory(prefix="moonredfish-consumer-") as temporary:
        workspace = Path(temporary)
        consumer = workspace / "consumer"
        consumer.mkdir()
        sdk = workspace / "sdk"
        with zipfile.ZipFile(archive) as package:
            package.extractall(sdk)
        async_module = ROOT / ".mooncakes" / "moonbitlang" / "async"
        shutil.copytree(async_module, workspace / ".mooncakes" / "moonbitlang" / "async")
        (consumer / "moon.mod").write_text(
            'name = "example/inventory-consumer"\nversion = "0.1.0"\n'
            f'import {{ "pangbit/moonredfish@{version}", '
            f'"moonbitlang/async@{module_version(async_module)}" }}\n',
            encoding="utf-8",
        )
        example = sdk / "examples" / name
        for source in (*sources, test_file, *additional_tests):
            shutil.copyfile(example / source, consumer / source)
        # Resolve to the extracted ZIP even when the candidate version is unpublished.
        subprocess.run(
            ["moon", "work", "init", "consumer", "sdk"], cwd=workspace, check=True
        )
        native_flags = ["--frozen", "--target", "native", "--deny-warn"]
        output = subprocess.run(
            ["moon", "run", ".", *native_flags],
            cwd=consumer, check=True, stdout=subprocess.PIPE, text=True,
        ).stdout
        for filename in (test_file, *additional_tests):
            subprocess.run(["moon", "test", filename, *native_flags], cwd=consumer, check=True)
        if archive_check is not None:
            archive_check(consumer, native_flags)
        return output


def check_inventory(output):
    required = [
        "System /redfish/v1/Systems/node",
        "    Processor metrics /redfish/v1/Systems/node/Processors/cpu0/Telemetry/current",
        "      operating_MHz=2850 average_MHz=2675.5 rated_max_MHz=3300",
        "      throttle_headroom_C=6.5 power_limit_duration=PT2.5S thermal_limit_duration=PT0S",
        "    Memory metrics /redfish/v1/Systems/node/Memory/dimm0/Telemetry/summary",
        "      bandwidth_percent=36.5 operating_speed_reported=4800",
        "      current_period correctable_ECC=3 uncorrectable_ECC=0",
        "      lifetime correctable_ECC=21 uncorrectable_ECC=1",
        "Chassis /redfish/v1/Chassis/rack health=OK",
        "Historical log /redfish/v1/Chassis/rack/LogServices/environment",
        "    created=2026-01-06T09:00:00Z severity=Warning Inlet temperature above range.",
        "    created=2026-01-06T09:05:00Z severity=OK Inlet temperature returned to range.",
        'failed to retrieve some items: [{"link":"/redfish/v1/Chassis/rack/LogServices/environment/Entries/unavailable","error":"HTTP 404"}]',
        'failed to retrieve some items: [{"link":"/redfish/v1/Systems/unavailable","error":"HTTP 404"}]',
        'failed to retrieve some items: [{"link":"/redfish/v1/Chassis/unavailable","error":"HTTP 404"}]',
    ]
    node = "/redfish/v1/Systems/node"
    node_section = output.partition(f"System {node}\n")[2].partition("\nSystem /redfish/v1/Systems/peer\n")[0]
    compute = [line for line in node_section.splitlines() if line.startswith(("  CPU ", "  DIMM "))]
    if compute != [
        f'  CPU inventory: failed to retrieve some items: [{{"link":"{node}/Processors/cpu-unavailable","error":"HTTP 404"}}]',
        f"  CPU Demo CPU cores=16 uri={node}/Processors/cpu0",
        f"  CPU Demo CPU second page cores=8 uri={node}/Processors/cpu2",
        f'  DIMM inventory: failed to retrieve some items: [{{"link":"{node}/Memory/dimm-unavailable","error":"HTTP 404"}}]',
        f"  DIMM A1 capacity_MiB=32768 uri={node}/Memory/dimm0",
        f"  DIMM B2 capacity_MiB=16384 uri={node}/Memory/dimm2",
    ]:
        raise SystemExit("Unexpected paged CPU or DIMM inventory, member order or failed URI")
    facility_lines = [
        'failed to retrieve some items: [{"link":"/redfish/v1/Facilities/catalog/unavailable","error":"HTTP 404"}]',
        "Facility /redfish/v1/Facilities/catalog/B type=Building health=OK rollup=Warning state=Enabled",
        "  Declared child facility /redfish/v1/Facilities/catalog/A",
        "  Declared facility manager /redfish/v1/Managers/demo",
        "  Declared directly contained chassis /redfish/v1/Chassis/rack",
        "  Declared facility CDU /redfish/v1/ThermalEquipment/plant/LiquidModules/B",
        "  Declared facility cooling loop /redfish/v1/ThermalEquipment/plant/CoolingLoops/B",
        "  Declared facility immersion unit /redfish/v1/ThermalEquipment/plant/Tanks/0",
        "  Declared facility rack PDU /redfish/v1/PowerEquipment/site/Rack/A",
        "  Declared facility floor PDU /redfish/v1/PowerEquipment/site/Floor/B",
        "  Declared facility electrical bus /redfish/v1/PowerEquipment/site/Buses/B",
        "  Declared facility power shelf /redfish/v1/PowerEquipment/site/Shelves/A",
        "  Declared facility switchgear /redfish/v1/PowerEquipment/site/Switches/B",
        "  Declared facility transfer switch /redfish/v1/PowerEquipment/site/Transfer/B",
        "  Facility environment /redfish/v1/Facilities/catalog/B/Telemetry/facility temperature_C=25.75 humidity_percent=40.5",
        "  Outdoor environment /redfish/v1/Facilities/catalog/B/Telemetry/outdoors temperature_C=0 humidity_percent=null",
        "  Power domain /redfish/v1/Facilities/catalog/B/Power/Inventory/B health=OK rollup=Warning state=Enabled",
        "    Declared rack PDU /redfish/v1/PowerEquipment/site/Rack/B",
        "    Declared floor PDU /redfish/v1/PowerEquipment/site/Floor/B",
        "    Declared electrical bus /redfish/v1/PowerEquipment/site/Buses/B",
        "    Declared power shelf /redfish/v1/PowerEquipment/site/Shelves/B",
        "    Declared switchgear /redfish/v1/PowerEquipment/site/Switches/B",
        "    Declared transfer switch /redfish/v1/PowerEquipment/site/Transfer/B",
        "  Power domain /redfish/v1/Facilities/catalog/B/Power/Inventory/A health=null rollup=not reported state=VendorStandby",
        "    Declared power domain manager /redfish/v1/Managers/demo",
        "Facility /redfish/v1/Facilities/catalog/A type=Room health=null rollup=not reported state=not reported",
        "  Declared parent facility /redfish/v1/Facilities/catalog/B",
    ]
    if "\n".join(facility_lines) + "\n" not in output or "unrequested-outdoor-sensor" in output:
        raise SystemExit("Unexpected facility summary order, status, environment or partial collection")
    storage_systems = [line for line in output.splitlines() if line.startswith("Storage system ")]
    if storage_systems != ['Storage system /redfish/v1/StorageSystems/catalog/host roles=["StorageServer","VendorStorage"] health=OK']:
        raise SystemExit("Unexpected storage system catalog or reported hosting roles")
    providers = [line for line in output.splitlines() if line.startswith("Service-providing manager ")]
    if providers != ["Service-providing manager /redfish/v1/Managers/demo"]:
        raise SystemExit("Unexpected declared service-providing manager")
    manager_catalog = [
        line for line in output.splitlines()
        if line.startswith("Manager /redfish/v1/Managers/") and " type=" in line
    ]
    if manager_catalog != [
        "Manager /redfish/v1/Managers/demo type=BMC health=OK",
        "Manager /redfish/v1/Managers/managed-peer type=EnclosureManager health=not reported",
        "Manager /redfish/v1/Managers/managing-peer type=ManagementController health=not reported",
    ] or 'failed to retrieve some items: [{"link":"/redfish/v1/Managers/unavailable","error":"HTTP 404"}]' not in output:
        raise SystemExit("Unexpected typed manager catalog, continuation or per-URI failure")
    manager_inventory = [
        "Manager /redfish/v1/Managers/demo manages system /redfish/v1/Systems/node",
        "Manager /redfish/v1/Managers/demo manages chassis /redfish/v1/Chassis/rack",
        "Manager /redfish/v1/Managers/demo manages chassis /redfish/v1/Chassis/shared",
        "Manager /redfish/v1/Managers/demo located in chassis /redfish/v1/Chassis/shared",
    ]
    if "\n".join(manager_inventory) + "\n" not in output or "located in chassis /redfish/v1/Chassis/rack" in output:
        raise SystemExit("Unexpected manager inventory association output")
    if not re.search(
        r"^Chassis /redfish/v1/Chassis/shared health=OK\n(?:  [^\n]*\n)*"
        r"  Declared contained manager /redfish/v1/Managers/demo$",
        output,
        re.MULTILINE,
    ) or output.count("  Declared contained manager ") != 1:
        raise SystemExit("Unexpected manager physical containment output")
    managing_peer = "  Declared managing manager /redfish/v1/Managers/demo"
    if (
        "System /redfish/v1/Systems/node\n" + managing_peer + "\n" not in output
        or not re.search(
            r"^Chassis /redfish/v1/Chassis/rack health=OK\n(?:  [^\n]*\n)*"
            + re.escape(managing_peer) + r"$",
            output,
            re.MULTILINE,
        )
        or output.count("  Declared managing manager ") != 2
    ):
        raise SystemExit("Unexpected per-resource managing declarations")
    manager_peers = [
        line for line in output.splitlines()
        if line.startswith("Declared manager ") and (" managed peer " in line or " managing peer " in line)
    ]
    if manager_peers != [
        "Declared manager /redfish/v1/Managers/demo managed peer /redfish/v1/Managers/managed-peer",
        "Declared manager /redfish/v1/Managers/demo managing peer /redfish/v1/Managers/managing-peer",
    ]:
        raise SystemExit("Unexpected manager peer roles or inferred relationship")
    manager_firmware = [
        line for line in output.splitlines()
        if (line.startswith("Manager ") and " active firmware " in line)
        or (line.startswith("Declared manager ") and " applicable firmware " in line)
    ]
    if manager_firmware != [
        "Manager /redfish/v1/Managers/demo active firmware /redfish/v1/UpdateService/FirmwareInventory/manager-current version=07.009 reported_manager_version=vendor-man-01",
        "Declared manager /redfish/v1/Managers/demo applicable firmware /redfish/v1/UpdateService/FirmwareInventory/manager-available",
    ] or "unreported-manager-firmware-payload" in output:
        raise SystemExit("Unexpected manager firmware metadata, version inference or payload URL output")
    manager_diagnostics = [
        "Manager diagnostics /redfish/v1/Managers/demo/Telemetry/diagnostics",
        "  service_root_uptime_s=3600.25 free_storage_KiB=524288",
        "  boot_firmware_s=2.25 boot_loader_s=1.5 boot_kernel_s=0 boot_initrd_s=null boot_user_space_s=not reported",
        "  manager_memory_total_bytes=1073741824 available_bytes=335544320 free_bytes=134217728 used_bytes=671088640 buffers_cache_bytes=268435456 shared_bytes=null",
        "  manager_memory_correctable_ECC=3 uncorrectable_ECC=0",
        "  manager_cpu_kernel_percent=0 user_percent=12.5",
        "  manager_i2c_entry=0 name=shared-label transactions=18 bus_errors=0 nacks=null",
        "  manager_i2c_entry=1 name=shared-label transactions=9 bus_errors=not reported nacks=3",
    ]
    if "\n".join(manager_diagnostics) + "\n" not in output or "synthetic-private-process-details" in output:
        raise SystemExit("Unexpected manager diagnostic summary or process output")
    adapter_metrics = [
        "  Network adapter metrics /redfish/v1/Chassis/rack/NetworkAdapters/0/Telemetry/counters",
        "    cpu_percent=23.5 bus_rx_percent=0 bus_tx_percent=null",
        "    rx_bytes=1048576 tx_bytes=524288 rx_unicast_frames=16 tx_unicast_frames=17 rx_multicast_frames=3 tx_multicast_frames=0",
        "    ncsi_rx_bytes=256 ncsi_tx_bytes=null ncsi_rx_frames=2 ncsi_tx_frames=not reported",
        "  Network adapter environment /redfish/v1/Chassis/rack/NetworkAdapters/0/Telemetry/environment",
        "    device_C=49.75 power_W=8.5",
        'failed to retrieve some items: [{"link":"/redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/unavailable","error":"HTTP 404"}]',
        "  Network device function /redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0 technology=Ethernet device_enabled=false health=OK",
        '    capabilities=["Ethernet",null,"VendorTransport"] virtual_functions_enabled=true max_virtual_functions=64',
        "    declared_assigned_port=/redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0",
        "    declared_pcie_function=/redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0",
        "    Function metrics /redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0/Telemetry/live",
        "      rx_bytes=32768 tx_bytes=8192 rx_frames=16 tx_frames=12",
        "      rx_unicast_frames=12 tx_unicast_frames=8 rx_multicast_frames=2 tx_multicast_frames=1",
        "      rx_queue_depth_percent=13.25 tx_queue_depth_percent=0 rx_queues_full=0 tx_queues_full=null rx_queues_empty=false tx_queues_empty=not reported",
        "  Network device function /redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/1 technology=VendorTransport device_enabled=null health=not reported",
        "    capabilities=not reported virtual_functions_enabled=not reported max_virtual_functions=0",
        "    declared_assigned_port=null",
        "    declared_pcie_function=null",
        "  Physical port metrics /redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0/Telemetry/wire link=LinkUp speed_Gbps=25",
        "    rx_bytes=262144 tx_bytes=131072 rx_errors=0 tx_errors=null",
        "    rx_frames=42 tx_frames=31 rx_discards=2 tx_discards=null rx_fcs_errors=0",
        "    rx_unicast_frames=30 tx_unicast_frames=20 rx_multicast_frames=4 tx_multicast_frames=5 rx_broadcast_frames=4 tx_broadcast_frames=1",
        "    Transceiver index=0 rx_input_mW=0.375 tx_output_mW=0.65 tx_bias_mA=7.25 supply_V=3.31 wavelength_nm=01310.0",
        "      lane_id=2 rx_input_mW=0.125 tx_output_mW=0.25 tx_bias_mA=3.125",
        "      lane_id=0 rx_input_mW=0 tx_output_mW=null tx_bias_mA=not reported",
        "    Transceiver index=1 rx_input_mW=null tx_output_mW=0 tx_bias_mA=not reported supply_V=3.28 wavelength_nm=not reported",
        "      lane_id=0 rx_input_mW=0.375 tx_output_mW=not reported tx_bias_mA=not reported",
        "  Physical port environment /redfish/v1/Chassis/rack/NetworkAdapters/0/Ports/0/Telemetry/environment",
        "    device_C=43.25 power_W=1.25",
    ]
    if "\n".join(adapter_metrics) + "\n" not in output:
        raise SystemExit("Unexpected reported adapter, host bus or NC-SI metrics")
    thermal_equipment = [
        "Thermal equipment /redfish/v1/ThermalEquipment/plant health=OK",
        "  Cooling loop group Liquid Loop A health=Warning",
        "    declared cooling loop /redfish/v1/ThermalEquipment/plant/CoolingLoops/B",
        "    declared cooling loop /redfish/v1/ThermalEquipment/plant/CoolingLoops/unavailable",
        "    declared cooling loop /redfish/v1/ThermalEquipment/plant/CoolingLoops/A",
        'failed to retrieve some items: [{"link":"/redfish/v1/ThermalEquipment/plant/CoolingLoops/unavailable","error":"HTTP 404"}]',
        "  Cooling loop /redfish/v1/ThermalEquipment/plant/CoolingLoops/B type=TCS health=OK",
        "    level_percent=89.5 level_status=OK quality=Warning rated_flow_L_per_min=12.5 rated_pressure_kPa=100",
        '    supply_equipment=["Demo CDU 2",null,"","Demo CDU 1"] consuming_equipment=["Demo chassis B","Demo chassis A"]',
        "    Declared loop enclosure chassis /redfish/v1/Chassis/bay",
        "    Declared loop enclosure facility /redfish/v1/Facilities/catalog/B",
        "    Declared cooling loop manager /redfish/v1/Managers/demo",
        'failed to retrieve some items: [{"link":"/redfish/v1/ThermalEquipment/plant/CoolingLoops/B/SupplyPorts/unavailable","error":"HTTP 404"}]',
        "    primary coolant connector /redfish/v1/ThermalEquipment/plant/CoolingLoops/B/SupplyPorts/0 flow_L_per_min=7.25 heat_removed_kW=1.5 health=OK",
        "    primary coolant connector /redfish/v1/ThermalEquipment/plant/CoolingLoops/B/SupplyPorts/1 flow_L_per_min=null heat_removed_kW=not reported health=not reported",
        "    secondary coolant connector /redfish/v1/ThermalEquipment/plant/CoolingLoops/B/ReturnPorts/0 flow_L_per_min=0 heat_removed_kW=null health=Warning",
        "  Cooling loop /redfish/v1/ThermalEquipment/plant/CoolingLoops/A type=RowTCS health=Warning",
        "    level_percent=null level_status=not reported quality=not reported rated_flow_L_per_min=0 rated_pressure_kPa=not reported",
        "    supply_equipment=not reported consuming_equipment=not reported",
        'failed to retrieve some items: [{"link":"/redfish/v1/ThermalEquipment/plant/LiquidModules/unavailable","error":"HTTP 404"}]',
        "  Cooling unit /redfish/v1/ThermalEquipment/plant/LiquidModules/B collection=CDUs type=CDU health=OK",
        "    cooling_capacity_W=24000 rated_thermal_loss_to_air_W=125 model=CDU-2 firmware=1.4.0",
        "    Declared containing chassis /redfish/v1/Chassis/shared",
        "    Declared containing chassis /redfish/v1/Chassis/outside",
        "    Declared cooling unit facility /redfish/v1/Facilities/catalog/B",
        "    Declared cooling unit manager /redfish/v1/Managers/demo",
        "    Cooling unit redundancy group Shared load health=Warning",
        "      declared member /redfish/v1/ThermalEquipment/plant/LiquidModules/B",
        "      declared member /redfish/v1/ThermalEquipment/plant/LiquidModules/A",
        "    Coolant connector redundancy group Liquid ports health=OK",
        "      declared member /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Return/0",
        "      declared member /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Supply/0",
        "    Filter redundancy group Strainers health=not reported",
        "      declared member /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Strainers/B",
        "    Pump redundancy group Pump bay health=not reported",
        "      declared member /redfish/v1/ThermalEquipment/plant/LiquidModules/B/PumpRack/B",
        "    Cooling unit assembly /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Parts/catalog reported_count=1",
        "      Part member=0 model=Demo liquid module FRU part_number=not reported sku=not reported health=not reported",
        "    Cooling unit environment /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Telemetry/live",
        "      temperature_C=21.5 total_W=0",
        "    Cooling unit leak detection /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Telemetry/spill health=OK",
        "      Leak group Liquid module tray health=Warning",
        'failed to retrieve some items: [{"link":"/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Strainers/unavailable","error":"HTTP 404"}]',
        "    Cooling unit filter /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Strainers/B rated_service_hours=4000 health=OK",
        "    Cooling unit pump /redfish/v1/ThermalEquipment/plant/LiquidModules/B/PumpRack/B speed_percent=35 health=OK",
        "    unit primary coolant connector /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Supply/0 flow_L_per_min=7.25 heat_removed_kW=not reported health=not reported",
        "      Declared connected chassis /redfish/v1/Chassis/rack",
        "      Declared connected chassis /redfish/v1/Chassis/outside",
        "      Declared connected cooling loop /redfish/v1/ThermalEquipment/plant/CoolingLoops/B",
        "      Declared connected cooling unit /redfish/v1/ThermalEquipment/plant/LiquidModules/A",
        "    unit secondary coolant connector /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Return/0 flow_L_per_min=0 heat_removed_kW=not reported health=not reported",
        'failed to retrieve some items: [{"link":"/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/unavailable","error":"HTTP 404"}]',
        "    Cooling unit reservoir /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/B type=Inline health=OK",
        "      capacity_L=47.25 fluid_level_percent=36.5 level_status=Warning internal_pressure_kPa=0",
        "      Reservoir assembly /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/B/PartCatalog reported_count=1",
        "        Part member=0 model=Demo vessel part part_number=not reported sku=not reported health=not reported",
        'failed to retrieve some items: [{"link":"/redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/B/Strainers/unavailable","error":"HTTP 404"}]',
        "      Reservoir filter /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/B/Strainers/B service_hours=0 delta_liquid_pressure_kPa=0.25",
        "    Cooling unit reservoir /redfish/v1/ThermalEquipment/plant/LiquidModules/B/Vessels/A type=not reported health=not reported",
        "      capacity_L=0 fluid_level_percent=null level_status=not reported internal_pressure_kPa=not reported",
        "  Cooling unit /redfish/v1/ThermalEquipment/plant/LiquidModules/A collection=CDUs type=not reported health=not reported",
        "    cooling_capacity_W=0 rated_thermal_loss_to_air_W=null model=not reported firmware=not reported",
        "  Cooling unit /redfish/v1/ThermalEquipment/plant/AirRejectors/B collection=HeatExchangers type=HeatExchanger health=not reported",
        "    cooling_capacity_W=8000 rated_thermal_loss_to_air_W=not reported model=not reported firmware=not reported",
        "  Cooling unit /redfish/v1/ThermalEquipment/plant/Tanks/0 collection=ImmersionUnits type=ImmersionUnit health=not reported",
        "    cooling_capacity_W=not reported rated_thermal_loss_to_air_W=not reported model=not reported firmware=not reported",
        "  Cooling unit /redfish/v1/ThermalEquipment/plant/ReservoirPumps/0 collection=RPUs type=not reported health=Warning",
        "    cooling_capacity_W=not reported rated_thermal_loss_to_air_W=not reported model=not reported firmware=not reported",
    ]
    if "\n".join(thermal_equipment) + "\n" not in output:
        raise SystemExit("Unexpected reported thermal equipment inventory")
    power_equipment = [
        "Power equipment /redfish/v1/PowerEquipment/site health=OK health_rollup=Warning",
        "  declared_rack_pdus=/redfish/v1/PowerEquipment/site/Rack declared_floor_pdus=/redfish/v1/PowerEquipment/site/Floor declared_power_shelves=/redfish/v1/PowerEquipment/site/Shelves",
        "  declared_electrical_buses=/redfish/v1/PowerEquipment/site/Buses declared_switchgear=/redfish/v1/PowerEquipment/site/Switches declared_transfer_switches=/redfish/v1/PowerEquipment/site/Transfer",
        'failed to retrieve some items: [{"link":"/redfish/v1/PowerEquipment/site/Rack/unavailable","error":"HTTP 404"}]',
        "  Power distribution /redfish/v1/PowerEquipment/site/Rack/B collection=RackPDUs type=RackPDU health=Warning",
        "    rated_capacity_VA=6000 model=Rack-6 firmware=1.1",
        "    Mains redundancy group Input pair health=Warning",
        "      declared member /redfish/v1/PowerEquipment/site/Rack/B/Inputs/A",
        "      declared member /redfish/v1/PowerEquipment/site/Rack/B/Inputs/B",
        "    Power distribution redundancy group Backup unit health=OK",
        "      declared member /redfish/v1/PowerEquipment/site/Rack/B",
        "      declared member /redfish/v1/PowerEquipment/site/Rack/A",
        "    Power distribution metrics /redfish/v1/PowerEquipment/site/Rack/B/Telemetry/live",
        "      measured_W=5400 apparent_VA=5800 load_percent=82.5 energy_kWh=1 lifetime_kWh=13 temperature_C=31.2",
        'failed to retrieve some items: [{"link":"/redfish/v1/PowerEquipment/site/Rack/B/Inputs/unavailable","error":"HTTP 404"}]',
        "    Circuit /redfish/v1/PowerEquipment/site/Rack/B/Inputs/B collection=Mains type=Mains health=Warning",
        "      nominal_voltage=AC200To240V nominal_frequency_Hz=50 rated_current_A=16.25",
        "      measured_V=209.5 measured_A=3.25 measured_Hz=49.8 measured_W=640 load_percent=null energy_kWh=1.25",
        "    Circuit /redfish/v1/PowerEquipment/site/Rack/B/Inputs/A collection=Mains type=not reported health=not reported",
        "      nominal_voltage=not reported nominal_frequency_Hz=not reported rated_current_A=null",
        "    Circuit /redfish/v1/PowerEquipment/site/Rack/B/BranchOutputs/B collection=Branches type=Branch health=not reported",
        "      nominal_voltage=AC230V nominal_frequency_Hz=not reported rated_current_A=0",
        "      Declared circuit outlet /redfish/v1/PowerEquipment/site/Rack/B/Receptacles/B",
        "      Declared circuit outlet /redfish/v1/PowerEquipment/site/Rack/B/Receptacles/outside",
        'failed to retrieve some items: [{"link":"/redfish/v1/PowerEquipment/site/Rack/B/Receptacles/unavailable","error":"HTTP 404"}]',
        "    Outlet /redfish/v1/PowerEquipment/site/Rack/B/Receptacles/B receptacle=IEC_60320_C13 voltage_type=AC health=Warning",
        "      nominal_voltage=AC230V phase_wiring=OnePhase3Wire rated_current_A=9.5",
        "      Declared outlet branch /redfish/v1/PowerEquipment/site/Rack/B/BranchOutputs/B",
        "      outlet_measured_V=227.5 measured_A=0 measured_Hz=49.95 measured_W=0 load_percent=null energy_kWh=2.25",
        "    Outlet /redfish/v1/PowerEquipment/site/Rack/B/Receptacles/A receptacle=VendorReceptacle voltage_type=not reported health=not reported",
        "      nominal_voltage=not reported phase_wiring=not reported rated_current_A=null",
        'failed to retrieve some items: [{"link":"/redfish/v1/PowerEquipment/site/Rack/B/OutletGroups/unavailable","error":"HTTP 404"}]',
        "    Outlet group /redfish/v1/PowerEquipment/site/Rack/B/OutletGroups/B type=HardwareDefined health=Warning",
        "      Declared member outlet /redfish/v1/PowerEquipment/site/Rack/B/Receptacles/B",
        "      Declared member outlet /redfish/v1/PowerEquipment/site/Rack/B/Receptacles/A",
        "      Declared member outlet group /redfish/v1/PowerEquipment/site/Rack/B/OutletGroups/outside",
        "    Outlet group /redfish/v1/PowerEquipment/site/Rack/B/OutletGroups/A type=UserDefined health=not reported",
        "  Power distribution /redfish/v1/PowerEquipment/site/Rack/A collection=RackPDUs type=not reported health=not reported",
        "    rated_capacity_VA=null model=not reported firmware=not reported",
        "  Power distribution /redfish/v1/PowerEquipment/site/Floor/B collection=FloorPDUs type=FloorPDU health=not reported",
        "    rated_capacity_VA=0 model=not reported firmware=not reported",
        'failed to retrieve some items: [{"link":"/redfish/v1/PowerEquipment/site/Floor/B/FeederOutputs/unavailable","error":"HTTP 404"}]',
        "    Circuit /redfish/v1/PowerEquipment/site/Floor/B/FeederOutputs/B collection=Feeders type=Feeder health=OK",
        "      nominal_voltage=AC400V nominal_frequency_Hz=not reported rated_current_A=63",
        "    Circuit /redfish/v1/PowerEquipment/site/Floor/B/FeederOutputs/A collection=Feeders type=not reported health=not reported",
        "      nominal_voltage=not reported nominal_frequency_Hz=not reported rated_current_A=null",
        "    Circuit /redfish/v1/PowerEquipment/site/Floor/B/AuxiliaryOutputs/B collection=Subfeeds type=Subfeed health=not reported",
        "      nominal_voltage=AC230V nominal_frequency_Hz=not reported rated_current_A=0",
        'failed to retrieve some items: [{"link":"/redfish/v1/PowerEquipment/site/Shelves/unavailable","error":"HTTP 404"}]',
        "  Power distribution /redfish/v1/PowerEquipment/site/Shelves/B collection=PowerShelves type=PowerShelf health=not reported",
        "    rated_capacity_VA=12000 model=not reported firmware=not reported",
        "  Power distribution /redfish/v1/PowerEquipment/site/Shelves/A collection=PowerShelves type=not reported health=not reported",
        "    rated_capacity_VA=null model=not reported firmware=not reported",
        "  Power distribution /redfish/v1/PowerEquipment/site/Buses/B collection=ElectricalBuses type=Bus health=not reported",
        "    rated_capacity_VA=0 model=not reported firmware=not reported",
        "  Power distribution /redfish/v1/PowerEquipment/site/Switches/B collection=Switchgear type=Switchgear health=not reported",
        "    rated_capacity_VA=not reported model=not reported firmware=not reported",
        "  Power distribution /redfish/v1/PowerEquipment/site/Transfer/B collection=TransferSwitches type=AutomaticTransferSwitch health=not reported",
        "    rated_capacity_VA=not reported model=not reported firmware=not reported",
    ]
    if "\n".join(power_equipment) + "\n" not in output:
        raise SystemExit("Unexpected service power equipment summary or collection declarations")
    registry_locators = [
        'failed to retrieve some items: [{"link":"/redfish/v1/Registries/catalog/unavailable","error":"HTTP 404"}]',
        'Registry locator /redfish/v1/Registries/catalog/Base registry=Base.1.20 languages=["en-US","zh-Hans"]',
        "  language=en-US colocated_uri=/redfish/v1/RegistryFiles/Base.en.json publication_uri=https://registry.example.invalid/public/Base.en.json archive_uri=not reported archive_file=not reported",
        "  language=zh-Hans colocated_uri=not reported publication_uri=not reported archive_uri=/redfish/v1/RegistryFiles/Base-locales.zip archive_file=Base.zh-Hans.json",
        "Registry locator /redfish/v1/Registries/catalog/DemoOps registry=Acme.Operations.2.3 languages=[]",
    ]
    if "\n".join(registry_locators) + "\n" not in output:
        raise SystemExit("Unexpected registry locator metadata or location ordering")
    root_storage = [
        'Root storage: failed to retrieve some items: [{"link":"/redfish/v1/Storage/catalog/unavailable","error":"HTTP 404"}]',
        "Root storage subsystem /redfish/v1/Storage/catalog/B health=OK rollup=Warning state=not reported",
        "  Root storage volume /redfish/v1/Storage/catalog/B/Luns/current/public raid=RAID5 capacity_bytes=3221225472",
        '    Root volume member drives: failed to retrieve some items: [{"link":"/redfish/v1/Chassis/root-array/Drives/member-unavailable","error":"HTTP 404"}]',
        "    Root volume member /redfish/v1/Chassis/root-array/Drives/B block_bytes=4096 capacity_bytes=2147483648",
        "    Root volume member /redfish/v1/Chassis/root-array/Drives/A block_bytes=4096 capacity_bytes=2147483648",
        "    Root volume spare /redfish/v1/Chassis/root-array/Drives/S block_bytes=4096 capacity_bytes=2147483648",
        "Root storage subsystem /redfish/v1/Storage/catalog/A health=Warning rollup=null state=not reported",
    ]
    if (
        [line for line in output.splitlines() if line.startswith(("Root storage", "  Root storage", "    Root volume"))] != root_storage
        or "unrequested-array-drive" in output
    ):
        raise SystemExit("Unexpected root storage, declared volume or drive roles")
    storage_services = [
        'failed to retrieve some items: [{"link":"/redfish/v1/StorageServices/catalog/unavailable","error":"HTTP 404"}]',
        "Storage service /redfish/v1/StorageServices/catalog/B health=OK health_rollup=Warning",
        "  declared_drives=/redfish/v1/StorageServices/catalog/B/Media declared_storage_pools=/redfish/v1/StorageServices/catalog/B/Pools declared_volumes=/redfish/v1/StorageServices/catalog/B/Exports",
        "  Service default class /redfish/v1/StorageServices/catalog/B/Policy/options/current version=01.02.000",
        "  Service class /redfish/v1/StorageServices/catalog/B/Policy/options/other version=09.0.0",
        "  Service class /redfish/v1/StorageServices/catalog/B/Policy/options/current version=01.02.000",
        "  Service spare resource set /redfish/v1/StorageServices/catalog/B/SpareProfile/present online=true type=Drive provision=PT00H02M replenish=not reported",
        "  Service file system /redfish/v1/StorageServices/catalog/B/Files/Inventory/demofs block_bytes=4096",
        "    cluster_bytes=65536 max_filename_bytes=255 case_preserved=true case_sensitive=false",
        '    access_capabilities=["Read",null,"Append"] character_code_sets=["UTF_8","Unicode",null]',
        "    data allocated_bytes=9007199254740993 consumed_bytes=0 guaranteed_bytes=not reported provisioned_bytes=not reported",
        "    remaining_data allocated_bytes=9007199254740993 consumed_bytes=not reported guaranteed_bytes=not reported provisioned_bytes=not reported",
        "    remaining_capacity_percent=100",
        "    low_space_warning_thresholds_percent=[15,null,5]",
        "    capacity_sources_reported_count=3",
        "    capacity_sources_inline=2",
        "      Capacity source[0] provided_capacity=reported",
        "        data allocated_bytes=9007199254740993 consumed_bytes=0 guaranteed_bytes=not reported provisioned_bytes=not reported",
        "        metadata null",
        "        snapshot not reported",
        "      Capacity source[1] provided_capacity=reported",
        "        data not reported",
        "        metadata not reported",
        "        snapshot allocated_bytes=8192 consumed_bytes=not reported guaranteed_bytes=not reported provisioned_bytes=not reported",
        "    replication_enabled=false replica_targets_reported_count=2",
        '    Declared replica target "/redfish/v1/StorageServices/catalog/B/Files/Inventory/unrequested-replica"',
        '    Declared replica target "https://replica.example.invalid/redfish/v1/StorageServices/target/FileSystems/demofs"',
        "    File system class of service /redfish/v1/StorageServices/catalog/B/Files/Inventory/Policies/assigned version=00.07.02",
        "    File system metrics /redfish/v1/StorageServices/catalog/B/Files/Inventory/demofs/Telemetry/current",
        "      compression_saved_bytes=0 dedup_saved_bytes=9007199254740993 thin_provisioning_saved_bytes=null",
        "      io_reads=0 io_written_KiB=33 write_time=PT0.003S",
        "  Service storage metrics /redfish/v1/StorageServices/catalog/B/Telemetry/current",
        "    compression_saved_bytes=0 dedup_saved_bytes=32768 thin_provisioning_saved_bytes=null",
        "    io_read_KiB=3072 io_writes=16 non_io_requests=null write_time=PT3.25S",
        'failed to retrieve some items: [{"link":"/redfish/v1/StorageServices/catalog/B/Media/unavailable","error":"HTTP 404"}]',
        "  Service drive /redfish/v1/StorageServices/catalog/B/Media/disk0 capacity_bytes=1073741824 block_bytes=4096 protocol=NVMe media=SSD",
        "    Drive /redfish/v1/StorageServices/catalog/B/Media/disk0 encryption_ability=SelfEncryptingDrive encryption_status=Unlocked",
        "  Service drive /redfish/v1/StorageServices/catalog/B/Media/disk1 capacity_bytes=null block_bytes=not reported protocol=not reported media=not reported",
        "  Service volume /redfish/v1/StorageServices/catalog/B/Exports/disk0 capacity_bytes=536870912 raid=RAID1 volume_type=Mirrored",
        "    block_bytes=4096 max_block_bytes=8192 strip_bytes=not reported optimum_io_bytes=32768",
        '    encrypted=true encryption_types=["NativeDriveEncryption"]',
        "    volume_capacity thin_provisioned=false",
        "      data allocated_bytes=536870912 consumed_bytes=268435456 guaranteed_bytes=not reported provisioned_bytes=not reported",
        "      metadata null",
        "      snapshot allocated_bytes=0 consumed_bytes=not reported guaranteed_bytes=not reported provisioned_bytes=not reported",
        "    remaining_capacity_percent=50",
        "    low_space_warning_thresholds_percent=[10,5,0]",
        "    namespace_id=0x0000000A namespace_type=Block legacy_namespace_type=not reported nvme_version=2.0c shareable=false",
        "    active_lba_data_bytes=4096 active_lba_metadata_bytes=0",
        '    formatted_lba_size_code=0x03 number_lba_formats=4 supported_lba_formats=["LBAFormat3",null,"LBAFormat0"]',
        "    namespace_supports_atomic_transaction_size=true deallocated_or_unwritten_lb_error=false io_performance_hints=null nguid_reuse=false thin_provisioning=true",
        "    Declared providing pool /redfish/v1/StorageServices/catalog/B/Pools/B",
        "    Volume class of service /redfish/v1/StorageServices/catalog/B/Exports/Policy/assigned version=00.08.03",
        "    replication_enabled=true replica_targets_reported_count=1",
        '    Declared replica target "/redfish/v1/StorageServices/catalog/B/Exports/unrequested-replica"',
        '    remote_replica_targets=["https://replica.example.invalid/redfish/v1/StorageServices/target/Volumes/disk0",null]',
        "    read_cache_policy=ReadAhead write_cache_policy=WriteThrough write_cache_state=null write_hole_protection_policy=Off",
        "    capacity_sources_reported_count=1",
        "    capacity_sources_inline=1",
        "      Capacity source[0] provided_capacity=reported",
        "        data allocated_bytes=536870912 consumed_bytes=not reported guaranteed_bytes=not reported provisioned_bytes=not reported",
        "        metadata not reported",
        "        snapshot not reported",
        'failed to retrieve some items: [{"link":"/redfish/v1/StorageServices/catalog/B/Pools/unavailable","error":"HTTP 404"}]',
        "  Storage pool /redfish/v1/StorageServices/catalog/B/Pools/B health=Warning",
        "    thin_provisioned=false",
        "    data allocated_bytes=1073741824 consumed_bytes=536870912 guaranteed_bytes=0 provisioned_bytes=null",
        "    metadata allocated_bytes=not reported consumed_bytes=32 guaranteed_bytes=not reported provisioned_bytes=not reported",
        "    snapshot null",
        "    remaining_capacity_percent=50",
        "    low_space_warning_thresholds_percent=[20,10]",
        "    replication_enabled=true recoverable_capacity_source_count=0",
        "    capacity_sources_reported_count=1",
        "    capacity_sources_inline=1",
        "      Capacity source[0] provided_capacity=reported",
        "        data allocated_bytes=1073741824 consumed_bytes=536870912 guaranteed_bytes=not reported provisioned_bytes=not reported",
        "        metadata not reported",
        "        snapshot not reported",
        "    Pool metrics /redfish/v1/StorageServices/catalog/B/Pools/B/Telemetry/live",
        "      lifetime_correctable_reads=3 lifetime_correctable_writes=0 lifetime_uncorrectable_reads=null lifetime_uncorrectable_writes=not reported",
        "      compression_saved_bytes=1024 dedup_saved_bytes=64 thin_provisioning_saved_bytes=0",
        "      io_reads=8 io_writes=0 non_io_requests=null read_hits=2 write_hits=0",
        "      io_read_KiB=1024 io_written_KiB=0 read_time=PT1H3.125S write_time=PT0S non_io_time=not reported",
        "    declared_allocated_volumes=/redfish/v1/StorageServices/catalog/B/Pools/B/Allocated",
        'failed to retrieve some items: [{"link":"/redfish/v1/StorageServices/catalog/B/Pools/B/Allocated/unavailable","error":"HTTP 404"}]',
        "    Allocated volume /redfish/v1/StorageServices/catalog/B/Exports/disk0 capacity_bytes=536870912 raid=RAID1 volume_type=Mirrored",
        "    Allocated volume /redfish/v1/StorageServices/catalog/B/Pools/B/Allocated/disk1 capacity_bytes=null raid=not reported volume_type=VendorLayout",
        "  Storage pool /redfish/v1/StorageServices/catalog/B/Pools/A health=not reported",
        "    capacity null",
        "    remaining_capacity_percent=null",
        "    declared_allocated_volumes=null",
        "Storage service /redfish/v1/StorageServices/catalog/A health=Warning health_rollup=not reported",
        "  declared_drives=not reported declared_storage_pools=null declared_volumes=not reported",
    ]
    if (
        "\n".join(storage_services) + "\n" not in output
        or "unreported-file-share-location" in output
        or "unused-file-class-protection-detail" in output
        or "unrequested-volume-class-detail" in output
    ):
        raise SystemExit("Unexpected Swordfish storage service metadata or ordering")
    event_service = [
        "Event service /redfish/v1/EventService enabled=false retry_attempts=0 retry_interval_s=15 health=Warning",
        '  formats=["Event",null,"MetricReport"] registries=["Base","DemoOps"] resource_types=["Chassis","Sensor"]',
        "  declared_event_stream=/redfish/v1/EventService/Events",
    ]
    if "\n".join(event_service) + "\n" not in output:
        raise SystemExit("Unexpected event service capabilities or declared stream URI")
    job_service = [
        "Job service /redfish/v1/JobService enabled=false time=2026-01-06T10:01:02+08:00 validation_policy=Manual health=Warning",
        "  declared_jobs=/redfish/v1/JobService/History/current",
        'failed to retrieve some items: [{"link":"/redfish/v1/JobService/History/current/unavailable","error":"HTTP 404"}]',
        "  Job /redfish/v1/JobService/History/current/B id=B state=Running status=Warning percent_complete=0",
        "    started=2026-01-06T10:00:00Z ended=not reported",
        "  Job /redfish/v1/JobService/History/current/A id=A state=Completed status=OK percent_complete=null",
        "    started=2026-01-06T09:00:00Z ended=2026-01-06T09:05:00Z",
        "  Job /redfish/v1/JobService/History/current/C id=C state=VendorWaiting status=null percent_complete=not reported",
        "    started=not reported ended=not reported",
    ]
    if "\n".join(job_service) + "\n" not in output:
        raise SystemExit("Unexpected job service metadata or existing job status inventory")
    if any(f"synthetic-{field}-not-for-output" in output for field in ("parameter", "message", "header", "payload")):
        raise SystemExit("Unexpected raw job details in inventory output")
    telemetry_service = [
        "Telemetry service /redfish/v1/TelemetryService enabled=false min_collection_interval=PT5.25S max_reports=8 health=Warning",
        "  declared_metric_reports=/redfish/v1/TelemetryService/Archive/current declared_metric_report_definitions=/redfish/v1/TelemetryService/Policy/definitions",
        "  Inline metric report /redfish/v1/TelemetryService/Archive/current/B report_timestamp=2026-01-06T10:00:00Z declared_definition=/redfish/v1/TelemetryService/Policy/definitions/d1",
        '    metric=counter value="9007199254740993" sample_timestamp=2026-01-06T09:02:00Z property=/redfish/v1/Chassis/rack/Sensors/flow#/Reading',
        '    metric=counter value="9007199254740992" sample_timestamp=2026-01-06T09:00:00Z property=/redfish/v1/Chassis/rack/Sensors/flow#/Reading',
        '    metric=null-text value="null" sample_timestamp=2026-01-06T09:01:00Z property=not reported',
        "    metric=json-null value=null sample_timestamp=null property=not reported",
        "    metric=not-reported value=not reported sample_timestamp=not reported property=not reported",
        '    metric=reported-id value="21.5" sample_timestamp=not reported property=/redfish/v1/Chassis/rack/Sensors/flow#/Reading',
        "      Declared legacy metric definition /redfish/v1/TelemetryService/MetricCatalog/legacy/source",
        "  Declared metric report /redfish/v1/TelemetryService/Archive/current/unclassified inline report not supplied",
        "  Inline metric report /redfish/v1/TelemetryService/Archive/current/A report_timestamp=null declared_definition=not reported",
        'failed to retrieve some items: [{"link":"/redfish/v1/TelemetryService/Policy/definitions/unavailable","error":"HTTP 404"}]',
        "  Metric report definition /redfish/v1/TelemetryService/Policy/definitions/d1 mode=Periodic enabled=false health=OK",
        "    recurrence_interval=PT5.25S max_occurrences=0 report_updates=AppendStopsWhenFull timespan=PT10M declared_report=/redfish/v1/TelemetryService/Archive/current/B",
        "  Metric report definition /redfish/v1/TelemetryService/Policy/definitions/request mode=OnRequest enabled=null health=not reported",
        "    recurrence_interval=null max_occurrences=null report_updates=not reported timespan=not reported declared_report=/redfish/v1/TelemetryService/Archive/current/unclassified",
        'failed to retrieve some items: [{"link":"/redfish/v1/TelemetryService/MetricCatalog/current/unavailable","error":"HTTP 404"}]',
        "  Metric definition /redfish/v1/TelemetryService/MetricCatalog/current/temperature type=Gauge data_type=Decimal units=Cel implementation=Calculated",
        "    linear=false precision=0 physical_context=Intake sensing_interval=PT0.5S",
        "  Metric definition /redfish/v1/TelemetryService/MetricCatalog/current/state type=Discrete data_type=Enumeration units=null implementation=VendorMeter",
        "    linear=not reported precision=null physical_context=not reported sensing_interval=not reported",
    ]
    if "\n".join(telemetry_service) + "\n" not in output:
        raise SystemExit("Unexpected telemetry capabilities or ordered existing report values")
    topology = [
        "  Declared contained cooling unit /redfish/v1/ThermalEquipment/plant/LiquidModules/B snapshot type=CDU health=OK",
        "  Declared contained cooling unit /redfish/v1/ThermalEquipment/plant/LiquidModules/unavailable HTTP 404",
        "  Declared contained cooling unit /redfish/v1/ThermalEquipment/plant/Unlisted/B outside this cooling unit snapshot",
    ]
    if "\n".join(topology) + "\n" not in output or output.count(topology[0] + "\n") != 2:
        raise SystemExit("Unexpected chassis cooling unit snapshot associations")
    pcie_chain = [
        "  PCIe device /redfish/v1/Chassis/rack/PCIeDevices/card",
        "    PCIe slot label=SLOT 1 device_state=Enabled type=FullLength max_generation=Gen5 max_lanes=16 lane_splitting=Bifurcated hot_pluggable=false",
        "    PCIe connection negotiated_generation=Gen4 lanes_in_use=8",
        "    PCIe device environment /redfish/v1/Chassis/rack/PCIeDevices/card/Telemetry/environment",
        "      device_C=46.25 power_W=14.5",
        "    Connected PCIe port /redfish/v1/Fabrics/pcie/Switches/root/Ports/0 link=LinkUp speed_Gbps=32",
        "      PCIe port counters /redfish/v1/Fabrics/pcie/Switches/root/Ports/0/Telemetry/wire",
        "        read_tlp_bytes=4096 read_tlps=16 write_tlp_bytes=1024 write_tlps=12 completion_tlp_bytes=256 completion_tlps=7",
        "        completion_credit_drops=0 non_posted_credit_drops=null tag_unavailable_drops=1",
        "        correctable_errors=11 non_fatal_errors=0 fatal_errors=null",
        "        bad_dllps=2 bad_tlps=1 credit_timeouts=0 recovery_transitions=1",
        "        nak_received=3 nak_sent=2 replays=9 replay_rollovers=0 unsupported_requests=not reported",
        "    PCIe function /redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0",
        "      Declared network device function /redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/0",
        "      Declared network device function /redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/1",
        'failed to retrieve some items: [{"link":"/redfish/v1/Chassis/rack/Drives/unavailable","error":"HTTP 404"}]',
        "      drive /redfish/v1/Chassis/rack/Drives/disk1 block_bytes=4096",
        "      drive /redfish/v1/Chassis/rack/Drives/disk0 block_bytes=4096",
        "  PCIe assembly /redfish/v1/Chassis/rack/PCIeDevices/card/Parts/catalog reported_count=1",
        "    Part member=0 model=Demo PCIe card part_number=DEMO-PCIE-FRU sku=not reported health=not reported",
        "  PCIe device /redfish/v1/Chassis/rack/PCIeDevices/empty-slot",
        "    PCIe slot label=SLOT 2 device_state=Absent type=LowProfile max_generation=Gen4 max_lanes=8 lane_splitting=not reported hot_pluggable=null",
    ]
    if "\n".join(pcie_chain) + "\n" not in output:
        raise SystemExit("Unexpected PCIe device, function, or associated drive order")
    systems_storage = "/redfish/v1/Systems/node/Storage"
    drives = "/redfish/v1/Chassis/rack/Drives"
    storage_inventory = [
        f'failed to retrieve some items: [{{"link":"{systems_storage}/unavailable","error":"HTTP 404"}}]',
        f"  Storage {systems_storage}/shelf",
        f'    subsystem controllers: failed to retrieve some items: [{{"link":"{systems_storage}/shelf/Modules/unavailable","error":"HTTP 404"}}]',
        f"    Subsystem controller {systems_storage}/shelf/Modules/B model=Shelf B firmware=02.01",
        f"    Subsystem controller {systems_storage}/shelf/Modules/A model=Shelf A firmware=01.08",
        'failed to retrieve some items: [{"link":"/redfish/v1/Chassis/rack/Drives/bay3","error":"HTTP 404"}]',
        "    direct drive /redfish/v1/Chassis/rack/Drives/bay2 block_bytes=512",
        "    direct drive /redfish/v1/Chassis/rack/Drives/bay1 block_bytes=4096",
        f"  Storage {systems_storage}/array",
        "    Declared storage enclosure /redfish/v1/Chassis/rack",
        "    Declared hosting storage system /redfish/v1/StorageSystems/catalog/host",
        "    Subsystem metrics /redfish/v1/Systems/node/Storage/array/Telemetry/current",
        "      compression_saved_bytes=16384 dedup_saved_bytes=0 thin_provisioning_saved_bytes=null",
        "      io_reads=55 io_writes=0 io_read_KiB=128 read_time=PT2S",
        "    Volume /redfish/v1/Systems/node/Storage/array/Volumes/data RAID1",
        "      block_bytes=4096 max_block_bytes=null strip_bytes=not reported optimum_io_bytes=65536",
        "      ana_group_id=7",
        "      encrypted=false encryption_types=[]",
        "      Declared providing pool /redfish/v1/Systems/node/Storage/array/Pools/B",
        "      replication_enabled=false replica_targets_reported_count=0",
        "      remote_replica_targets=null",
        "      read_cache_policy=AdaptiveReadAhead write_cache_policy=ProtectedWriteBack write_cache_state=Degraded write_hole_protection_policy=Journaling",
        "      volume_operations_reported=2",
        "        operation[0] type=Rebuild legacy_name=Legacy reported name percent_complete=0",
        "        operation[1] type=not reported legacy_name=Old reported scrub percent_complete=null",
        "      capacity_sources_reported_count=2",
        "      capacity_sources_inline=1",
        "        Capacity source[0] provided_capacity=reported",
        "          data not reported",
        "          metadata not reported",
        "          snapshot allocated_bytes=0 consumed_bytes=null guaranteed_bytes=not reported provisioned_bytes=not reported",
        "      Volume metrics /redfish/v1/Systems/node/Storage/array/Volumes/data/Telemetry/measurements",
        "        lifetime_correctable_reads=4 lifetime_correctable_writes=0 lifetime_uncorrectable_reads=null lifetime_uncorrectable_writes=1",
        "        compression_saved_bytes=null dedup_saved_bytes=8192 thin_provisioning_saved_bytes=not reported",
        "        io_reads=11 io_writes=0 io_read_KiB=1024 io_written_KiB=not reported read_time=PT1.5S",
        "      member /redfish/v1/Chassis/rack/Drives/disk0 block_bytes=4096 capacity_bytes=1073741824",
        "      member /redfish/v1/Chassis/rack/Drives/disk1 block_bytes=4096 capacity_bytes=1073741824",
        "      spare /redfish/v1/Chassis/rack/Drives/spare block_bytes=4096 capacity_bytes=1073741824",
        "      controller Demo controller firmware=2.1",
        f"    Volume {systems_storage}/array/Volumes/raid5-member-404 RAID5",
        f'      member drives: failed to retrieve some items: [{{"link":"{drives}/raid5-a-m1","error":"HTTP 404"}}]',
        f"      member {drives}/raid5-a-m3 block_bytes=4096 capacity_bytes=1073741824",
        f"      member {drives}/raid5-a-m2 block_bytes=4096 capacity_bytes=1073741824",
        f"      spare {drives}/raid5-a-s1 block_bytes=4096 capacity_bytes=1073741824",
        f"    Volume {systems_storage}/array/Volumes/raid5-spare-404 RAID5",
        f"      member {drives}/raid5-b-m2 block_bytes=4096 capacity_bytes=2147483648",
        f"      member {drives}/raid5-b-m3 block_bytes=4096 capacity_bytes=2147483648",
        f"      member {drives}/raid5-b-m1 block_bytes=4096 capacity_bytes=2147483648",
        f'      dedicated spare drives: failed to retrieve some items: [{{"link":"{drives}/raid5-b-s1","error":"HTTP 404"}}]',
        f"      spare {drives}/raid5-b-s2 block_bytes=4096 capacity_bytes=2147483648",
        "    Subsystem pool /redfish/v1/Systems/node/Storage/array/Pools/B health=OK",
        "      data allocated_bytes=3221225472 consumed_bytes=1073741824 guaranteed_bytes=not reported provisioned_bytes=not reported",
        "      Declared pool dedicated spare /redfish/v1/Chassis/rack/Drives/pool-spare",
        "      Declared owning storage /redfish/v1/Systems/node/Storage/array",
        "      Allocated pool /redfish/v1/Systems/node/Storage/array/Pools/B/Allocation/current/thin health=OK",
        "        data allocated_bytes=9007199254740993 consumed_bytes=not reported guaranteed_bytes=not reported provisioned_bytes=not reported",
        "      Spare resource set /redfish/v1/Systems/node/Storage/array/Spares/sets/B online=false type=Drive provision=PT0S replenish=PT2H",
        "      Spare resource set /redfish/v1/Systems/node/Storage/array/Spares/sets/A online=null type=VendorSpare provision=null replenish=not reported",
        "      Storage class of service /redfish/v1/Systems/node/Storage/array/Pools/B/Policy/options/balanced version=01.02.003",
        "      remaining_capacity_percent=67",
        "      replication_enabled=null recoverable_capacity_source_count=3",
        "      capacity_sources_reported_count=2",
        "      capacity_sources_inline=1",
        "        Capacity source[0] provided_capacity=reported",
        "          data not reported",
        "          metadata allocated_bytes=not reported consumed_bytes=not reported guaranteed_bytes=0 provisioned_bytes=not reported",
        "          snapshot not reported",
    ]
    if (
        "\n".join(storage_inventory) + "\n" not in output
        or "unreported-storage-location-sentinel" in output
        or "unrequested-volume-operation-details" in output
        or "unused-class-policy-detail" in output
    ):
        raise SystemExit("Unexpected storage order, failure URI or disk and RAID associations")
    placement = [
        line for line in output.splitlines()
        if line.startswith("Drive ") and (" declared chassis " in line or " declared storage subsystem " in line)
    ]
    if placement != [
        f"Drive {drives}/disk0 declared chassis /redfish/v1/Chassis/rack",
        f"Drive {drives}/disk0 declared storage subsystem {systems_storage}/array",
    ]:
        raise SystemExit("Unexpected drive enclosure or storage-subsystem declaration")
    physical_encryption = [
        line for line in output.splitlines()
        if line.startswith("Drive ") and " encryption_ability=" in line
    ]
    if physical_encryption != [
        f"Drive {drives}/disk0 encryption_ability=Other encryption_status=Unecrypted",
    ]:
        raise SystemExit("Unexpected physical drive encryption observations")
    reported_drive_spares = [
        line for line in output.splitlines()
        if line.startswith("Drive ") and " hot_spare_type=" in line
    ]
    if sorted(reported_drive_spares) != sorted([
        f"Drive {drives}/disk0 hot_spare_type=None status_indicator=OK",
        f"Drive {drives}/spare hot_spare_type=Dedicated status_indicator=Hotspare",
    ]):
        raise SystemExit("Unexpected reported physical drive hot-spare observations")
    drive_operations = [
        f"Drive {drives}/disk0 operations_reported=2",
        "  operation[0] type=Rebuild legacy_name=not reported percent_complete=0",
        "  operation[1] type=not reported legacy_name=Legacy verify percent_complete=null",
    ]
    if (
        "\n".join(drive_operations) + "\n" not in output
        or "unrequested-drive-rebuild" in output
    ):
        raise SystemExit("Unexpected physical drive operation observations")
    drive_pools = [line for line in output.splitlines() if line.startswith("Drive ") and " declared storage pool " in line]
    if drive_pools != [f"Drive {drives}/disk0 declared storage pool {systems_storage}/array/Pools/B"]:
        raise SystemExit("Unexpected drive pool membership")
    drive_functions = [
        line for line in output.splitlines()
        if line.startswith("Declared drive ") and (" PCIe function " in line or " network function " in line)
    ]
    if drive_functions != [
        f"Declared drive {drives}/disk0 PCIe function /redfish/v1/Chassis/rack/PCIeDevices/card/PCIeFunctions/0",
        f"Declared drive {drives}/disk0 network function /redfish/v1/Chassis/rack/NetworkAdapters/0/Functions/1",
    ]:
        raise SystemExit("Unexpected independent drive function declarations")
    firmware = [
        line for line in output.splitlines()
        if (line.startswith("Drive ") and " active firmware " in line)
        or (line.startswith("Declared drive ") and " applicable firmware " in line)
    ]
    if firmware != [
        f"Drive {drives}/disk0 active firmware /redfish/v1/UpdateService/FirmwareInventory/disk-current version=01.02 updateable=false",
        f"Declared drive {drives}/disk0 applicable firmware /redfish/v1/UpdateService/FirmwareInventory/disk-available",
    ] or "unused-firmware-download" in output:
        raise SystemExit("Unexpected active firmware, applicable metadata or payload URL output")
    drive_metrics = [
        f"Drive metrics {drives}/disk0 via {drives}/disk0/Telemetry/counters",
        f"Drive metrics {drives}/bay1 HTTP 404",
    ]
    observed = [line for line in output.splitlines() if line.startswith("Drive metrics ")]
    counter_lines = [
        drive_metrics[0],
        "  read_KiB=204800 write_KiB=102400 power_on_hours=341.5",
        "  bad_blocks=0 correctable_read_errors=7 uncorrectable_write_errors=null",
        "  NVMe SMART percent_used=112.5 available_spare_percent=7.5 media_errors=0",
    ]
    if observed != drive_metrics or "\n".join(counter_lines) not in output:
        raise SystemExit("Unexpected drive metrics, counters or duplicate reads by drive URI")
    controller = "/redfish/v1/Systems/node/Storage/array/Controllers/primary"
    capability_line = f'Controller {controller} controller_protocols=["PCIe"] device_protocols=["SAS","SATA"] raid_types=["RAID1",null,"RAID5"]'
    if output.splitlines().count(capability_line) != 1:
        raise SystemExit("Unexpected storage controller capability observations")
    cache_line = f"Controller {controller} cache_total_MiB=2048 cache_persistent_MiB=0 cache_health=Warning"
    if output.splitlines().count(cache_line) != 1:
        raise SystemExit("Unexpected storage controller cache observations")
    rates_line = f"Controller {controller} consistency_check_rate_percent=0 rebuild_rate_percent=35 transformation_rate_percent=null"
    if output.splitlines().count(rates_line) != 1:
        raise SystemExit("Unexpected storage controller rate observations")
    controller_nvme_line = f"Controller {controller} nvme_type=IO nvme_version=2.0c submission_queues=8 completion_queues=4 max_queue_size_index=63"
    if output.splitlines().count(controller_nvme_line) != 1:
        raise SystemExit("Unexpected NVMe controller queue observations")
    controller_placement = [
        f"Controller {controller} max_attached_namespaces=64",
        f"Controller {controller} reports_namespace_granularity=true supports_nvm_sets=false supports_endurance_groups=true",
    ]
    if "\n".join(controller_placement) + "\n" not in output:
        raise SystemExit("Unexpected NVMe controller placement capability observations")
    controller_ana = [
        f"Controller {controller} nvme_ana_reported=3",
        f"  ana[0] state=Optimized declared_volume={systems_storage}/array/Volumes/data",
        "  ana[1]=null",
        f"  ana[2] state=NonOptimized declared_volume={systems_storage}/array/Volumes/data",
    ]
    if "\n".join(controller_ana) + "\n" not in output:
        raise SystemExit("Unexpected ordered NVMe controller ANA observations")
    controller_metrics = [
        f"Controller metrics {controller} via {controller}/Telemetry/errors",
        "  correctable_ECC=19 uncorrectable_ECC=0",
        "  correctable_parity=2 uncorrectable_parity=null state_changes=3",
        "  NVMe SMART percent_used=2 available_spare_percent=99 media_errors=3",
    ]
    if output.count(controller_metrics[0]) != 1 or "\n".join(controller_metrics) not in output:
        raise SystemExit("Unexpected controller counters or duplicate metrics report")
    for head, readings in [
        ("    CPU environment /redfish/v1/Systems/node/Processors/cpu0/Telemetry/environment",
         "      temperature_C=57.25 total_W=123.25"),
        ("    DIMM environment /redfish/v1/Systems/node/Memory/dimm0/Telemetry/environment",
         "      temperature_C=46.5 total_W=5.25"),
        (f"Drive environment {drives}/disk0/Telemetry/environment",
         "  temperature_C=33.625 total_W=8.125"),
        (f"Controller environment {controller}/Telemetry/environment",
         "  temperature_C=48 total_W=11.5"),
    ]:
        if output.count(head) != 1 or f"{head}\n{readings}\n" not in output:
            raise SystemExit(f"Missing independent environment readings for {head}")
    for head, indent, model, part in [
        ("    CPU assembly /redfish/v1/Systems/node/Processors/cpu0/Parts/catalog", "      ", "Demo CPU package", "DEMO-CPU-FRU"),
        ("    DIMM assembly /redfish/v1/Systems/node/Memory/dimm0/Parts/catalog", "      ", "Demo DIMM board", "DEMO-DIMM-FRU"),
        (f"Drive assembly {drives}/disk0/Parts/catalog", "  ", "Demo drive FRU", "DEMO-DISK-FRU"),
        (f"Controller assembly {controller}/Parts/catalog", "  ", "Demo cache board", "DEMO-CACHE-FRU"),
    ]:
        record = f"{indent}Part member=0 model={model} part_number={part} sku=not reported health=not reported"
        if output.count(head) != 1 or f"{head} reported_count=1\n{record}\n" not in output:
            raise SystemExit(f"Unexpected component assembly for {head}")
    if "/Parts/image" in output:
        raise SystemExit("Inventory printed a component binary image reference")
    for label, uri, model, part in [
        ("PCIe", "/redfish/v1/Chassis/rack/PCIeDevices/card", "Demo PCIe card", "DEMO-PCIE-FRU"),
        ("Network adapter", "/redfish/v1/Chassis/rack/NetworkAdapters/0", "Demo network adapter", "DEMO-NIC-FRU"),
    ]:
        head = f"  {label} assembly {uri}/Parts/catalog reported_count=1"
        record = f"    Part member=0 model={model} part_number={part} sku=not reported health=not reported"
        if output.count(head) != 1 or f"{head}\n{record}\n" not in output:
            raise SystemExit(f"Unexpected PCIe or adapter part catalog for {uri}")
    power_inventory = [
        'failed to retrieve some items: [{"link":"/redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/unavailable","error":"HTTP 404"}]',
        "  PSU B rated_W=1600 health=OK",
        "  PSU A rated_W=750.5 health=Warning",
        "  Power supply group Main health=OK",
        "    /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/A health=Warning",
        "    /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/unavailable HTTP 404",
        "    /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B health=OK",
        "    /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/C not returned by power supply inventory",
    ]
    if "\n".join(power_inventory) + "\n" not in output:
        raise SystemExit("Unexpected power supply inventory or missing member URI")
    fan_inventory = [
        'failed to retrieve some items: [{"link":"/redfish/v1/Chassis/rack/ThermalSubsystem/Fans/unavailable","error":"HTTP 404"}]',
        "  Fan B speed_percent=42.5 health=OK",
        "  Fan A speed_percent=0 health=Warning",
        "  Fan group Exhaust health=OK",
        "    /redfish/v1/Chassis/rack/ThermalSubsystem/Fans/A health=Warning",
        "    /redfish/v1/Chassis/rack/ThermalSubsystem/Fans/unavailable HTTP 404",
        "    /redfish/v1/Chassis/rack/ThermalSubsystem/Fans/B health=OK",
        "  Fan group Intake health=not reported",
        "    /redfish/v1/Chassis/rack/ThermalSubsystem/Fans/C not returned by fan inventory",
    ]
    if "\n".join(fan_inventory) + "\n" not in output:
        raise SystemExit("Unexpected fan inventory or missing member URI")
    bay = "Chassis /redfish/v1/Chassis/bay health=OK"
    shared = "Chassis /redfish/v1/Chassis/shared health=OK"
    rack = "Chassis /redfish/v1/Chassis/rack health=OK"
    node = "  Declared by system /redfish/v1/Systems/node"
    peer = "  Declared by system /redfish/v1/Systems/peer"
    sections = {}
    section = None
    for line in output.splitlines():
        if line.startswith("Chassis "):
            if line in sections:
                raise SystemExit(f"Chassis listed twice: {line}")
            section = sections[line] = []
        elif line.startswith("Historical log "):
            section = None
        elif section is not None:
            section.append(line)
    if list(sections) != [bay, shared, rack]:
        raise SystemExit("Unexpected chassis inventory order")
    sensors = "/redfish/v1/Chassis/rack/Sensors"
    temperature_error = (
        'failed to retrieve some items: [{"link":"' + sensors
        + '/temperature-unavailable","error":"HTTP 404"}]'
    )
    temperatures = [
        line for line in sections[rack]
        if line.startswith("  Temperature ") or (
            line.startswith("failed to retrieve some items:") and f"{sensors}/" in line
        )
    ]
    if (
        [line for line in sections[rack] if line.startswith("  Health rollup=")] != ["  Health rollup=Warning"]
        or temperatures != [
            temperature_error,
            f"  Temperature 23.5 Cel uri={sensors}/inlet",
            f"  Temperature 0 Cel uri={sensors}/cold-plate-zero",
            f"  Temperature not reported Cel uri={sensors}/probe-unreported",
            f"  Temperature null Cel uri={sensors}/probe-null",
        ]
        or output.count(temperature_error) != 1
    ):
        raise SystemExit("Unexpected chassis health rollup, temperature observations or failed sensor URI")
    for header, owners, supplies in [
        (bay, [peer], ["  PSU C rated_W=800 health=OK"]),
        (shared, [node, peer], []),
        (rack, [node], power_inventory[1:3]),
    ]:
        if [line for line in sections[header] if line.startswith("  Declared by system ")] != owners:
            raise SystemExit(f"Incorrect system associations for {header}")
        supply_inventory = [
            line for line in sections[header]
            if line.startswith("  PSU ") and " rated_W=" in line
        ]
        if supply_inventory != supplies:
            raise SystemExit(f"Incorrect power supplies for {header}")
    for header, expected in [
        (bay, []),
        (shared, ["  Declared parent chassis /redfish/v1/Chassis/rack"]),
        (rack, ["  Declared child chassis /redfish/v1/Chassis/shared"]),
    ]:
        placement = [
            line for line in sections[header]
            if line.startswith(("  Declared parent chassis ", "  Declared child chassis "))
        ]
        if placement != expected:
            raise SystemExit(f"Unexpected physical enclosure declarations for {header}")
    for header in (bay, shared, rack):
        systems_in_chassis = [
            line for line in sections[header]
            if line.startswith("  Declared directly contained system ")
        ]
        direct_node = "  Declared directly contained system /redfish/v1/Systems/node"
        if systems_in_chassis != ([direct_node] if header == rack else []):
            raise SystemExit(f"Unexpected directly contained systems for {header}")
    for header in (bay, shared, rack):
        facilities = [line for line in sections[header] if line.startswith("  Declared containing facility ")]
        placed = ["  Declared containing facility /redfish/v1/Facilities/catalog/B"] if header == rack else []
        if facilities != placed:
            raise SystemExit(f"Unexpected declared facility for {header}")
    for header in (bay, shared, rack):
        power_links = [
            line for line in sections[header]
            if line.startswith(("  Declared contained distribution ", "  Declared supplying outlet "))
        ]
        expected = [
            "  Declared contained distribution /redfish/v1/PowerEquipment/site/Rack/B",
            "  Declared supplying outlet /redfish/v1/PowerEquipment/site/Floor/B/ExternalOutlets/0",
        ] if header == rack else []
        if power_links != expected:
            raise SystemExit(f"Unexpected chassis-contained distribution or supplying outlets for {header}")
    for header in (bay, shared, rack):
        component_links = [
            line for line in sections[header]
            if line.startswith(("  Declared direct chassis fan ", "  Declared supplying power supply "))
        ]
        expected = [
            "  Declared direct chassis fan /redfish/v1/Chassis/rack/ThermalSubsystem/Fans/B",
            "  Declared supplying power supply /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B",
        ] if header == shared else []
        if component_links != expected:
            raise SystemExit(f"Unexpected direct fan or supply links for {header}")
    for header in (bay, shared, rack):
        loop_edges = [line for line in sections[header] if line.startswith("  Declared connected cooling loop ")]
        expected = ["  Declared connected cooling loop /redfish/v1/ThermalEquipment/plant/CoolingLoops/B"] if header == rack else []
        if loop_edges != expected:
            raise SystemExit(f"Unexpected linked cooling loops for {header}")
    assembly = [
        "  Assembly /redfish/v1/Chassis/rack/Parts/catalog reported_count=2",
        "    Part member=0 model=Demo system board part_number=DEMO-B-1 sku=DEMO-BOARD-SKU health=OK",
        "    Part member=1 model=Demo backplane part_number=DEMO-BP-1 sku=null health=Warning",
    ]
    if "\n".join(assembly) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected chassis assembly, part order or identification")
    if "/Parts/board-image" in output:
        raise SystemExit("Inventory printed a binary image reference")
    power_budget = [
        "  Power budget /redfish/v1/Chassis/rack/PowerSubsystem",
        "    capacity_W=1500.5 allocated_W=1100.25 requested_W=1300",
        "    state=Enabled health=OK health_rollup=Warning",
    ]
    if "\n".join(power_budget) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected subsystem capacity, allocation, request or health")
    if any(line.startswith("  Power budget ") for header in (bay, shared) for line in sections[header]):
        raise SystemExit("Unexpected power budget without reported fields")
    supply_metrics = [
        "  Power supply metrics B /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B/Telemetry/live",
        "    input_W=632.5 output_W=580.25 temperature_C=42.25 metrics_health=Warning",
        "    rail[0] output_W=486",
        "    rail[1] output_W=0",
        "  Power supply metrics A HTTP 404",
    ]
    if "\n".join(supply_metrics) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected input, output, rail order or metrics failure for power supplies")
    if any(
        line.startswith("  Power supply metrics ")
        for header in (bay, shared)
        for line in sections[header]
    ):
        raise SystemExit("Unexpected power supply metrics without a declared metrics link")
    batteries = "/redfish/v1/Chassis/rack/PowerSubsystem/EnergyStorage"
    battery_inventory = [
        f'failed to retrieve some items: [{{"link":"{batteries}/unavailable","error":"HTTP 404"}}]',
        f"  Battery {batteries}/B charge_state=Charging reported_actual_Wh=81 rated_Wh=96 state_of_health_percent=84.5 health=OK",
        "    Protected memory /redfish/v1/Systems/node/Memory/dimm0: read in this snapshot",
        "    Protected memory /redfish/v1/Systems/node/Memory/outside-snapshot: not observed in this snapshot",
        "    Protected controller /redfish/v1/Systems/node/Storage/array/Controllers/primary: read in this snapshot",
        f"    Battery metrics {batteries}/B/Telemetry/live",
        "      charge_percent=67.5 stored_charge_Ah=5.25 stored_energy_Wh=63 temperature_C=27.75",
        f"    Battery B assembly {batteries}/B/Parts/catalog reported_count=1",
        "      Part member=0 model=Demo battery FRU part_number=DEMO-BATTERY-FRU sku=not reported health=not reported",
        f"  Battery {batteries}/A charge_state=Idle reported_actual_Wh=0 rated_Wh=null state_of_health_percent=not reported health=Warning",
    ]
    if "\n".join(battery_inventory) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected battery order, failure URI, charge state or capacity")
    if any(line.startswith("  Battery ") for header in (bay, shared) for line in sections[header]):
        raise SystemExit("Unexpected energy storage without a declared battery link")
    for head, model, part in [
        ("  PSU B assembly /redfish/v1/Chassis/rack/PowerSubsystem/PowerSupplies/B/Parts/catalog", "Demo PSU FRU", "DEMO-PSU-FRU"),
        ("  Fan B assembly /redfish/v1/Chassis/rack/ThermalSubsystem/Fans/B/Parts/catalog", "Demo fan FRU", "DEMO-FAN-FRU"),
    ]:
        record = f"    Part member=0 model={model} part_number={part} sku=not reported health=not reported"
        if output.count(head) != 1 or f"{head} reported_count=1\n{record}\n" not in "\n".join(sections[rack]):
            raise SystemExit(f"Unexpected power or cooling catalog for {head}")
    filters = "/redfish/v1/Chassis/rack/ThermalSubsystem/LiquidFilters/current"
    filter_inventory = [
        f'failed to retrieve some items: [{{"link":"{filters}/unavailable","error":"HTTP 404"}}]',
        f"  Filter {filters}/B model=Demo coolant filter service_hours=1200.5 rated_hours=5000 pressure_delta_kPa=1.45 health=OK",
        f"  Filter {filters}/A model=Demo inlet filter service_hours=0 rated_hours=null pressure_delta_kPa=not reported health=Warning",
    ]
    if "\n".join(filter_inventory) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected filter order, failure or service and pressure readings")
    pumps = "/redfish/v1/Chassis/rack/ThermalSubsystem/CoolingPumps/current"
    pump_inventory = [
        f'failed to retrieve some items: [{{"link":"{pumps}/unavailable","error":"HTTP 404"}}]',
        f"  Pump {pumps}/B type=Liquid speed_percent=72.5 speed_rpm=1200 inlet_pressure_kPa=156.25 health=OK",
        f"  Pump {pumps}/A type=Compressor speed_percent=0 speed_rpm=not reported inlet_pressure_kPa=null health=Warning",
    ]
    if "\n".join(pump_inventory) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected pump order, failure, or measured speed and pressure")
    heaters = "/redfish/v1/Chassis/rack/ThermalSubsystem/LocalHeaters/current"
    heater_inventory = [
        f'failed to retrieve some items: [{{"link":"{heaters}/unavailable","error":"HTTP 404"}}]',
        f"  Heater {heaters}/B model=Demo CPU heater part_number=DEMO-HEATER-B context=CPU health=OK",
        f"    Heater metrics {heaters}/B/Telemetry/heating",
        "      pre_power_on_s=12 runtime_s=0 power_W=24.75 reported_temperature_count=2",
        f"  Heater {heaters}/A model=Demo board heater part_number=not reported context=SystemBoard health=Warning",
    ]
    if "\n".join(heater_inventory) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected heater order, failure URI or reported metadata")
    leak_summary = [
        "  Leak detection /redfish/v1/Chassis/rack/ThermalSubsystem/Telemetry/leak-status health=Warning",
        "    Leak group Loop return humidity_percent=42.25 reported_detectors=2 health=Warning",
        "      Detector Return sensor state=Critical",
        "      Detector Inlet detector state=Unavailable",
    ]
    if "\n".join(leak_summary) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected leak summary, reported group condition or detector order")
    detectors = "/redfish/v1/Chassis/rack/CoolingSafety/current"
    detector_inventory = [
        f'failed to retrieve some items: [{{"link":"{detectors}/unavailable","error":"HTTP 404"}}]',
        f"  Leak detector {detectors}/return type=Moisture enabled=true state=Warning health=Warning",
        "    measured_A=0.125 measured_V=5",
        f"  Leak detector {detectors}/inlet type=FloatSwitch enabled=false state=Unavailable health=OK",
        "    measured_A=not reported measured_V=null",
    ]
    if "\n".join(detector_inventory) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected independently reported chassis detector states or measurements")
    connectors = "/redfish/v1/Chassis/rack/ThermalSubsystem/LiquidConnections/current"
    coolant_inventory = [
        f'failed to retrieve some items: [{{"link":"{connectors}/unavailable","error":"HTTP 404"}}]',
        f"  Coolant connector {connectors}/B type=Pair loop=Loop demo health=OK",
        "    flow_L_per_min=8.25 delta_C=4.5 delta_kPa=12.75 removed_kW=2.3 valve_position_percent=64.5",
        f"  Coolant connector {connectors}/A type=Return loop=not reported health=Warning",
        "    flow_L_per_min=0 delta_C=null delta_kPa=not reported removed_kW=not reported valve_position_percent=0",
    ]
    if "\n".join(coolant_inventory) not in "\n".join(sections[rack]):
        raise SystemExit("Unexpected coolant connector order or reported readings")
    if "cooling-manager.example.invalid" in output:
        raise SystemExit("Inventory printed a cooling manager URI")
    environment_metrics = [
        "  Environment metrics /redfish/v1/Chassis/rack/Telemetry/environment",
        "    ambient_C=19.75 device_C=26 humidity_percent=40",
        "    total_W=825.5 energy_J=18000 energy_kWh=0.005",
    ]
    for header, expected in [
        (bay, ["  Environment metrics HTTP 404"]),
        (shared, []),
        (rack, environment_metrics),
    ]:
        lines = sections[header]
        metrics = [line for line in lines if line.startswith("  Environment metrics ")]
        if metrics != expected[:1] or "\n".join(expected) not in "\n".join(lines):
            raise SystemExit(f"Unexpected environment metrics for {header}")
    thermal_metrics = [
        "  Thermal metrics /redfish/v1/Chassis/rack/ThermalSubsystem/Telemetry/summary",
        "    intake_C=23.5 exhaust_C=null",
        "    reported_temperature_count=2 airflow_m3_per_min=4.25",
        "    reported_heater_totals pre_power_on_s=32 runtime_s=47",
    ]
    for header, lines in sections.items():
        metrics = [line for line in lines if line.startswith("  Thermal metrics ")]
        if header == rack:
            if metrics != thermal_metrics[:1] or "\n".join(thermal_metrics) not in "\n".join(lines):
                raise SystemExit("Unexpected thermal metrics for the reviewed chassis")
        elif metrics:
            raise SystemExit(f"Unexpected thermal metrics for {header}")
    missing = [line for line in required if line not in output.splitlines()]
    failure_count = output.count("failed to retrieve some items:")
    if missing or failure_count != 45:
        raise SystemExit(f"Unexpected inventory output: {failure_count} collection errors, missing lines: {missing}")
    traces = {}
    current = None
    for line in output.splitlines():
        if line.startswith("    entry "):
            uri = line.removeprefix("    entry ")
            if uri in traces:
                raise SystemExit(f"Duplicate log entry: {uri}")
            current = traces[uri] = []
        elif line.startswith("      ") and current is not None:
            current.append(line.strip())
        elif not line.startswith("    "):
            current = None
    base = "/redfish/v1/Chassis"
    rack_uri, shared_uri = f"{base}/rack", f"{base}/shared"
    bay_log = f"{base}/bay/LogServices/environment/Entries"
    rack_log = f"{rack_uri}/LogServices/environment/Entries"
    node_match = "system declaring this chassis /redfish/v1/Systems/node"
    peer_match = "system declaring this chassis /redfish/v1/Systems/peer"
    expected = {
        f"{bay_log}/1": [f"origin={shared_uri}/Sensors/outlet", f"snapshot=read via {shared_uri}", node_match, peer_match],
        f"{bay_log}/2": [f"origin={rack_uri}/ThermalSubsystem/Fans/unavailable", f"snapshot=HTTP 404 via {rack_uri}", node_match],
        f"{bay_log}/3": [f"origin={rack_uri}/Sensors/inlet (reported unavailable)"],
        f"{bay_log}/4": [f"origin={shared_uri}/Sensors/ambient", "no match in this inventory"],
        f"{rack_log}/9": [f"origin={rack_uri}/Sensors/inlet", f"snapshot=read via {rack_uri}", node_match],
        f"{rack_log}/2": ["origin not reported"],
    }
    history = {
        f"{bay_log}/1": ["resolved=false", "related logs not reported"],
        f"{bay_log}/2": ["resolved=not reported", "related logs not reported"],
        f"{bay_log}/3": ["resolved=ignored for OK severity", "related logs not reported"],
        f"{bay_log}/4": [
            "resolved=ignored for OK severity",
            f"related={rack_log}/2 created=2026-01-06T09:05:00Z Inlet temperature returned to range.",
        ],
        f"{rack_log}/9": ["resolved=true", "related logs not reported"],
        f"{rack_log}/2": [
            "resolved=ignored for OK severity",
            f"related={rack_log}/9 created=2026-01-06T09:00:00Z Inlet temperature above range.",
            f"related={rack_log}/unavailable HTTP 404",
            f"related={rack_log}/archived outside this log snapshot",
        ],
    }
    for uri, lines in history.items():
        expected[uri].extend(lines)
    if list(traces) != list(expected) or traces != expected:
        raise SystemExit(f"Unexpected log entry order, origin or history: {traces}")


def check_drive_diff(output):
    prefix = "/redfish/v1/Chassis/"
    expected = [
        f"{prefix}A/Drives/1 | no longer declared | previously read, id=1 name=Data disk",
        f"{prefix}A/Drives/2 | still declared | previously read, id=2 name=Data disk | now HTTP 404",
        f"{prefix}A/Drives/3 | still declared | read, id=3 name=Data disk",
        f"{prefix}B/Drives/1 | newly declared | read, id=1 name=Data disk",
    ]
    if output.splitlines() != expected:
        raise SystemExit("Unexpected drive snapshot comparison")


def check_drive_diff_archives(directory, native_flags, package="."):
    shelf = "/redfish/v1/Storage/catalog/B"
    a = "/redfish/v1/Chassis/A/Drives/"
    old, missing, stable = (a + str(disk) for disk in (1, 2, 3))
    added = "/redfish/v1/Chassis/B/Drives/1"
    unreadable = "/redfish/v1/Chassis/C/Drives/4"
    synthetic_marker = "SYNTHETIC_PRIVATE_ARCHIVE_MARKER"

    def link(uri):
        return {"@odata.id": uri}

    def archive(resources, service="fixture-service"):
        return {"service": service, "resources": resources}

    def drive(drive_id):
        return {"Id": drive_id, "Name": "Data disk"}

    def run(before, after, *, volume_uri=None, storage_uri=shelf, as_json=False, require_captured=False):
        selection = [storage_uri] if volume_uri is None else ["--volume", volume_uri]
        flags = ["--json"] if as_json else []
        if require_captured:
            flags.append("--require-captured")
        return subprocess.run(
            ["moon", "run", package, *native_flags, "--", "--archives", str(before), str(after), *selection, *flags],
            cwd=directory, capture_output=True, text=True, timeout=60,
        )

    with tempfile.TemporaryDirectory(prefix="moonredfish-drive-archives-") as temp:
        temporary = Path(temp)

        def write(name, body):
            path = temporary / name
            path.write_text(json.dumps(body), encoding="utf-8")
            return path

        before = write("before.json", archive({
            shelf: {"Drives": [link(old), link(missing), link(stable)]},
            old: drive("1"), missing: drive("2"), stable: drive("3"),
        }))
        after = write("after.json", archive({
            shelf: {"Drives": [link(added), link(stable), link(missing), link(unreadable)]},
            added: drive("1"), stable: drive("3"), old: drive("1"),
            unreadable: {"Id": "4", "CapacityBytes": 9007199254740993},
        }))
        result = run(before, after)
        expected = [
            f'{old} | no longer declared | previously read, id="1" name="Data disk"',
            f'{missing} | still declared | previously read, id="2" name="Data disk" | now not captured in this snapshot',
            f'{stable} | still declared | read, id="3" name="Data disk"',
            f'{added} | newly declared | read, id="1" name="Data disk"',
            f"{unreadable} | newly declared | unreadable",
        ]
        if result.returncode != 0 or result.stdout.splitlines() != expected:
            raise SystemExit("Unexpected actual drive comparison from explicit local archives")

        unknown_drives = write("unknown-drives.json", archive({shelf: {"Drives": None}}))
        result = run(before, unknown_drives)
        if result.returncode != 0 or result.stdout.splitlines() != [f"Later drive membership unavailable for {shelf}"]:
            raise SystemExit("Unknown archived membership was treated as a change")

        wrong_service = write("wrong-service.json", archive({shelf: {"Drives": []}}, "other-service"))
        missing_storage = write("missing-storage.json", archive({}))
        malformed = temporary / "malformed.json"
        malformed.write_text('{"' + synthetic_marker + '":', encoding="utf-8")
        for bad, expected_error in [
            (wrong_service, "Archive service labels differ"),
            (missing_storage, "Later archive does not contain the selected Storage resource"),
            (malformed, "Later archive is not valid unique-key UTF-8 JSON"),
        ]:
            result = run(before, bad)
            if (
                result.returncode == 0
                or result.stdout.strip()
                or expected_error not in result.stderr
                or synthetic_marker in result.stderr
            ):
                raise SystemExit("Unexpected archive input failure or raw input disclosure")
        volume = shelf + "/Luns/primary"
        changed = a + "role-change"
        retained = a + "steady"
        uncaptured = a + "missing"
        old_spare = a + "old-spare"
        member_links = [link(retained), link(uncaptured)]
        old_volume = write("earlier-volume.json", archive({
            volume: {
                "CapacityBytes": 9007199254740993,
                "Links": {
                    "Drives": [link(changed), *member_links],
                    "DedicatedSpareDrives": [link(old_spare)],
                },
            },
            changed: {"Id": synthetic_marker, "Name": synthetic_marker},
            retained: drive("steady"), uncaptured: drive("missing"), old_spare: drive("old-spare"),
        }))
        later_volume = write("later-volume.json", archive({
            volume: {
                "CapacityBytes": 9007199254740995,
                "Links": {"Drives": member_links, "DedicatedSpareDrives": [link(changed)]},
            },
            changed: {"Name": synthetic_marker},
            retained: drive("steady"),
        }))
        result = run(old_volume, later_volume, volume_uri=volume)
        expected_volume = [
            f"Volume {volume}",
            f"Member drive | {uncaptured} | still declared | previously read | now not captured in this snapshot",
            f"Member drive | {changed} | no longer declared | previously read",
            f"Member drive | {retained} | still declared | read",
            f"Dedicated spare | {old_spare} | no longer declared | previously read",
            f"Dedicated spare | {changed} | newly declared | read",
        ]
        if (
            result.returncode != 0
            or result.stdout.splitlines() != expected_volume
            or synthetic_marker in result.stderr
        ):
            raise SystemExit("Unexpected file-backed volume member or dedicated spare comparison")

        unreported_spares = write("unknown-volume-spares.json", archive({
            volume: {
                "Links": {"Drives": member_links, "DedicatedSpareDrives": None},
                "DedicatedSpareDrives": [link(changed)],
            },
            retained: {"HotspareType": "Dedicated", "Name": synthetic_marker},
        }))
        result = run(old_volume, unreported_spares, volume_uri=volume)
        if result.returncode != 0 or result.stdout.splitlines() != [
            *expected_volume[:4], "Dedicated spare | Later role not declared in this archive",
        ]:
            raise SystemExit("Unknown spare declarations did not preserve the known member comparison")

        def read_json(result):
            if (
                result.returncode != 0 or len(result.stdout.splitlines()) != 1
                or synthetic_marker in result.stdout or synthetic_marker in result.stderr
                or "Data disk" in result.stdout
            ):
                raise SystemExit("Unexpected or private output in JSON drive archive comparison")
            return json.loads(result.stdout)

        volume_report = run(old_volume, later_volume, volume_uri=volume, as_json=True)
        roles = read_json(volume_report)
        required = run(old_volume, later_volume, volume_uri=volume, as_json=True, require_captured=True)
        if required.returncode != 2 or required.stdout != volume_report.stdout:
            raise SystemExit("Required volume diff changed the JSON report or hid incomplete capture")
        complete = read_json(run(old_volume, old_volume, volume_uri=volume, as_json=True, require_captured=True))
        if any(role["incomplete"] for role in complete["roles"]):
            raise SystemExit("A fully captured volume comparison failed required capture")
        if (
            roles.get("schema_version") != 1 or roles.get("scope") != "archived_drive_declarations"
            or roles.get("target_kind") != "volume" or roles.get("target_uri") != volume
            or [r["role"] for r in roles["roles"]] != ["member", "dedicated_spare"]
        ):
            raise SystemExit("Unexpected JSON volume comparison metadata")
        member, spare = roles["roles"]
        member_by_uri = {item["uri"]: item for item in member["drives"]}
        spare_by_uri = {item["uri"]: item for item in spare["drives"]}
        if (
            not member["incomplete"] or spare["incomplete"]
            or member_by_uri[changed]["membership"] != "no_longer_declared"
            or spare_by_uri[changed]["membership"] != "newly_declared"
            or member_by_uri[uncaptured] != {
                "uri": uncaptured, "membership": "still_declared",
                "earlier": {"declared": True, "capture": "read"},
                "later": {"declared": True, "capture": "not_captured"},
            }
        ):
            raise SystemExit("JSON merged drive membership with capture or volume role")

        unknown = read_json(run(old_volume, unreported_spares, volume_uri=volume, as_json=True))
        if (
            unknown["roles"][0] != member
            or unknown["roles"][1] != {
                "role": "dedicated_spare", "earlier_declaration": "array", "later_declaration": "null",
                "incomplete": True, "truncated": False, "drives": [],
            }
        ):
            raise SystemExit("JSON diff inferred drive changes from an unknown role")

        queried_shelf = shelf + "?cursor=" + synthetic_marker
        queried_disk = stable + "?cursor=" + synthetic_marker
        saved_error_disk = a + "saved-error"
        error_envelope = {"error": {"code": synthetic_marker, "message": synthetic_marker}}
        reported_drives = {"Drives": [link(queried_disk), link(saved_error_disk)]}
        same_uri = write("queried-storage-before.json", archive({
            queried_shelf: reported_drives,
            queried_disk: {"Name": synthetic_marker, **error_envelope},
            saved_error_disk: drive("stored"),
        }))
        lost_capture = write("queried-storage-after.json", archive({
            queried_shelf: reported_drives,
            saved_error_disk: error_envelope,
        }))
        storage_diff = read_json(run(same_uri, lost_capture, storage_uri=queried_shelf, as_json=True))
        plain = run(before, after)
        required_plain = run(before, after, require_captured=True)
        bad_required = run(before, malformed, as_json=True, require_captured=True)
        if (
            required_plain.returncode != 2 or required_plain.stdout != plain.stdout
            or bad_required.returncode != 1 or bad_required.stdout.strip()
            or synthetic_marker in bad_required.stderr
        ):
            raise SystemExit("Storage diff did not distinguish incomplete capture from invalid input")
        if (
            storage_diff.get("target_kind") != "storage" or storage_diff.get("target_uri") != shelf
            or storage_diff.get("roles") != [{
                "role": "storage_drive", "earlier_declaration": "array", "later_declaration": "array",
                "incomplete": True, "truncated": False, "drives": [{
                    "uri": stable, "membership": "still_declared",
                    "earlier": {"declared": True, "capture": "read"},
                    "later": {"declared": True, "capture": "not_captured"},
                }, {
                    "uri": saved_error_disk, "membership": "still_declared",
                    "earlier": {"declared": True, "capture": "read"},
                    "later": {"declared": True, "capture": "unreadable"},
                }],
            }]
        ):
            raise SystemExit("JSON Storage diff conflated a saved error with an absent capture")
    print("Drive snapshot diff: local archive text, JSON, volume roles and required-capture statuses passed")


def check_inventory_archive(directory, native_flags, package="."):
    root = "/redfish/v1/"
    systems = root + "Systems/known"
    system = systems + "/node"
    cpus, memory, storage = (system + "/" + group for group in ("CPU", "DIMMs", "Storage"))
    next_memory_page = memory + "/Pages/next"
    subsystem = storage + "/array"
    volumes = subsystem + "/Luns"
    volume = volumes + "/primary"
    drives = subsystem + "/Drives"
    chassis = root + "Chassis"
    rack = chassis + "/rack"
    sensors = rack + "/Sensors"
    legacy_rack = chassis + "/legacy"
    legacy_thermal = legacy_rack + "/Cooling/observed"
    uncaptured_rack = chassis + "/legacy-incomplete"
    uncaptured_thermal = uncaptured_rack + "/Cooling/observed"
    root_storage = root + "Storage/catalog"
    direct_shelf = root_storage + "/B"
    direct_disk = direct_shelf + "/Bay/1"
    direct_missing = direct_shelf + "/Bay/2"
    host_catalog = root + "StorageSystems/known"
    host_page = host_catalog + "/Pages/next"
    storage_host = host_catalog + "/edge"
    peer_host = host_catalog + "/node"
    uncaptured_host = host_catalog + "/uncaptured"
    host_subsystems = storage_host + "/Storage"
    host_storage = host_subsystems + "/array"
    host_volume = host_storage + "/Luns/primary"
    host_drive = host_storage + "/Disk/1"
    service_catalog = root + "StorageServices/known"
    service_site = service_catalog + "/remote"
    service_volumes = service_site + "/Luns"
    service_volume = service_volumes + "/primary"
    absent_service_volume = service_volumes + "/uncaptured"
    service_disk = service_site + "/Disk/spare"
    private = "SYNTHETIC_PRIVATE_ARCHIVE_MARKER"
    large_volume = 9007199254740995
    large_drive = 9007199254740993

    def link(uri):
        return {"@odata.id": uri}

    def collection(*paths):
        return {"Members": [link(path) for path in paths]}

    resources = {
        root: {
            "Systems": link(systems), "Storage": link(root_storage),
            "Chassis": link(chassis), "Managers": link(root + private),
            "StorageSystems": link(host_catalog), "StorageServices": link(service_catalog),
        },
        systems: collection(system),
        system: {"Processors": link(cpus), "Memory": link(memory), "Storage": link(storage)},
        cpus: collection(cpus + "/0", cpus + "/1"),
        cpus + "/0": {"ProcessorType": "CPU", "TotalCores": 16, "Name": private},
        memory: {
            **collection(memory + "/0"),
            "Members@odata.nextLink": next_memory_page + "?cursor=" + private,
        },
        memory + "/0": {"CapacityMiB": 32768, "SerialNumber": private},
        root_storage: collection(direct_shelf),
        direct_shelf: {"Name": private, "Drives": [link(direct_disk), link(direct_missing)]},
        direct_disk: {"Name": private, "CapacityBytes": large_drive + 8, "BlockSizeBytes": 4096},
        host_catalog: {
            **collection(storage_host, uncaptured_host),
            "Members@odata.nextLink": host_page + "?cursor=" + private,
        },
        host_page + "?cursor=" + private: collection(peer_host),
        storage_host: {
            "Name": private, "HostingRoles": ["StorageServer"],
            "Storage": link(host_subsystems), "Processors": link(root + private),
        },
        peer_host: {"HostingRoles": ["StorageServer"], "Id": "node"},
        host_subsystems: collection(host_storage),
        host_storage: {"Volumes": link(host_storage + "/Luns")},
        host_storage + "/Luns": collection(host_volume),
        host_volume: {
            "RAIDType": "RAID1", "CapacityBytes": large_volume,
            "Links": {"Drives": [link(host_drive)], "DedicatedSpareDrives": []},
        },
        host_drive: {"CapacityBytes": large_drive, "BlockSizeBytes": 4096},
        service_catalog: collection(service_site),
        service_site: {
            "Name": private, "Volumes": link(service_volumes),
            "Drives": link(root + private), "StoragePools": link(root + private),
            "Links": {"StorageSubsystems": [link(root + private)]},
        },
        service_volumes: collection(service_volume, absent_service_volume),
        service_volume: {
            "RAIDType": "RAID1", "CapacityBytes": large_volume,
            "Links": {"Drives": [], "DedicatedSpareDrives": [link(service_disk)]},
        },
        service_disk: {"CapacityBytes": large_drive, "BlockSizeBytes": 4096},
        storage: collection(subsystem),
        subsystem: {"Volumes": link(volumes), "Drives": [link(drives + "/decoy")]},
        volumes: collection(volume),
        volume: {
            "RAIDType": "RAID5", "CapacityBytes": large_volume,
            "Links": {
                "Drives": [link(drives + "/absent"), link(drives + "/member"), link(drives + "/unreadable-capacity")],
                "DedicatedSpareDrives": [link(drives + "/spare")],
            },
        },
        drives + "/member": {"CapacityBytes": large_drive, "BlockSizeBytes": 512},
        drives + "/unreadable-capacity": {"CapacityBytes": "unusable", "BlockSizeBytes": 1024},
        drives + "/spare": {"CapacityBytes": 2147483648, "BlockSizeBytes": 4096},
        chassis: collection(rack, legacy_rack, uncaptured_rack),
        rack: {
            "Status": {"Health": "OK", "HealthRollup": "Warning"},
            "SKU": private + "-sku", "SparePartNumber": private + "-spare", "Version": private + "-hw",
            "Sensors": link(sensors), "LogServices": link(root + private),
            "Thermal": link(rack + "/unused-legacy"),
        },
        legacy_rack: {"Thermal": link(legacy_thermal)},
        uncaptured_rack: {"Thermal": link(uncaptured_thermal)},
        legacy_thermal: {"Temperatures": [
            {"@odata.id": f"{legacy_thermal}#/Temperatures/{i}", "MemberId": str(i), **entry}
            for i, entry in enumerate([
                {"ReadingCelsius": 31.75, "Name": private}, {"ReadingCelsius": 0},
                {}, {"ReadingCelsius": None},
            ])
        ]},
        sensors: collection(*(sensors + "/" + name for name in ("inlet", "zero", "unset", "null"))),
        sensors + "/inlet": {"ReadingType": "Temperature", "ReadingUnits": "Cel", "Reading": 23.5},
        sensors + "/zero": {"ReadingType": "Temperature", "ReadingUnits": "Cel", "Reading": 0},
        sensors + "/unset": {"ReadingType": "Temperature", "ReadingUnits": "Cel"},
        sensors + "/null": {"ReadingType": "Temperature", "ReadingUnits": "Cel", "Reading": None},
    }

    def run(path, *, as_json=False, include_direct=False, include_hosts=False,
            include_services=False, require_captured=False):
        flags = ["--json"] if as_json else []
        if include_direct:
            flags.append("--include-direct-drives")
        if include_hosts:
            flags.append("--include-storage-hosts")
        if include_services:
            flags.append("--include-storage-services")
        if require_captured:
            flags.append("--require-captured")
        return subprocess.run(
            ["moon", "run", package, *native_flags, "--", "--archive", str(path), *flags],
            cwd=directory, capture_output=True, text=True, timeout=60,
        )

    with tempfile.TemporaryDirectory(prefix="moonredfish-inventory-archive-") as temp:
        path = Path(temp) / "snapshot.json"
        path.write_text(json.dumps({"service": private, "resources": resources}), encoding="utf-8")
        result = run(path)
        expected = [
            "Saved archive inventory (only captured, declared data)",
            "CPU and DIMM inventory:",
            f"CPU under {system} incomplete {cpus}/1: not captured in this snapshot",
            f"CPU {cpus}/0 cores=16",
            f"DIMM under {system} page 2 incomplete {next_memory_page}: not captured in this snapshot",
            f"DIMM {memory}/0 capacity_MiB=32768",
            "RAID volume and drive inventory:",
            f"Root storage {root_storage}/B",
            f"Volume under {root_storage}/B: collection not declared in this archive",
            f"System storage {subsystem}",
            f"Volume {volume} raid=RAID5 capacity_bytes={large_volume}",
            f"Member drive under {volume} incomplete {drives}/absent: not captured in this snapshot",
            f"Member drive under {volume} {drives}/member capacity_bytes={large_drive} block_bytes=512",
            f"Member drive under {volume} {drives}/unreadable-capacity capacity_bytes=unreadable block_bytes=1024",
            f"Dedicated spare under {volume} {drives}/spare capacity_bytes=2147483648 block_bytes=4096",
            "Chassis health and temperature:",
            f"Chassis {rack} health=OK rollup=Warning",
            f"Temperature {sensors}/inlet reading=23.5 units=Cel",
            f"Temperature {sensors}/zero reading=0 units=Cel",
            f"Temperature {sensors}/unset reading=not reported units=Cel",
            f"Temperature {sensors}/null reading=null units=Cel",
            f"Chassis {legacy_rack} health=not reported rollup=not reported",
            f"Sensor under {legacy_rack}: collection not declared in this archive",
            f"Legacy temperature {legacy_thermal} entry=0 reading=31.75 units=Cel",
            f"Legacy temperature {legacy_thermal} entry=1 reading=0 units=Cel",
            f"Legacy temperature {legacy_thermal} entry=2 reading=not reported units=Cel",
            f"Legacy temperature {legacy_thermal} entry=3 reading=null units=Cel",
            f"Chassis {uncaptured_rack} health=not reported rollup=not reported",
            f"Sensor under {uncaptured_rack}: collection not declared in this archive",
            f"Legacy thermal under {uncaptured_rack} incomplete {uncaptured_thermal}: not captured in this snapshot",
        ]
        if (
            result.returncode != 0
            or result.stdout.splitlines() != expected
            or private in result.stderr
        ):
            raise SystemExit("Unexpected selected inventory from a local archive")

        result = run(path, as_json=True)
        if (
            result.returncode != 0 or len(result.stdout.splitlines()) != 1
            or private in result.stdout or private in result.stderr
        ):
            raise SystemExit("Unexpected output or private data in the JSON archive report")
        report = json.loads(result.stdout)
        strict = run(path, as_json=True, require_captured=True)
        if strict.returncode != 2 or strict.stdout != result.stdout or private in strict.stderr:
            raise SystemExit("Required capture did not retain the partial report and return status 2")
        rows = report.pop("records")
        if report != {
            "schema_version": 1, "scope": "declared_archived_inventory",
            "incomplete": True, "truncated": False,
        } or [row["record"] for row in rows] != [
            "diagnostic", "cpu", "diagnostic", "dimm", "storage", "diagnostic",
            "storage", "volume", "diagnostic", "volume_drive", "volume_drive",
            "volume_drive", "chassis", "temperature", "temperature", "temperature", "temperature",
            "chassis", "diagnostic", "legacy_temperature", "legacy_temperature",
            "legacy_temperature", "legacy_temperature", "chassis", "diagnostic", "diagnostic",
        ]:
            raise SystemExit("Unexpected JSON archive report metadata or record order")

        def value(x):
            return {"state": "value", "value": x}

        if (
            rows[0] != {
                "record": "diagnostic", "scope": "cpu", "owner_uri": system,
                "location": "member", "reason": "not_captured", "uri": cpus + "/1",
            }
            or rows[1]["uri"] != cpus + "/0" or rows[1]["cores"] != value(16)
            or rows[2] != {
                "record": "diagnostic", "scope": "dimm", "owner_uri": system,
                "location": "page", "reason": "not_captured", "uri": next_memory_page,
                "page_number": 2,
            }
            or rows[3]["capacity_mib"] != value(32768)
            or rows[5]["reason"] != "not_declared"
            or rows[7]["raid"] != value("RAID5")
            or rows[7]["capacity_bytes"] != value(str(large_volume))
            or rows[9]["role"] != "member" or rows[9]["block_bytes"] != value("512")
            or rows[9]["capacity_bytes"] != value(str(large_drive))
            or rows[10]["uri"] != drives + "/unreadable-capacity"
            or rows[10]["capacity_bytes"] != {"state": "unreadable"}
            or rows[10]["block_bytes"] != value("1024")
            or rows[11]["role"] != "dedicated_spare"
            or rows[11]["capacity_bytes"] != value("2147483648")
            or rows[12]["rollup"] != value("Warning")
            or [row["reading"] for row in rows[13:17]] != [
                value(23.5), value(0), {"state": "missing"}, {"state": "null"},
            ]
            or any(row["units"] != value("Cel") for row in rows[13:17])
            or [row["reading"] for row in rows[19:23]] != [
                value(31.75), value(0), {"state": "missing"}, {"state": "null"},
            ]
            or [row["entry_index"] for row in rows[19:23]] != [0, 1, 2, 3]
            or any(
                row["thermal_uri"] != legacy_thermal or row["chassis_uri"] != legacy_rack
                or row["units"] != value("Cel") or "uri" in row for row in rows[19:23]
            )
            or rows[-1] != {
                "record": "diagnostic", "scope": "legacy_thermal", "owner_uri": uncaptured_rack,
                "location": "thermal_resource", "reason": "not_captured", "uri": uncaptured_thermal,
            }
        ):
            raise SystemExit("Unexpected measurements or diagnostics in JSON archive output")

        direct = run(path, as_json=True, include_direct=True)
        if (
            direct.returncode != 0 or len(direct.stdout.splitlines()) != 1
            or private in direct.stdout or private in direct.stderr
        ):
            raise SystemExit("Unexpected output for explicitly selected direct Storage drives")
        direct_report = json.loads(direct.stdout)

        def is_direct(row):
            return row["record"] == "storage_drive" or row.get("scope") == "storage_drive"

        direct_rows = direct_report["records"]
        if (
            [row for row in direct_rows if not is_direct(row)] != rows
            or [row for row in direct_rows if is_direct(row)] != [
                {
                    "record": "diagnostic", "scope": "storage_drive", "owner_uri": direct_shelf,
                    "location": "member", "reason": "not_captured", "uri": direct_missing,
                },
                {
                    "record": "storage_drive", "uri": direct_disk, "storage_uri": direct_shelf,
                    "capacity_bytes": value(str(large_drive + 8)), "block_bytes": value("4096"),
                },
                {
                    "record": "diagnostic", "scope": "storage_drive", "owner_uri": subsystem,
                    "location": "member", "reason": "not_captured", "uri": drives + "/decoy",
                },
            ]
        ):
            raise SystemExit("Optional direct Storage drive rows changed or conflated volume roles")

        hosts = run(path, as_json=True, include_hosts=True)
        if (
            hosts.returncode != 0 or len(hosts.stdout.splitlines()) != 1
            or private in hosts.stdout or private in hosts.stderr
        ):
            raise SystemExit("Unexpected or private output in explicit storage host inventory")
        chassis_offset = next(i for i, row in enumerate(rows) if row["record"] == "chassis")
        if json.loads(hosts.stdout)["records"] != [
            *rows[:chassis_offset],
            {
                "record": "diagnostic", "scope": "storage_hosts", "owner_uri": root,
                "location": "member", "reason": "not_captured", "uri": uncaptured_host,
            },
            {"record": "storage_host", "uri": storage_host},
            {"record": "storage", "context": "storage_host", "uri": host_storage, "owner_uri": storage_host},
            {
                "record": "volume", "uri": host_volume, "storage_uri": host_storage,
                "raid": value("RAID1"), "capacity_bytes": value(str(large_volume)),
            },
            {
                "record": "volume_drive", "uri": host_drive, "volume_uri": host_volume, "role": "member",
                "capacity_bytes": value(str(large_drive)), "block_bytes": value("4096"),
            },
            {"record": "storage_host", "uri": peer_host},
            {
                "record": "diagnostic", "scope": "storage_host_storage", "owner_uri": peer_host,
                "location": "collection_link", "reason": "not_declared", "uri": None,
            },
            *rows[chassis_offset:],
        ]:
            raise SystemExit("StorageSystems scope merged or did not reach a host's declared inventory")

        services = run(path, as_json=True, include_services=True)
        if (
            services.returncode != 0 or len(services.stdout.splitlines()) != 1
            or private in services.stdout or private in services.stderr
        ):
            raise SystemExit("Unexpected output in explicit StorageServices inventory")
        if json.loads(services.stdout)["records"] != [
            *rows[:chassis_offset],
            {"record": "storage_service", "uri": service_site},
            {
                "record": "diagnostic", "scope": "service_volume", "owner_uri": service_site,
                "location": "member", "reason": "not_captured", "uri": absent_service_volume,
            },
            {
                "record": "volume", "uri": service_volume, "storage_service_uri": service_site,
                "raid": value("RAID1"), "capacity_bytes": value(str(large_volume)),
            },
            {
                "record": "volume_drive", "uri": service_disk, "volume_uri": service_volume,
                "role": "dedicated_spare", "capacity_bytes": value(str(large_drive)),
                "block_bytes": value("4096"),
            },
            *rows[chassis_offset:],
        ]:
            raise SystemExit("Storage service volume scope was lost or inferred from another path")

        complete_declared = {
            root: {"Systems": link(systems), "Chassis": link(chassis)},
            systems: collection(),
            chassis: collection(),
        }
        path.write_text(json.dumps({"service": private, "resources": complete_declared}), encoding="utf-8")
        result = run(path, as_json=True, require_captured=True)
        if (
            result.returncode != 0 or json.loads(result.stdout).get("incomplete") is not False
            or private in result.stdout or private in result.stderr
        ):
            raise SystemExit("An undeclared optional collection failed the required-capture check")

        saved_error_page = systems + "/Pages/unreadable"
        lookup_page = saved_error_page + "?cursor=" + private
        saved_error = {
            **complete_declared,
            systems: {**collection(system), "Members@odata.nextLink": lookup_page},
            lookup_page: {"error": {"code": private, "message": private}},
            system: {"Processors": link(cpus)},
            cpus: {"Members": [
                {**link(cpus + "/bad-inline"), "Id": "bad-inline", "ProcessorType": "CPU", "TotalCores": private},
                {**link(cpus + "/0"), "Id": "0", "ProcessorType": "CPU", "TotalCores": 16},
            ]},
        }
        path.write_text(json.dumps({"service": private, "resources": saved_error}), encoding="utf-8")
        result = run(path, as_json=True, require_captured=True)
        if (
            result.returncode != 2 or not result.stdout.strip()
            or private in result.stdout or private in result.stderr
        ):
            raise SystemExit("Saved error page was treated as an empty collection or leaked")
        saved_report = json.loads(result.stdout)
        if not saved_report["incomplete"] or saved_report["records"][:3] != [
            {
                "record": "diagnostic", "scope": "systems", "owner_uri": root,
                "location": "page", "reason": "unreadable", "uri": saved_error_page, "page_number": 2,
            },
            {
                "record": "diagnostic", "scope": "cpu", "owner_uri": system,
                "location": "member", "reason": "unreadable", "uri": cpus + "/bad-inline",
            },
            {"record": "cpu", "uri": cpus + "/0", "system_uri": system, "cores": value(16)},
        ]:
            raise SystemExit("A captured error page or inline member hid readable members")

        for malformed_page in ({}, {"Members": None}, link(saved_error_page)):
            # Keep the earlier page and an ordinary readable CPU. Only replace
            # the already declared second page body in the same saved archive.
            incomplete_members = {
                **saved_error,
                lookup_page: malformed_page,
                cpus: {"Members": [saved_error[cpus]["Members"][1]]},
            }
            path.write_text(json.dumps({"service": private, "resources": incomplete_members}), encoding="utf-8")
            result = run(path, as_json=True, require_captured=True)
            if result.returncode != 2 or private in result.stdout or private in result.stderr:
                raise SystemExit("Missing or null Members was treated as an empty collection")
            malformed_report = json.loads(result.stdout)
            if not malformed_report["incomplete"] or malformed_report["records"][:2] != [
                saved_report["records"][0], saved_report["records"][2],
            ]:
                raise SystemExit("Malformed Members hid a previously read collection page")

        path.write_text(json.dumps({"service": private, "resources": {}}), encoding="utf-8")
        result = run(path, as_json=True, require_captured=True)
        if (
            result.returncode != 1
            or result.stdout.strip()
            or "Inventory archive does not contain the service root" not in result.stderr
            or private in result.stderr
        ):
            raise SystemExit("Missing archive root was not reported safely")
    print("Inventory snapshot: local archive text, JSON report and required-capture statuses passed")


def main(drive_diff=False):
    if drive_diff:
        output = run_packaged_example(
            "drive_snapshot_diff",
            ("main.mbt", "archive.mbt", "volume_archive.mbt", "archive_diff_report.mbt", "moon.pkg"),
            "membership_wbtest.mbt", archive_check=check_drive_diff_archives,
        )
        print(output, end="")
        check_drive_diff(output)
    else:
        sources = ("fixture.mbt", "log_origins.mbt", "archive_inventory.mbt", "archive_report.mbt", "main.mbt", "moon.pkg")
        output = run_packaged_example(
            "inventory_snapshot",
            sources,
            "continuation_wbtest.mbt",
            ("drive_capacity_wbtest.mbt", "volume_capacity_wbtest.mbt"),
            archive_check=check_inventory_archive,
        )
        print(output, end="")
        check_inventory(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--drive-diff", action="store_true", help="compare two disk shelf snapshots")
    main(drive_diff=parser.parse_args().drive_diff)
