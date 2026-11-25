package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDrivePoolMembershipAndPoolDedicatedSpares(t *testing.T) {
	const member = "/redfish/v1/Chassis/rack/Drives/member"
	const pool = "/redfish/v1/StorageServices/local/Pools/0"
	const spareA = "/redfish/v1/Chassis/rack/Drives/pool-spare-A"
	const absent = "/redfish/v1/Chassis/rack/Drives/unavailable"
	const spareB = "/redfish/v1/Chassis/rack/Drives/pool-spare-B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		member: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"StoragePools":[{"@odata.id":%q}],
			"Volumes":[{"@odata.id":"/redfish/v1/Systems/node/Storage/array/Volumes/unrequested"}]}}`, pool)),
		pool: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0","Status":{"Health":"OK"},
			"Links":{"DedicatedSpareDrives":[{"@odata.id":%q},{"@odata.id":%q},{"@odata.id":%q}]},
			"AllocatedVolumes":{"@odata.id":%q}}`, pool, spareA, absent, spareB, pool+"/Volumes")),
		spareA: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"spare-A","CapacityBytes":1073741824,"BlockSizeBytes":4096}`, spareA)),
		absent: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic pool spare unavailable"}}`),
		spareB: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"spare-B","CapacityBytes":536870912,"BlockSizeBytes":512}`, spareB)),
	}}
	disk, err := schemas.GetDrive(f, member)
	if err != nil || !slices.Equal(f.calls, []string{member}) {
		t.Fatalf("unexpected disk or implicit membership read: %+v %v %v", disk, err, f.calls)
	}
	pools, err := disk.StoragePools()
	if err != nil || len(pools) != 1 || pools[0].ODataID != pool || pools[0].Status.Health != "OK" ||
		!slices.Equal(f.calls, []string{member, pool}) {
		t.Fatalf("unexpected pool summary or request: %+v %v %v", pools, err, f.calls)
	}
	items, err := pools[0].DedicatedSpareDrives()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[absent]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != spareA || items[0].CapacityBytes == nil || *items[0].CapacityBytes != 1073741824 ||
		items[0].BlockSizeBytes == nil || *items[0].BlockSizeBytes != 4096 || items[1].ODataID != spareB ||
		items[1].BlockSizeBytes == nil || *items[1].BlockSizeBytes != 512 {
		t.Fatalf("unexpected dedicated spare order, geometry or error: %+v %v", items, err)
	}
	reverse, err := items[0].StoragePools()
	got := slices.Clone(f.calls[2:])
	want := []string{spareA, absent, spareB}
	slices.Sort(got)
	slices.Sort(want)
	if err != nil || len(reverse) != 0 || !slices.Equal(got, want) {
		t.Fatalf("unexpected inferred membership or volume GET: %+v %v %v", reverse, err, f.calls)
	}
}

func TestDriveAndPoolLinksDoNotFallbackToVolumes(t *testing.T) {
	const member = "/redfish/v1/Chassis/rack/Drives/member"
	const pool = "/redfish/v1/StorageServices/local/Pools/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		member: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"StoragePools":[{"@odata.id":%q}],"Links":{"Volumes":[{"@odata.id":%q}]}
		}`, pool, pool+"/Volumes/0")),
		pool: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"DedicatedSpareDrives":null},"AllocatedVolumes":{"@odata.id":%q}}`, pool+"/Volumes")),
	}}
	disk, err := schemas.GetDrive(f, member)
	if err != nil {
		t.Fatal(err)
	}
	owner, err := schemas.GetStoragePool(f, pool)
	if err != nil {
		t.Fatal(err)
	}
	pools, poolsErr := disk.StoragePools()
	spares, sparesErr := owner.DedicatedSpareDrives()
	if poolsErr != nil || len(pools) != 0 || sparesErr != nil || len(spares) != 0 || !slices.Equal(f.calls, []string{member, pool}) {
		t.Fatalf("unexpected fallback or volume reach: %+v %v %+v %v %v", pools, poolsErr, spares, sparesErr, f.calls)
	}
}
