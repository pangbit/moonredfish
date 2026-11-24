// Synthetic JSON decoding and maintenance-window GETs only; no settings mutations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func decodeSyntheticJSON(c *gofish.APIClient, uri string, target any) error {
	resp, err := c.Get(uri)
	if err != nil {
		return err
	}
	defer schemas.DeferredCleanupHTTPResponse(resp)
	return json.NewDecoder(resp.Body).Decode(target)
}

func settingsMessageJSON(item schemas.Message) any {
	return map[string]any{"MessageId": parityValue(item.MessageID), "Message": parityValue(item.Message), "Severity": parityValue(item.Severity)}
}

func settingsJSON(item *schemas.Settings) any {
	var messages any = map[string]any{"state": "nil"}
	if item.Messages != nil {
		values := make([]any, len(item.Messages))
		for i, message := range item.Messages {
			values[i] = settingsMessageJSON(message)
		}
		messages = parityValue(values)
	}
	return map[string]any{"ETag": parityValue(item.ETag), "Messages": messages,
		"SettingsObject": parityValue(item.SettingsObject), "SupportedApplyTimes": bootStrings(item.SupportedApplyTimes), "Time": parityValue(item.Time)}
}

func maintenanceWindowJSON(item *schemas.MaintenanceWindow) any {
	return map[string]any{"MaintenanceWindowDurationInSeconds": policyUnsigned(item.MaintenanceWindowDurationInSeconds),
		"MaintenanceWindowStartTime": parityValue(item.MaintenanceWindowStartTime)}
}

func operationApplyTimeJSON(item *schemas.OperationApplyTimeSupport) any {
	return map[string]any{"MaintenanceWindowDurationInSeconds": policyUnsigned(item.MaintenanceWindowDurationInSeconds),
		"MaintenanceWindowStartTime": parityValue(item.MaintenanceWindowStartTime), "SupportedValues": bootStrings(item.SupportedValues)}
}

func preferredApplyTimeJSON(item *schemas.PreferredApplyTime) any {
	return map[string]any{"ApplyTime": parityValue(item.ApplyTime),
		"MaintenanceWindowDurationInSeconds": policyUnsigned(item.MaintenanceWindowDurationInSeconds),
		"MaintenanceWindowStartTime":         parityValue(item.MaintenanceWindowStartTime)}
}

func settingsInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/SettingsReadTests")
	must(err, "settings manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "settings manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var value any
		switch probe.Operation {
		case "settings_link":
			var item schemas.Settings
			err = decodeSyntheticJSON(c, probe.URI, &item)
			if err == nil {
				var entity *schemas.Entity
				entity, err = item.MaintenanceWindowResource(c)
				if entity == nil {
					out[probe.ID] = certificateServiceObservation(nil, err)
				} else {
					out[probe.ID] = certificateServiceObservation(taskEntity(entity), err)
				}
			} else {
				out[probe.ID] = map[string]any{"ok": false, "error": parityError(err), "value": nil}
			}
		case "operation_link":
			var item schemas.OperationApplyTimeSupport
			err = decodeSyntheticJSON(c, probe.URI, &item)
			if err == nil {
				var entity *schemas.Entity
				entity, err = item.MaintenanceWindowResource(c)
				if entity == nil {
					out[probe.ID] = certificateServiceObservation(nil, err)
				} else {
					out[probe.ID] = certificateServiceObservation(taskEntity(entity), err)
				}
			} else {
				out[probe.ID] = map[string]any{"ok": false, "error": parityError(err), "value": nil}
			}
		case "settings":
			var item schemas.Settings
			err = decodeSyntheticJSON(c, probe.URI, &item)
			if err == nil {
				value = settingsJSON(&item)
			}
			out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
		case "operation":
			var item schemas.OperationApplyTimeSupport
			err = decodeSyntheticJSON(c, probe.URI, &item)
			if err == nil {
				value = operationApplyTimeJSON(&item)
			}
			out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
		case "window":
			var item schemas.MaintenanceWindow
			err = decodeSyntheticJSON(c, probe.URI, &item)
			if err == nil {
				value = maintenanceWindowJSON(&item)
			}
			out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
		case "preferred":
			var item schemas.PreferredApplyTime
			err = decodeSyntheticJSON(c, probe.URI, &item)
			if err == nil {
				value = preferredApplyTimeJSON(&item)
			}
			out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
		default:
			panic("unexpected settings operation")
		}
	}
	return map[string]any{"cases": out}
}
