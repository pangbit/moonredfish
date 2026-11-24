// Synthetic Task metadata and read-only navigation; no monitor or task operations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func taskMetadataJSON(item *schemas.Task) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"EndTime": parityValue(item.EndTime), "EstimatedDuration": parityValue(item.EstimatedDuration), "StartTime": parityValue(item.StartTime),
		"TaskMonitor": parityValue(item.TaskMonitor), "TaskState": parityValue(item.TaskState), "TaskStatus": parityValue(item.TaskStatus),
		"HidePayload": parityValue(item.HidePayload), "PercentComplete": taskUint(item.PercentComplete), "Messages": taskMessages(item.Messages),
		"Payload":      map[string]any{"HttpOperation": parityValue(item.Payload.HTTPOperation), "TargetUri": parityValue(item.Payload.TargetURI)},
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
	}}
}

func taskMetadataInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/TaskReadTests")
	must(err, "task manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "task manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedTasks(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, taskMetadataJSON)
			continue
		}
		if probe.Operation == "subtasks" {
			task, err := schemas.GetTask(c, probe.URI)
			must(err, "subtasks owner")
			items, err := task.SubTasks()
			out[probe.ID] = typedCollectionJSON(items, err, taskMetadataJSON)
			continue
		}
		if probe.Operation == "created" {
			task, err := schemas.GetTask(c, probe.URI)
			must(err, "created resources owner")
			items, err := task.CreatedResources()
			out[probe.ID] = typedCollectionJSON(items, err, taskEntity)
			continue
		}
		item, err := schemas.GetTask(c, probe.URI)
		var value any
		if err == nil {
			value = taskMetadataJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
