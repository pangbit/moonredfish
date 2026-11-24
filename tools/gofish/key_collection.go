// Key collection reads preserve partial results and per-link failures.
package main

import (
	"encoding/json"
	"errors"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func keyCollectionInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/KeyCollectionTests")
	must(err, "key collection manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Operation string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "key collection manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var items []*schemas.Key
		var err error
		if probe.Operation == "account" {
			var account *schemas.ManagerAccount
			account, err = schemas.GetManagerAccount(c, probe.URI)
			must(err, "key owner")
			items, err = account.Keys()
		} else {
			items, err = schemas.ListReferencedKeys(c, probe.URI)
		}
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
			keys := make([]any, len(items))
			for i, item := range items {
				keys[i] = keyJSON(item)
			}
			values = map[string]any{"state": "value", "value": keys}
		}
		errorClass := ""
		if err != nil {
			errorClass = "collection"
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": errorClass,
			"value": map[string]any{"items": values, "failures": failures}}
	}
	return map[string]any{"cases": out}
}

func keyCollectionError(err error) string {
	if err.Error() == "collection pagination loop" {
		return "other"
	}
	var redfish *schemas.Error
	if errors.As(err, &redfish) && redfish.HTTPReturnedStatusCode == 0 {
		return "redfish"
	}
	return parityError(err)
}
