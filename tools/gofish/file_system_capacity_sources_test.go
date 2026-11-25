package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestFileSystemReportsInlineCapacitySources(t *testing.T) {
	const uri = "/redfish/v1/StorageServices/site/FileSystems/0"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		uri: driveVolumeReply(http.StatusOK, `{"CapacitySources@odata.count":3,"CapacitySources":[
			{"ProvidedCapacity":{"Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":0},"Metadata":null},
			 "ProvidingPools":{"@odata.id":"/redfish/v1/StorageServices/site/unrequested-pools"}},
			{"ProvidedCapacity":{"Snapshot":{"AllocatedBytes":8192}},
			 "ProvidingVolumes":{"@odata.id":"/redfish/v1/StorageServices/site/unrequested-volumes"}}]}`),
	}}
	fs, err := schemas.GetFileSystem(f, uri)
	if err != nil || fs == nil || len(fs.CapacitySources) != 2 || fs.CapacitySourcesCount != 3 {
		t.Fatalf("unexpected source rows or reported count: %+v %v", fs, err)
	}
	a, b := fs.CapacitySources[0].ProvidedCapacity, fs.CapacitySources[1].ProvidedCapacity
	if a.Data.AllocatedBytes == nil || int64(*a.Data.AllocatedBytes) != 9007199254740993 || a.Data.ConsumedBytes == nil ||
		*a.Data.ConsumedBytes != 0 || a.Metadata.AllocatedBytes != nil || a.Snapshot.AllocatedBytes != nil ||
		b.Data.AllocatedBytes != nil || b.Snapshot.AllocatedBytes == nil || *b.Snapshot.AllocatedBytes != 8192 ||
		b.Snapshot.ConsumedBytes != nil || !slices.Equal(f.calls, []string{uri}) {
		t.Fatalf("unexpected capacity, ordering or provider request: %+v %+v %v", a, b, f.calls)
	}
}

func TestFileSystemCapacitySourcesDoNotSupplyCount(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/FileSystems/0"
	const unset = "/redfish/v1/StorageServices/site/FileSystems/1"
	const empty = "/redfish/v1/StorageServices/site/FileSystems/2"
	const rows = "/redfish/v1/StorageServices/site/FileSystems/3"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{}`),
		unset:   driveVolumeReply(http.StatusOK, `{"CapacitySources":null,"CapacitySources@odata.count":null}`),
		empty:   driveVolumeReply(http.StatusOK, `{"CapacitySources":[],"CapacitySources@odata.count":0}`),
		rows:    driveVolumeReply(http.StatusOK, `{"CapacitySources":[{},{"ProvidedCapacity":null}]}`),
	}}
	for _, uri := range []string{missing, unset} {
		fs, err := schemas.GetFileSystem(f, uri)
		if err != nil || fs == nil || fs.CapacitySources != nil || fs.CapacitySourcesCount != 0 {
			t.Fatalf("unexpected list or count for %s: %+v %v", uri, fs, err)
		}
	}
	a, err := schemas.GetFileSystem(f, empty)
	if err != nil || a == nil || a.CapacitySources == nil || len(a.CapacitySources) != 0 || a.CapacitySourcesCount != 0 {
		t.Fatalf("unexpected explicit empty: %+v %v", a, err)
	}
	b, err := schemas.GetFileSystem(f, rows)
	if err != nil || b == nil || len(b.CapacitySources) != 2 || b.CapacitySourcesCount != 0 ||
		!slices.Equal(f.calls, []string{missing, unset, empty, rows}) {
		t.Fatalf("unexpected count derivation or requests: %+v %v %v", b, err, f.calls)
	}
}
