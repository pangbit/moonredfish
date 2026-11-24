// Direct typed collections; selected projections plus partial results and URI failures.
package main

import (
	"encoding/json"
	"errors"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func typedCertificateJSON(item *schemas.Certificate) any {
	value := certificateJSON(item).(map[string]any)
	value["SPDM.SlotId"] = actionOptional(item.SPDM.SlotID)
	return value
}

func typedCollectionJSON[T any](items []*T, err error, project func(*T) any) any {
	failures := map[string]any{}
	if err != nil {
		var collection *schemas.CollectionError
		if !errors.As(err, &collection) {
			panic("unexpected non-collection error")
		}
		for uri, failure := range collection.Failures {
			failures[uri] = keyCollectionError(failure)
		}
	}
	var values any = map[string]any{"state": "nil"}
	if items != nil {
		projected := make([]any, len(items))
		for i, item := range items {
			projected[i] = project(item)
		}
		values = map[string]any{"state": "value", "value": projected}
	}
	errorClass := ""
	if err != nil {
		errorClass = "collection"
	}
	return map[string]any{"ok": err == nil, "error": errorClass,
		"value": map[string]any{"items": values, "failures": failures}}
}

func collectionHTTPFailures(err error) map[string]int {
	failures := map[string]int{}
	if err != nil {
		var collection *schemas.CollectionError
		if !errors.As(err, &collection) {
			panic("unexpected non-collection error")
		}
		for path, failure := range collection.Failures {
			failures[path] = status(failure)
		}
	}
	return failures
}

func portEthernetLinksJSON(c schemas.Client, uri string) any {
	port, err := schemas.GetPort(c, uri)
	must(err, "load Port")
	interfaces, err := port.EthernetInterfaces()
	failures := collectionHTTPFailures(err)
	items := make([]map[string]any, 0, len(interfaces))
	for _, item := range interfaces {
		items = append(items, map[string]any{
			"uri": item.ODataID, "id": item.ID,
			"speed_mbps": item.SpeedMbps, "mtu_bytes": item.MTUSize,
		})
	}
	return map[string]any{"items": items, "failures": failures}
}

func collectionURIsJSON[T any](items []*T, err error, uri func(*T) string) any {
	var uris []string
	if items != nil {
		uris = make([]string, len(items))
		for i, item := range items {
			uris[i] = uri(item)
		}
	}
	return map[string]any{"items": uris, "failures": collectionHTTPFailures(err)}
}

func chassisNetworkPaths(c schemas.Client, uri string) [][]string {
	chassis, err := schemas.GetChassis(c, uri)
	must(err, "load chassis")
	adapters, err := chassis.NetworkAdapters()
	must(err, "read chassis network adapters")
	paths := [][]string{}
	for _, adapter := range adapters {
		ports, err := adapter.Ports()
		must(err, "read adapter ports")
		for _, port := range ports {
			interfaces, err := port.EthernetInterfaces()
			must(err, "read port Ethernet interfaces")
			for _, iface := range interfaces {
				paths = append(paths, []string{adapter.ODataID, port.ODataID, iface.ODataID})
			}
		}
	}
	return paths
}

func typedCollectionInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/TypedCollectionTests")
	must(err, "typed collection manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Kind string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "typed collection manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		switch probe.Kind {
		case "account":
			items, err := schemas.ListReferencedManagerAccounts(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, accountAccountJSON)
		case "role":
			items, err := schemas.ListReferencedRoles(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, accountRoleJSON)
		case "certificate":
			items, err := schemas.ListReferencedCertificates(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, typedCertificateJSON)
		case "port-ethernet-links":
			out[probe.ID] = portEthernetLinksJSON(c, probe.URI)
		case "chassis-network-paths":
			out[probe.ID] = chassisNetworkPaths(c, probe.URI)
		case "chassis-adapters":
			chassis, err := schemas.GetChassis(c, probe.URI)
			must(err, "load chassis")
			adapters, err := chassis.NetworkAdapters()
			out[probe.ID] = collectionURIsJSON(adapters, err, func(a *schemas.NetworkAdapter) string { return a.ODataID })
		case "chassis-pcie-devices":
			chassis, err := schemas.GetChassis(c, probe.URI)
			must(err, "load chassis")
			devices, err := chassis.PCIeDevices()
			out[probe.ID] = collectionURIsJSON(devices, err, func(d *schemas.PCIeDevice) string { return d.ODataID })
		case "device-pcie-functions":
			device, err := schemas.GetPCIeDevice(c, probe.URI)
			must(err, "load PCIeDevice")
			functions, err := device.PCIeFunctions()
			out[probe.ID] = collectionURIsJSON(functions, err, func(f *schemas.PCIeFunction) string { return f.ODataID })
		case "system-pcie-devices":
			system, err := schemas.GetComputerSystem(c, probe.URI)
			must(err, "load ComputerSystem")
			devices, err := system.PCIeDevices()
			out[probe.ID] = collectionURIsJSON(devices, err, func(d *schemas.PCIeDevice) string { return d.ODataID })
		case "system-pcie-functions":
			system, err := schemas.GetComputerSystem(c, probe.URI)
			must(err, "load ComputerSystem")
			functions, err := system.PCIeFunctions()
			out[probe.ID] = collectionURIsJSON(functions, err, func(f *schemas.PCIeFunction) string { return f.ODataID })
		case "adapter-ports":
			adapter, err := schemas.GetNetworkAdapter(c, probe.URI)
			must(err, "load NetworkAdapter")
			ports, err := adapter.Ports()
			out[probe.ID] = typedCollectionJSON(ports, err, func(port *schemas.Port) any {
				return map[string]any{
					"uri": port.ODataID, "id": port.ID,
					"link_status": port.LinkStatus, "speed_gbps": port.CurrentSpeedGbps,
				}
			})
		default:
			panic("unexpected collection family")
		}
	}
	return map[string]any{"cases": out}
}
