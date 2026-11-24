// Service singleton reads, twice on each actual owner; no state-changing API.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func serviceLinkObservation(item *schemas.Entity, err error) any {
	var value any
	if item != nil {
		value = parityValue(taskEntity(item))
	} else if err == nil {
		value = map[string]any{"state": "nil"}
	}
	return map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
}

func serviceLinkInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/ServiceLinkTests")
	must(err, "singleton manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, Kind, URI string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "singleton JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var read func() any
		if probe.Kind == "locations" {
			owner, err := schemas.GetCertificateService(c, probe.URI)
			must(err, "certificate service owner")
			read = func() any {
				item, err := owner.CertificateLocations()
				if item == nil {
					return serviceLinkObservation(nil, err)
				}
				return serviceLinkObservation(&item.Entity, err)
			}
		} else {
			owner, err := schemas.GetObject[gofish.Service](c, probe.URI)
			must(err, "service root owner")
			if probe.Kind == "account" {
				read = func() any {
					item, err := owner.AccountService()
					if item == nil {
						return serviceLinkObservation(nil, err)
					}
					return serviceLinkObservation(&item.Entity, err)
				}
			} else if probe.Kind == "certificate" {
				read = func() any {
					item, err := owner.CertificateService()
					if item == nil {
						return serviceLinkObservation(nil, err)
					}
					return serviceLinkObservation(&item.Entity, err)
				}
			} else {
				panic("unexpected singleton family")
			}
		}
		out[probe.ID] = map[string]any{"calls": []any{read(), read()}}
	}
	return map[string]any{"cases": out}
}
