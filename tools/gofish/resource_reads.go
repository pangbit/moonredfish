// Synthetic typed GETs and existing certificate navigation; no certificate/key operations.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func resourceReadInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/ResourceReadTests")
	must(err, "read manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, Kind, URI string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "read manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var val any
		var err error
		switch probe.Kind {
		case "account":
			var item *schemas.ManagerAccount
			item, err = schemas.GetManagerAccount(c, probe.URI)
			if err == nil {
				val = accountAccountJSON(item)
			}
		case "role":
			var item *schemas.Role
			item, err = schemas.GetRole(c, probe.URI)
			if err == nil {
				val = accountRoleJSON(item)
			}
		case "certificate", "spdm", "spdm_decimal", "subjects":
			var owner *schemas.Certificate
			owner, err = schemas.GetCertificate(c, probe.URI)
			if err == nil {
				switch probe.Kind {
				case "certificate":
					val = certificateJSON(owner)
				case "spdm":
					val = map[string]any{"SlotId": actionOptional(owner.SPDM.SlotID)}
				case "spdm_decimal":
					val = map[string]any{"SlotId": policyOptionalSigned(owner.SPDM.SlotID)}
				case "subjects":
					var items []*schemas.Certificate
					items, err = owner.Subjects()
					val = bootItems(items, certificateJSON)
				}
			}
		case "service":
			var root *gofish.Service
			root, err = schemas.GetObject[gofish.Service](c, probe.URI)
			if err == nil {
				var item *schemas.CertificateService
				item, err = root.CertificateService()
				if item == nil {
					val = map[string]any{"state": "nil"}
				} else {
					val = parityValue(taskEntity(&item.Entity))
				}
			}
		case "locations":
			var owner *schemas.CertificateService
			owner, err = schemas.GetCertificateService(c, probe.URI)
			if err == nil {
				var item *schemas.CertificateLocations
				item, err = owner.CertificateLocations()
				if item == nil {
					val = map[string]any{"state": "nil"}
				} else {
					val = parityValue(taskEntity(&item.Entity))
				}
			}
		case "located":
			var owner *schemas.CertificateLocations
			owner, err = schemas.GetCertificateLocations(c, probe.URI)
			if err == nil {
				var items []*schemas.Certificate
				items, err = owner.Certificates()
				val = bootItems(items, certificateJSON)
			}
		case "database_certificates":
			var owner *schemas.SecureBootDatabase
			owner, err = schemas.GetSecureBootDatabase(c, probe.URI)
			if err == nil {
				var items []*schemas.Certificate
				items, err = owner.Certificates()
				val = bootItems(items, certificateJSON)
			}
		case "system_certificates", "boot_certificates":
			var owner *schemas.ComputerSystem
			owner, err = schemas.GetComputerSystem(c, probe.URI)
			if err == nil {
				var items []*schemas.Certificate
				if probe.Kind == "boot_certificates" {
					items, err = owner.Boot.Certificates(c)
				} else {
					items, err = owner.Certificates()
				}
				val = bootItems(items, certificateJSON)
			}
		default:
			panic("unexpected read fixture operation")
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": val}
	}
	return map[string]any{"cases": out}
}
