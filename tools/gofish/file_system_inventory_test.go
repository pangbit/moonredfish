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

func TestStorageServiceDeclaredFileSystemInventory(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const catalog = service + "/Files/Inventory"
	const cursor = catalog + "?cursor=next"
	const first = catalog + "/B"
	const missing = catalog + "/unavailable"
	const second = catalog + "/A"
	bytes := int64(9007199254740993)
	if strconv.IntSize < 64 {
		bytes = 1024
	}
	secondBody := fmt.Sprintf(`{"@odata.id":%q,"Id":"A","BlockSizeBytes":null,"Capacity":{"Data":null}}`, second)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		service: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"FileSystems":{"@odata.id":%q},"Volumes":{"@odata.id":%q}}`,
			catalog, service+"/unrequested-volumes")),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],
			"Members@odata.nextLink":%q}`, first, missing, cursor)),
		cursor: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, second)),
		first: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"B","Name":"Demo filesystem",
			"BlockSizeBytes":4096,"Capacity":{"Data":{"AllocatedBytes":%d,"ConsumedBytes":0}},
			"RemainingCapacity":{"Data":{"AllocatedBytes":512}},
			"ExportedShares":{"@odata.id":%q},"Metrics":{"@odata.id":%q}}`,
			first, bytes, first+"/unrequested-shares", first+"/unrequested-metrics")),
		missing: driveVolumeReply(http.StatusNotFound, `{"error":{"code":"Base.1.0.ResourceMissingAtURI","message":"Synthetic file system unavailable"}}`),
		second:  driveVolumeReply(http.StatusOK, secondBody, secondBody),
	}}
	owner, err := schemas.GetStorageService(f, service)
	if err != nil || !slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected owner or implicit catalog GET: %+v %v %v", owner, err, f.calls)
	}
	items, err := owner.FileSystems()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ODataID != first || items[0].Name != "Demo filesystem" ||
		items[0].BlockSizeBytes == nil || *items[0].BlockSizeBytes != 4096 || items[0].Capacity.Data.AllocatedBytes == nil ||
		int64(*items[0].Capacity.Data.AllocatedBytes) != bytes || items[0].Capacity.Data.ConsumedBytes == nil ||
		*items[0].Capacity.Data.ConsumedBytes != 0 || items[1].ODataID != second || items[1].BlockSizeBytes != nil ||
		items[1].Capacity.Data.AllocatedBytes != nil {
		t.Fatalf("unexpected exact geometry, capacity, order or failure: %+v %v", items, err)
	}
	got := slices.Clone(f.calls[1:])
	want := []string{catalog, cursor, first, missing, second}
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("unexpected share, metrics, or unrelated inventory read: %v", f.calls)
	}
	direct, err := schemas.GetFileSystem(f, second)
	if err != nil || direct == nil || direct.ODataID != second || !slices.Equal(f.calls[6:], []string{second}) {
		t.Fatalf("unexpected direct metadata read: %+v %v %v", direct, err, f.calls)
	}
}

func TestStorageServiceFileSystemsDoNotUseNestedAlias(t *testing.T) {
	const service = "/redfish/v1/StorageServices/catalog/B"
	const catalog = service + "/supplied-file-systems"
	const uri = catalog + "/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		service: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Links":{"FileSystems":{"@odata.id":%q}}}`, catalog)),
		catalog: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, uri)),
		uri: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"@odata.id":%q,"Id":"0",
			"RemainingCapacity":{"Data":{"AllocatedBytes":512}}}`, uri)),
	}}
	owner, err := schemas.GetStorageService(f, service)
	if err != nil {
		t.Fatal(err)
	}
	items, err := owner.FileSystems()
	if err != nil || len(items) != 0 || !slices.Equal(f.calls, []string{service}) {
		t.Fatalf("unexpected inferred catalog or request: %+v %v %v", items, err, f.calls)
	}
	direct, err := schemas.ListReferencedFileSystems(f, catalog)
	if err != nil || len(direct) != 1 || direct[0].ODataID != uri || direct[0].BlockSizeBytes != nil ||
		direct[0].Capacity.Data.AllocatedBytes != nil || !slices.Equal(f.calls, []string{service, catalog, uri}) {
		t.Fatalf("unexpected supplied metadata or inferred capacity: %+v %v %v", direct, err, f.calls)
	}
}

func TestSavedFileSystemIdentifiersAndRecoverableSources(t *testing.T) {
	large := strconv.FormatInt(int64(^uint(0)>>1), 10)
	for _, tc := range []struct {
		body string
		want string
	}{
		{`{"Identifiers":[{"DurableName":"0007-Ab","DurableNameFormat":"FutureFormat"},null,{"DurableName":"0007-Ab"}],"RecoverableCapacitySourceCount":` + large + `,"CapacitySources@odata.count":2}`,
			`[[["0007-Ab","FutureFormat"],["",""],["0007-Ab",""]],` + large + `]`},
		{`{"Identifiers":[],"RecoverableCapacitySourceCount":0}`, `[[],0]`},
		{`{"Identifiers":null,"RecoverableCapacitySourceCount":null}`, `[null,null]`},
		{`{"Id":"A","CapacitySources":[{}],"CapacitySources@odata.count":3}`, `[null,null]`},
	} {
		var fs schemas.FileSystem
		if err := json.Unmarshal([]byte(tc.body), &fs); err != nil {
			t.Fatal(err)
		}
		var ids [][2]string
		if fs.Identifiers != nil {
			ids = make([][2]string, len(fs.Identifiers))
			for i, id := range fs.Identifiers {
				ids[i] = [2]string{id.DurableName, string(id.DurableNameFormat)}
			}
		}
		got, err := json.Marshal([...]any{ids, fs.RecoverableCapacitySourceCount})
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != tc.want {
			t.Errorf("file system inventory: got %s, want %s", got, tc.want)
		}
	}
}
