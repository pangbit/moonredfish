package main

import (
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestStoragePoolReportsOwnInlineCapacitySources(t *testing.T) {
	const a = "/redfish/v1/StorageServices/site/Pools/B"
	const b = "/redfish/v1/Systems/node/Storage/array/Pools/B"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		a: driveVolumeReply(http.StatusOK, `{"Id":"B","CapacitySources@odata.count":2,"CapacitySources":[
			{"ProvidedCapacity":{"Data":{"AllocatedBytes":9007199254740993,"ConsumedBytes":0}},
			 "ProvidingDrives":{"@odata.id":"/redfish/v1/StorageServices/site/unrequested-media"}}]}`),
		b: driveVolumeReply(http.StatusOK, `{"Id":"B","CapacitySources@odata.count":1,"CapacitySources":[
			{"ProvidedCapacity":{"Metadata":{"GuaranteedBytes":0}},
			 "ProvidingPools":{"@odata.id":"/redfish/v1/Systems/node/Storage/array/Pools/B/unrequested-pools"}}]}`),
	}}
	service, err := schemas.GetStoragePool(f, a)
	if err != nil || service == nil || service.CapacitySourcesCount != 2 || len(service.CapacitySources) != 1 {
		t.Fatalf("unexpected service pool sources: %+v %v", service, err)
	}
	subsystem, err := schemas.GetStoragePool(f, b)
	if err != nil || subsystem == nil || subsystem.CapacitySourcesCount != 1 || len(subsystem.CapacitySources) != 1 {
		t.Fatalf("unexpected subsystem pool sources: %+v %v", subsystem, err)
	}
	x, y := service.CapacitySources[0].ProvidedCapacity, subsystem.CapacitySources[0].ProvidedCapacity
	if x.Data.AllocatedBytes == nil || int64(*x.Data.AllocatedBytes) != 9007199254740993 ||
		x.Data.ConsumedBytes == nil || *x.Data.ConsumedBytes != 0 || x.Metadata.GuaranteedBytes != nil ||
		y.Metadata.GuaranteedBytes == nil || *y.Metadata.GuaranteedBytes != 0 || y.Data.AllocatedBytes != nil ||
		!slices.Equal(f.calls, []string{a, b}) {
		t.Fatalf("unexpected scoped capacity or provider GET: %+v %+v %v", x, y, f.calls)
	}
}

func TestStoragePoolCapacitySourceCountIsIndependent(t *testing.T) {
	const missing = "/redfish/v1/StorageServices/site/Pools/0"
	const unset = "/redfish/v1/StorageServices/site/Pools/1"
	const empty = "/redfish/v1/StorageServices/site/Pools/2"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		missing: driveVolumeReply(http.StatusOK, `{"CapacitySources":[{"ProvidedCapacity":null}]}`),
		unset:   driveVolumeReply(http.StatusOK, `{"CapacitySources@odata.count":null,"CapacitySources":null}`),
		empty:   driveVolumeReply(http.StatusOK, `{"CapacitySources@odata.count":0,"CapacitySources":[]}`),
	}}
	a, err := schemas.GetStoragePool(f, missing)
	if err != nil || a == nil || a.CapacitySourcesCount != 0 || len(a.CapacitySources) != 1 {
		t.Fatalf("unexpected omitted count: %+v %v", a, err)
	}
	b, err := schemas.GetStoragePool(f, unset)
	if err != nil || b == nil || b.CapacitySourcesCount != 0 || b.CapacitySources != nil {
		t.Fatalf("unexpected null count or list: %+v %v", b, err)
	}
	c, err := schemas.GetStoragePool(f, empty)
	if err != nil || c == nil || c.CapacitySourcesCount != 0 || c.CapacitySources == nil ||
		len(c.CapacitySources) != 0 || !slices.Equal(f.calls, []string{missing, unset, empty}) {
		t.Fatalf("unexpected explicit empty sources or requests: %+v %v %v", c, err, f.calls)
	}
}
