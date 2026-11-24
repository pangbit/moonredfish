// GET-only synthetic numeric AccountService policy reads. Never apply settings.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
	"strconv"
)

func policyUnsigned(value uint) any {
	return map[string]any{"state": "value", "decimal": strconv.FormatUint(uint64(value), 10)}
}
func policyOptionalUnsigned(value *uint) any {
	if value == nil {
		return map[string]any{"state": "nil"}
	}
	return policyUnsigned(*value)
}
func policyOptionalSigned(value *int) any {
	if value == nil {
		return map[string]any{"state": "nil"}
	}
	return map[string]any{"state": "value", "decimal": strconv.FormatInt(int64(*value), 10)}
}
func accountPolicyInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/AccountPolicyReadTests")
	must(err, "policy manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct{ Cases []struct{ ID, URI string } }
	must(json.NewDecoder(resp.Body).Decode(&manifest), "policy manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		var value any
		item, err := schemas.GetAccountService(c, probe.URI)
		if err == nil {
			value = map[string]any{
				"AccountLockoutCounterResetAfter":   policyUnsigned(item.AccountLockoutCounterResetAfter),
				"AccountLockoutCounterResetEnabled": parityValue(item.AccountLockoutCounterResetEnabled),
				"AccountLockoutDuration":            policyOptionalUnsigned(item.AccountLockoutDuration),
				"AccountLockoutThreshold":           policyOptionalUnsigned(item.AccountLockoutThreshold),
				"AuthFailureLoggingThreshold":       policyUnsigned(item.AuthFailureLoggingThreshold),
				"EnforcePasswordHistoryCount":       policyUnsigned(item.EnforcePasswordHistoryCount),
				"MaxPasswordLength":                 policyUnsigned(item.MaxPasswordLength),
				"MinPasswordLength":                 policyUnsigned(item.MinPasswordLength),
				"PasswordExpirationDays":            policyOptionalSigned(item.PasswordExpirationDays),
			}
		}
		out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
	}
	return map[string]any{"cases": out}
}
