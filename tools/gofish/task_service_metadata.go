// Synthetic TaskService metadata and Tasks reads only; no Update or DeleteAllCompletedTasks.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func taskServiceMetadataJSON(item *schemas.TaskService) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "fields": map[string]any{
		"CompletedTaskOverWritePolicy": parityValue(item.CompletedTaskOverWritePolicy),
		"DateTime":                     parityValue(item.DateTime), "LifeCycleEventOnTaskStateChange": parityValue(item.LifeCycleEventOnTaskStateChange),
		"ServiceEnabled": parityValue(item.ServiceEnabled), "TaskAutoDeleteTimeoutMinutes": parityValue(item.TaskAutoDeleteTimeoutMinutes),
		"TaskMonitorAutoExpirySeconds": taskUint(item.TaskMonitorAutoExpirySeconds), "Status": pcieHealth(item.Status),
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM),
	}}
}

func taskServiceTaskJSON(item *schemas.Task) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"TaskState": parityValue(item.TaskState), "TaskStatus": parityValue(item.TaskStatus),
		"PercentComplete": taskUint(item.PercentComplete), "HidePayload": parityValue(item.HidePayload)}
}

func taskServiceMetadataInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/TaskServiceReadTests")
	must(err, "task service manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "task service manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedTaskServices(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, taskServiceMetadataJSON)
			continue
		}
		if probe.Operation == "tasks" {
			service, err := schemas.GetTaskService(c, probe.URI)
			must(err, "task service tasks owner")
			items, err := service.Tasks()
			out[probe.ID] = typedCollectionJSON(items, err, taskServiceTaskJSON)
			continue
		}
		item, err := schemas.GetTaskService(c, probe.URI)
		var value any
		if err == nil {
			value = taskServiceMetadataJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
