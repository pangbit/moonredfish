// Synthetic KeyService reads and collection navigation only.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func keyServiceJSON(item *schemas.KeyService) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": keyOEM(item.OEM)}
}

func keyServicePolicyJSON(item *schemas.KeyPolicy) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"IsDefault": parityValue(item.IsDefault), "KeyPolicyType": parityValue(item.KeyPolicyType)}
}

func keyServiceSecretJSON(item *schemas.Key) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "KeyType": parityValue(item.KeyType)}
}

func keyServiceInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/KeyServiceTests")
	must(err, "key service manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "key service manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		if probe.Operation == "list" {
			items, err := schemas.ListReferencedKeyServices(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, keyServiceJSON)
			continue
		}
		if probe.Operation == "policies" {
			service, err := schemas.GetKeyService(c, probe.URI)
			must(err, "key service policies owner")
			items, err := service.NVMeoFKeyPolicies()
			out[probe.ID] = typedCollectionJSON(items, err, keyServicePolicyJSON)
			continue
		}
		if probe.Operation == "secrets" {
			service, err := schemas.GetKeyService(c, probe.URI)
			must(err, "key service secrets owner")
			items, err := service.NVMeoFSecrets()
			out[probe.ID] = typedCollectionJSON(items, err, keyServiceSecretJSON)
			continue
		}
		item, err := schemas.GetKeyService(c, probe.URI)
		var value any
		if err == nil {
			value = keyServiceJSON(item)
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
