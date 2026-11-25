package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStorageDeclaredEnclosuresAndHosts(t *testing.T) {
	const storage = "/redfish/v1/Systems/node/Storage/array"
	const enclosure = "/redfish/v1/Chassis/storage-enclosures/0"
	const unavailable = "/redfish/v1/Chassis/storage-enclosures/unavailable"
	const spare = "/redfish/v1/Chassis/storage-enclosures/1"
	const host = "/redfish/v1/StorageSystems/catalog/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		storage: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Volumes":{"@odata.id":%q},"Links":{
			"Enclosures":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}],
			"HostingStorageSystems":[{"@odata.id":%q}],"NVMeoFDiscoverySubsystems":[{"@odata.id":"/redfish/v1/Storage/ignored"}]}
		}`, storage+"/Volumes", enclosure, unavailable, spare, host)),
		enclosure: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","ChassisType":"StorageEnclosure",
			"Links":{"Drives":[{"@odata.id":%q}]}}`, enclosure, enclosure+"/Drives/0")),
		unavailable: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic enclosure unavailable"}}`),
		spare:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"1","Status":{"Health":"Warning"}}`, spare)),
		host: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Model":"Demo storage host",
			"Status":{"Health":"OK"},"Storage":{"@odata.id":%q}}`, host, host+"/Storage")),
	}}
	owner, err := schemas.GetStorage(f, storage)
	if err != nil || !slices.Equal(f.calls, []string{storage}) {
		t.Fatalf("unexpected owner or storage subresource GET: %+v %v %v", owner, err, f.calls)
	}
	items, err := owner.Enclosures()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != enclosure || items[0].ChassisType != "StorageEnclosure" ||
		items[1].ODataID != spare || items[1].Status.Health != "Warning" {
		t.Fatalf("unexpected enclosure order or partial failure: %+v %v", items, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{enclosure, unavailable, spare}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected discovery, inventory or host read: %v", f.calls)
	}
	hosts, err := owner.HostingStorageSystems()
	if err != nil || len(hosts) != 1 || hosts[0].ODataID != host || hosts[0].ID != items[0].ID ||
		hosts[0].Model != "Demo storage host" || !slices.Equal(f.calls[4:], []string{host}) {
		t.Fatalf("unexpected declared host or subresource request: %+v %v %v", hosts, err, f.calls)
	}
}

func TestStoragePlacementDoesNotFallBackOrDiscover(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{
			"Enclosures":[{"@odata.id":"/redfish/v1/Chassis/rack"}],
			"Links":{"HostingStorageSystems":null,"NVMeoFDiscoverySubsystems":[{"@odata.id":"/redfish/v1/Storage/ignored"}]}
		}`),
	}}
	owner, err := schemas.GetStorage(f, uri)
	if err != nil {
		t.Fatal(err)
	}
	enclosures, enclosureErr := owner.Enclosures()
	hosts, hostErr := owner.HostingStorageSystems()
	if enclosureErr != nil || hostErr != nil || len(enclosures) != 0 || len(hosts) != 0 ||
		!slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected inferred storage association or request: %+v %v %+v %v %v", enclosures, enclosureErr, hosts, hostErr, f.calls)
	}
}
