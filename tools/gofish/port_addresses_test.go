package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestPortInterfaceAddresses(t *testing.T) {
	const base = "/redfish/v1/Systems/demo/EthernetInterfaces/"
	first, missing, last := base+"2", base+"unavailable", base+"1"
	body := fmt.Sprintf(`{"Id":"p1","LinkStatus":"LinkUp","Links":{"EthernetInterfaces":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]}}`, first, missing, last)
	var port schemas.Port
	if err := json.Unmarshal([]byte(body), &port); err != nil {
		t.Fatal(err)
	}
	port.SetClient(&driveVolumeFixture{routes: map[string]*schemas.TestClient{
		first:   driveVolumeReply(200, `{"Id":"2","IPv4Addresses":[{"Address":"192.0.2.9","AddressOrigin":"DHCP"},{"Address":"192.0.2.4","AddressOrigin":"Static"}],"IPv6Addresses":[{"Address":"2001:db8::2","AddressOrigin":"SLAAC"}],"IPv4StaticAddresses":[{"Address":"198.51.100.1"}]}`),
		missing: driveVolumeReply(404, `{}`),
		last:    driveVolumeReply(200, `{"Id":"1","IPv4Addresses":[]}`),
	}})
	interfaces, err := port.EthernetInterfaces()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected the missing interface URI and HTTP 404, got %v", err)
	}
	if string(port.LinkStatus) != "LinkUp" || len(interfaces) != 2 || interfaces[0].ID != "2" || interfaces[1].ID != "1" {
		t.Fatalf("unexpected port state or interface order")
	}
	v4, v6 := interfaces[0].IPv4Addresses, interfaces[0].IPv6Addresses
	if len(v4) != 2 || v4[0].Address != "192.0.2.9" || v4[0].AddressOrigin != "DHCP" || v4[1].Address != "192.0.2.4" || v4[1].AddressOrigin != "Static" ||
		len(v6) != 1 || v6[0].Address != "2001:db8::2" || v6[0].AddressOrigin != "SLAAC" {
		t.Fatalf("unexpected current address inventory: %v, %v", v4, v6)
	}
	if static := interfaces[0].IPv4StaticAddresses; len(static) != 1 || static[0].Address != "198.51.100.1" {
		t.Fatal("expected the separately configured static address")
	}
	if interfaces[1].IPv4Addresses == nil || len(interfaces[1].IPv4Addresses) != 0 || interfaces[1].IPv6Addresses != nil {
		t.Fatal("expected an empty IPv4 list and an unreported IPv6 list")
	}
}
