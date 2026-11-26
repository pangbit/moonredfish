package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"slices"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestSwordfishStoragePoolReportedCapacity(t *testing.T) {
	const owner = "/redfish/v1/StorageServices/catalog/B"
	const pools = owner + "/Pools"
	const next = pools + "?$skiptoken=second"
	const b, unavailable, a = pools + "/B", pools + "/unavailable", pools + "/A"
	allocated := int64(9007199254740993)
	if strconv.IntSize < 64 {
		allocated = 1073741824
	}
	consumed := allocated - 1
	aBody := `{"Id":"A","Capacity":null}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"StoragePools":{"@odata.id":%q},"Volumes":{"@odata.id":%q}}`, pools, owner+"/Exports")),
		pools: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, b, unavailable, next)),
		next:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, a)),
		b: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"B","Status":{"Health":"Warning"},"Capacity":{
				"Data":{"AllocatedBytes":%d,"ConsumedBytes":%d,"GuaranteedBytes":0,"ProvisionedBytes":null},
				"Metadata":null,"Snapshot":{"AllocatedBytes":0},"IsThinProvisioned":false},
			"AllocatedVolumes":{"@odata.id":"/redfish/v1/StorageServices/ignored/volumes"},
			"CapacitySources":[{"ProvidingDrives":{"@odata.id":"/redfish/v1/StorageServices/ignored/media"}}],
			"Metrics":{"@odata.id":"/redfish/v1/StorageServices/ignored/metrics"}
		}`, allocated, consumed)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		a:           driveVolumeReply(http.StatusOK, aBody, aBody),
	}}
	service, err := schemas.GetStorageService(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	items, err := service.StoragePools()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "B" || items[1].ID != "A" || items[0].Status.Health != "Warning" {
		t.Fatalf("unexpected storage pool order, status or unavailable URI: %+v %v", items, err)
	}
	cap := items[0].Capacity
	if cap.Data.AllocatedBytes == nil || int64(*cap.Data.AllocatedBytes) != allocated ||
		cap.Data.ConsumedBytes == nil || int64(*cap.Data.ConsumedBytes) != consumed ||
		cap.Data.GuaranteedBytes == nil || *cap.Data.GuaranteedBytes != 0 ||
		cap.Data.ProvisionedBytes != nil || cap.Metadata.ConsumedBytes != nil ||
		cap.Snapshot.AllocatedBytes == nil || *cap.Snapshot.AllocatedBytes != 0 ||
		cap.Snapshot.ConsumedBytes != nil || cap.IsThinProvisioned {
		t.Fatalf("unexpected reported capacity fields: %+v", cap)
	}
	direct, err := schemas.GetStoragePool(f, a)
	if err != nil || direct == nil || direct.ID != "A" || direct.Capacity.Data.AllocatedBytes != nil {
		t.Fatalf("unexpected direct pool result: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, pools, next, b, unavailable, a, a}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected pool backing, allocation, metric or provisioning read: %v", f.calls)
	}
}

func TestSwordfishPoolAllocatedVolumes(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const owner = service + "/Pools/B"
	const collection = owner + "/Allocated"
	const next = collection + "?cursor=second"
	const first, unavailable, last = service + "/Exports/disk0", collection + "/unavailable", collection + "/disk1"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		owner:      driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"AllocatedVolumes":{"@odata.id":%q},"AllocatedPools":{"@odata.id":%q},"Links":{"OwningStorageResource":{"@odata.id":%q}}}`, collection, owner+"/OtherPools", service)),
		collection: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, unavailable, next)),
		next:       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"disk0","CapacityBytes":536870912,"RAIDType":"RAID1",
			"Links":{"Drives":[{"@odata.id":%q}]}
		}`, first, service+"/Media/0")),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		last: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"disk1","CapacityBytes":null,"VolumeType":"VendorLayout",
			"Links":{"StoragePools":[{"@odata.id":%q}]}
		}`, last, owner)),
	}}
	pool, err := schemas.GetStoragePool(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(f.calls, []string{owner}) {
		t.Fatalf("unexpected lookup before the explicit read: %v", f.calls)
	}
	volumes, err := pool.AllocatedVolumes()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(volumes) != 2 || volumes[0].ODataID != first || volumes[1].ODataID != last {
		t.Fatalf("unexpected collection order or unreadable volume URI: %+v %v", volumes, err)
	}
	if volumes[0].CapacityBytes == nil || *volumes[0].CapacityBytes != 536870912 || volumes[0].RAIDType != "RAID1" ||
		volumes[1].CapacityBytes != nil || volumes[1].VolumeType != "VendorLayout" {
		t.Fatalf("unexpected reported volume fields: %+v", volumes)
	}
	actual := slices.Clone(f.calls)
	expected := []string{owner, collection, next, first, unavailable, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected parent, declared pools or drive read: %v", f.calls)
	}
}

func TestSwordfishPoolVolumesDoNotInferDeclaration(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const owner = service + "/Pools/B"
	for _, body := range []string{
		`{"Volumes":{"@odata.id":"/redfish/v1/StorageServices/catalog/B/Exports"}}`,
		`{"AllocatedVolumes":null}`,
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			owner: driveVolumeReply(http.StatusOK, body),
		}}
		pool, err := schemas.GetStoragePool(f, owner)
		if err != nil {
			t.Fatal(err)
		}
		volumes, err := pool.AllocatedVolumes()
		if err != nil || volumes != nil || !slices.Equal(f.calls, []string{owner}) {
			t.Fatalf("unknown allocation collection was inferred: %v %v %v", volumes, err, f.calls)
		}
	}
}

func TestComputeStorageDeclaredPools(t *testing.T) {
	const system = "/redfish/v1/Systems/node"
	const storage = system + "/Storage"
	const array = storage + "/array"
	const pools = array + "/Pools"
	const next = pools + "?cursor=second"
	const first, unavailable, last = pools + "/B", pools + "/unavailable", pools + "/A"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		system:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Storage":{"@odata.id":%q}}`, storage)),
		storage: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, array)),
		array: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"array","StoragePools":{"@odata.id":%q},"Volumes":{"@odata.id":%q},
			"Drives":[{"@odata.id":"/redfish/v1/Chassis/rack/Drives/0"}]
		}`, pools, array+"/Volumes")),
		pools: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, first, unavailable, next)),
		next:  driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, last)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"@odata.id":%q,"Id":"B","Status":{"Health":"OK"},"Capacity":{"Data":{"AllocatedBytes":1073741824}},
			"AllocatedVolumes":{"@odata.id":%q}
		}`, first, first+"/Allocated")),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		last:        driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"A","Capacity":null}`, last)),
	}}
	compute, err := schemas.GetComputerSystem(f, system)
	if err != nil {
		t.Fatal(err)
	}
	subsystems, err := compute.Storage()
	if err != nil || len(subsystems) != 1 || subsystems[0].ID != "array" ||
		!slices.Equal(f.calls, []string{system, storage, array}) {
		t.Fatalf("unexpected compute storage or implicit GET: %+v %v %v", subsystems, err, f.calls)
	}
	items, err := subsystems[0].StoragePools()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[1].ODataID != last {
		t.Fatalf("unexpected reported pool order or failure: %+v %v", items, err)
	}
	if items[0].Capacity.Data.AllocatedBytes == nil || *items[0].Capacity.Data.AllocatedBytes != 1073741824 ||
		items[0].Status.Health != "OK" || items[1].Capacity.Data.AllocatedBytes != nil {
		t.Fatalf("unexpected reported pool capacity or health: %+v", items)
	}
	actual := slices.Clone(f.calls)
	expected := []string{system, storage, array, pools, next, first, unavailable, last}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected service, allocation, volume or drive lookup: %v", f.calls)
	}
}

func TestComputeStorageMissingDeclaredPools(t *testing.T) {
	const uri = "/redfish/v1/Systems/node/Storage/array"
	for _, body := range []string{
		`{"Volumes":{"@odata.id":"/redfish/v1/Systems/node/Storage/array/Volumes"},"Links":{"StoragePools":[{"@odata.id":"/redfish/v1/StorageServices/demo/Pools/B"}]}}`,
		`{"StoragePools":null}`,
	} {
		f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
			uri: driveVolumeReply(http.StatusOK, body),
		}}
		storage, err := schemas.GetStorage(f, uri)
		if err != nil {
			t.Fatal(err)
		}
		items, err := storage.StoragePools()
		if err != nil || items != nil || !slices.Equal(f.calls, []string{uri}) {
			t.Fatalf("unexpected fallback from an unadvertised pool collection: %+v %v %v", items, err, f.calls)
		}
	}
}

func TestSavedStoragePoolTypes(t *testing.T) {
	for _, tc := range []struct {
		body string
		want string
	}{
		{`{"PoolType":["Block",null,"FuturePool"],"SupportedPoolTypes":["File","Block","File"],"SupportedProvisioningPolicies":["Thin","",null,"FuturePolicy"],"SupportedRAIDTypes":["RAID6","FutureRAID","RAID1","RAID6"]}`,
			`[["Block","","FuturePool"],["File","Block","File"],["Thin","","","FuturePolicy"],["RAID6","FutureRAID","RAID1","RAID6"]]`},
		{`{"PoolType":["Object"]}`, `[["Object"],null,null,null]`},
		{`{"SupportedPoolTypes":["File"],"Capacity":{"IsThinProvisioned":true}}`, `[null,["File"],null,null]`},
		{`{"PoolType":[],"SupportedPoolTypes":[],"SupportedProvisioningPolicies":[],"SupportedRAIDTypes":[]}`, `[[],[],[],[]]`},
		{`{"PoolType":null,"SupportedPoolTypes":null,"SupportedProvisioningPolicies":null,"SupportedRAIDTypes":null}`, `[null,null,null,null]`},
		{`{}`, `[null,null,null,null]`},
	} {
		var pool schemas.StoragePool
		if err := json.Unmarshal([]byte(tc.body), &pool); err != nil {
			t.Fatal(err)
		}
		got, err := json.Marshal([...]any{pool.PoolType, pool.SupportedPoolTypes, pool.SupportedProvisioningPolicies, pool.SupportedRAIDTypes})
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != tc.want {
			t.Errorf("reported pool types and capabilities: got %s, want %s", got, tc.want)
		}
	}
}

func TestSavedStoragePoolBlockSizesAndIdentifier(t *testing.T) {
	maxUint := strconv.FormatUint(uint64(^uint(0)), 10)
	for _, tc := range []struct {
		body string
		want string
	}{
		{`{"MaxBlockSizeBytes":` + maxUint + `,"BlockSizeBytes":512,"Identifier":{"DurableName":"0007-Ab","DurableNameFormat":"FutureFormat"}}`,
			`[` + maxUint + `,512,"0007-Ab","FutureFormat"]`},
		{`{"BlockSizeBytes":0}`, `[null,0,"",""]`},
		{`{"MaxBlockSizeBytes":0}`, `[0,null,"",""]`},
		{`{"MaxBlockSizeBytes":null,"BlockSizeBytes":null,"Identifier":null}`, `[null,null,"",""]`},
		{`{"Id":"A","Identifiers":[{"DurableName":"other"}]}`, `[null,null,"",""]`},
	} {
		var pool schemas.StoragePool
		if err := json.Unmarshal([]byte(tc.body), &pool); err != nil {
			t.Fatal(err)
		}
		got, err := json.Marshal([...]any{pool.MaxBlockSizeBytes, pool.BlockSizeBytes, pool.Identifier.DurableName, pool.Identifier.DurableNameFormat})
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != tc.want {
			t.Errorf("reported block sizes and identifier: got %s, want %s", got, tc.want)
		}
	}
}

func TestSavedStoragePoolReductionFlags(t *testing.T) {
	for _, tc := range []struct {
		body string
		want [4]bool
	}{
		{`{"Compressed":false,"CompressionEnabled":true,"Deduplicated":true,"DeduplicationEnabled":false}`, [4]bool{false, true, true, false}},
		{`{"Compressed":true,"CompressionEnabled":false,"Deduplicated":false,"DeduplicationEnabled":true}`, [4]bool{true, false, false, true}},
		{`{"Compressed":null,"DeduplicationEnabled":null}`, [4]bool{}},
		{`{"CompressionEnabled":null,"Deduplicated":null}`, [4]bool{}},
		{`{}`, [4]bool{}},
	} {
		var pool schemas.StoragePool
		if err := json.Unmarshal([]byte(tc.body), &pool); err != nil {
			t.Fatal(err)
		}
		got := [4]bool{pool.Compressed, pool.CompressionEnabled, pool.Deduplicated, pool.DeduplicationEnabled}
		if got != tc.want {
			t.Errorf("saved pool flags from %s: got %v, want %v", tc.body, got, tc.want)
		}
	}
}

func TestSavedStoragePoolChildDefaults(t *testing.T) {
	for _, tc := range []struct {
		body string
		want [2]bool
	}{
		{`{"Compressed":true,"CompressionEnabled":true,"DefaultCompressionBehavior":false,"Deduplicated":false,"DeduplicationEnabled":false,"DefaultDeduplicationBehavior":true}`, [2]bool{false, true}},
		{`{"DefaultCompressionBehavior":true,"DefaultDeduplicationBehavior":false}`, [2]bool{true, false}},
		{`{"CompressionEnabled":true,"DefaultDeduplicationBehavior":null}`, [2]bool{}},
		{`{"Deduplicated":true,"DefaultCompressionBehavior":null}`, [2]bool{}},
	} {
		var pool schemas.StoragePool
		if err := json.Unmarshal([]byte(tc.body), &pool); err != nil {
			t.Fatal(err)
		}
		got := [2]bool{pool.DefaultCompressionBehavior, pool.DefaultDeduplicationBehavior}
		if got != tc.want {
			t.Errorf("saved pool child defaults from %s: got %v, want %v", tc.body, got, tc.want)
		}
	}
}
