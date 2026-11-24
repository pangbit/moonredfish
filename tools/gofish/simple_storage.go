// Synthetic SimpleStorage reads only; no device or storage mutations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func simpleStorageHealth(s schemas.Status) any {
	return map[string]any{"State": parityValue(s.State), "Health": parityValue(s.Health), "HealthRollup": parityValue(s.HealthRollup)}
}
func simpleStorageDeviceJSON(item schemas.Device) any {
	return map[string]any{
		"CapacityBytes": policyOptionalUnsigned(item.CapacityBytes), "Manufacturer": parityValue(item.Manufacturer),
		"Model": parityValue(item.Model), "Name": parityValue(item.Name), "Oem": keyOEM(item.OEM), "Status": simpleStorageHealth(item.Status),
	}
}
func simpleStorageJSON(item *schemas.SimpleStorage) any {
	devices := any(map[string]any{"state": "nil"})
	if item.Devices != nil {
		values := make([]any, 0, len(item.Devices))
		for _, device := range item.Devices {
			values = append(values, simpleStorageDeviceJSON(device))
		}
		devices = map[string]any{"state": "value", "value": values}
	}
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"Devices": devices, "ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType),
		"Oem": keyOEM(item.OEM), "Status": simpleStorageHealth(item.Status), "UefiDevicePath": parityValue(item.UefiDevicePath),
	}}
}
func simpleStorageInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/SimpleStorageReadTests")
	must(err, "simple storage manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "simple storage manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedSimpleStorages(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, simpleStorageJSON)
			continue
		}
		item, err := schemas.GetSimpleStorage(c, probe.URI)
		var value any
		if err == nil && probe.Operation == "chassis" {
			var chassis *schemas.Chassis
			chassis, err = item.Chassis()
			if err == nil {
				if chassis == nil {
					value = map[string]any{"state": "nil"}
				} else {
					value = map[string]any{"state": "value", "value": map[string]any{"uri": chassis.ODataID, "id": chassis.ID, "Manufacturer": parityValue(chassis.Manufacturer)}}
				}
			}
		} else if err == nil && probe.Operation == "storage" {
			var storage *schemas.Storage
			storage, err = item.Storage()
			if err == nil {
				if storage == nil {
					value = map[string]any{"state": "nil"}
				} else {
					value = map[string]any{"state": "value", "value": map[string]any{"uri": storage.ODataID, "id": storage.ID, "Status": pcieHealth(storage.Status)}}
				}
			}
		} else if err == nil {
			value = simpleStorageJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
