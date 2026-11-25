package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSwordfishServiceScopedDrivesAndVolumes(t *testing.T) {
	const owner = "/redfish/v1/StorageServices/catalog/B"
	const drives, volumes = owner + "/Media", owner + "/Exports"
	const next = drives + "?$skiptoken=second"
	const first, missing, last, exported = drives + "/disk0", drives + "/unavailable", drives + "/disk1", volumes + "/disk0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Drives":{"@odata.id":%q},"Volumes":{"@odata.id":%q},"StoragePools":{"@odata.id":%q},"StorageSubsystems":[{"@odata.id":"/redfish/v1/Systems/demo/Storage/1"}]}`, drives, volumes, owner+"/Pools")),
		drives:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, missing, next)),
		next:    driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first:   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Id":"disk0","CapacityBytes":1073741824,"BlockSizeBytes":4096,"Model":"Demo SSD","MediaType":"SSD","Protocol":"NVMe","Metrics":{"@odata.id":%q}}`, first+"/Telemetry")),
		missing: driveVolumeReply(http.StatusNotFound, `{}`),
		last:    driveVolumeReply(http.StatusOK, `{"Id":"disk1","CapacityBytes":null}`),
		volumes: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, exported)),
		exported: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"disk0","CapacityBytes":536870912,"RAIDType":"RAID1","VolumeType":"Mirrored",
			"Links":{"Drives":[{"@odata.id":%q}]},"Actions":{"#Volume.Initialize":{"target":"/redfish/v1/StorageServices/Actions/ignored"}}
		}`, first)),
	}}
	storage, err := schemas.GetStorageService(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := storage.Drives()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "disk0" || items[1].ID != "disk1" {
		t.Fatalf("unexpected service media order or failed member: %+v %v", items, err)
	}
	if items[0].CapacityBytes == nil || *items[0].CapacityBytes != 1073741824 ||
		items[0].BlockSizeBytes == nil || *items[0].BlockSizeBytes != 4096 ||
		items[0].MediaType != "SSD" || items[0].Protocol != "NVMe" || items[1].CapacityBytes != nil {
		t.Fatalf("unexpected service-scoped media metadata: %+v", items)
	}
	logical, err := storage.Volumes()
	if err != nil || len(logical) != 1 || logical[0].ID != items[0].ID ||
		logical[0].CapacityBytes == nil || *logical[0].CapacityBytes != 536870912 ||
		logical[0].RAIDType != "RAID1" || logical[0].VolumeType != "Mirrored" {
		t.Fatalf("unexpected separately scoped volume metadata: %+v %v", logical, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, drives, next, first, missing, last, volumes, exported}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected device, export, provisioning or metrics request: %v", f.calls)
	}
}
