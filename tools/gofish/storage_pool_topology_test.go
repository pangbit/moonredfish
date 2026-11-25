package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStoragePoolDirectAllocationAndOwningStorage(t *testing.T) {
	const pool = "/redfish/v1/StorageServices/site/Pools/0"
	const storage = "/redfish/v1/Systems/node/Storage/owner"
	const catalog = pool + "/Allocation/direct"
	const cursor = catalog + "?cursor=next"
	const first = catalog + "/A"
	const missing = catalog + "/unavailable"
	const second = catalog + "/B"
	bytes := int64(9007199254740993)
	if strconv.IntSize < 64 {
		bytes = 512
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		pool: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"AllocatedPools":{"@odata.id":%q},
			"AllocatedVolumes":{"@odata.id":%q},"Links":{"OwningStorageResource":{"@odata.id":%q}}}`,
			catalog, pool+"/unrequested-volumes", storage)),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],
			"Members@odata.nextLink":%q}`, first, missing, cursor)),
		cursor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, second)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"A",
			"Capacity":{"Data":{"AllocatedBytes":%d}},"AllocatedPools":{"@odata.id":%q}}`,
			first, bytes, first+"/unrequested-pools")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic allocated pool unavailable"}}`),
		second:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","Status":{"Health":"Warning"}}`, second)),
		storage: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"owner","Status":{"Health":"OK"},
			"StoragePools":{"@odata.id":%q}}`, storage, storage+"/unrequested-pool-catalog")),
	}}
	top, err := schemas.GetStoragePool(f, pool)
	if err != nil || !slices.Equal(f.calls, []string{pool}) {
		t.Fatalf("unexpected pool or implicit GET: %+v %v %v", top, err, f.calls)
	}
	children, err := top.AllocatedPools()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(children) != 2 || children[0].ODataID != first || children[1].ODataID != second || children[1].Status.Health != "Warning" ||
		children[0].Capacity.Data.AllocatedBytes == nil || int64(*children[0].Capacity.Data.AllocatedBytes) != bytes {
		t.Fatalf("unexpected order, exact capacity or partial child failure: %+v %v", children, err)
	}
	inferred, err := children[0].OwningStorageResource()
	got := slices.Clone(f.calls[1:])
	want := []string{catalog, cursor, first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if err != nil || inferred != nil || !slices.Equal(got, want) {
		t.Fatalf("unexpected owner inference or recursive GET: %+v %v %v", inferred, err, f.calls)
	}
	owner, err := top.OwningStorageResource()
	if err != nil || owner == nil || owner.ODataID != storage || owner.Status.Health != "OK" ||
		!slices.Equal(f.calls[6:], []string{storage}) {
		t.Fatalf("unexpected separately declared storage or extra requests: %+v %v %v", owner, err, f.calls)
	}
}

func TestStoragePoolTopologyDoesNotGuessFromNearbyLinks(t *testing.T) {
	const pool = "/redfish/v1/Systems/node/Storage/array/Pools/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		pool: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"OwningStorageResource":{"@odata.id":"/redfish/v1/Systems/node/Storage/array"},
			"AllocatedVolumes":{"@odata.id":%q},"Links":{"AllocatedPools":{"@odata.id":%q}}}`, pool+"/Volumes", pool+"/Pools")),
	}}
	top, err := schemas.GetStoragePool(f, pool)
	if err != nil {
		t.Fatal(err)
	}
	owner, ownerErr := top.OwningStorageResource()
	children, childrenErr := top.AllocatedPools()
	if ownerErr != nil || owner != nil || childrenErr != nil || len(children) != 0 || !slices.Equal(f.calls, []string{pool}) {
		t.Fatalf("unexpected guessed storage or allocation: %+v %v %+v %v %v", owner, ownerErr, children, childrenErr, f.calls)
	}
}
