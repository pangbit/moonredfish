package main

import (
	"encoding/json"
	"errors"
	"net/http"
	"os"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func readStorageGroupArchive(t *testing.T) map[string]json.RawMessage {
	t.Helper()
	data, err := os.ReadFile("../fixtures/storage-group-mappings.json")
	if err != nil {
		t.Fatal(err)
	}
	var archive struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &archive); err != nil {
		t.Fatal(err)
	}
	return archive.Resources
}

func TestStorageGroupVolumeMappings(t *testing.T) {
	const owner = "/redfish/v1/Storage/array"
	const groups = owner + "/AccessSets"
	const volumes = owner + "/Disks"
	const missing = groups + "/unavailable"
	resources := readStorageGroupArchive(t)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range resources {
		f.routes[uri] = driveVolumeReply(200, string(body))
	}
	f.routes[missing] = driveVolumeReply(404, "{}")
	// Volume 41 is mapped by both groups. Only explicit Volume calls read it.
	f.routes[volumes+"/41"] = driveVolumeReply(200, string(resources[volumes+"/41"]), string(resources[volumes+"/41"]))
	storage, err := schemas.GetStorage(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	found, err := storage.StorageGroups()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected a single 404 at %s, got %v", missing, err)
	}
	if len(found) != 2 || found[0].ID != "B" || found[0].Name != "Batch clients" || found[1].ID != "A" || found[1].Name != "Archive clients" {
		t.Fatalf("unexpected storage group inventory: %v", found)
	}
	want := []string{owner, groups, groups + "?page=2", groups + "/B", missing, groups + "/A"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("group discovery GETs %v, want %v", f.calls, want)
	}
	f.calls = nil
	for i, targets := range [][]struct{ lun, id string }{
		{{"0007", "41"}, {"0", "09"}}, {{"2", "41"}},
	} {
		rows := found[i].MappedVolumes
		if len(rows) != len(targets) {
			t.Fatalf("group %s returned %d mappings", found[i].ID, len(rows))
		}
		for j, target := range targets {
			volume, err := rows[j].Volume(f)
			if err != nil || volume == nil || volume.ID != target.id || rows[j].LogicalUnitNumber != target.lun {
				t.Fatalf("unexpected mapping for group %s row %d, error %v", found[i].ID, j, err)
			}
		}
	}
	if !slices.Equal(f.calls, []string{volumes + "/41", volumes + "/09", volumes + "/41"}) {
		t.Fatalf("explicit volume GETs %v", f.calls)
	}
}

func TestVolumeReplicaInfo(t *testing.T) {
	const disks = "/redfish/v1/Storage/array/Disks/"
	saved := readStorageGroupArchive(t)
	for _, tc := range []struct {
		id    string
		role  schemas.ReplicaRole
		state schemas.ReplicaState
	}{
		{"73", schemas.TargetReplicaRole, schemas.UnsynchronizedReplicaState},
		{"41", "", ""},
		{"09", "", ""},
	} {
		var volume schemas.Volume
		if err := json.Unmarshal(saved[disks+tc.id], &volume); err != nil {
			t.Fatal(err)
		}
		if volume.ID != tc.id || volume.ReplicaInfo.ReplicaRole != tc.role || volume.ReplicaInfo.ReplicaState != tc.state {
			t.Fatalf("unexpected replica role or state on volume %s", tc.id)
		}
	}
}

func TestVolumeIdentifiers(t *testing.T) {
	const disks = "/redfish/v1/Storage/array/Disks/"
	uuid := schemas.Identifier{DurableName: "00000000-0000-4000-8000-00000000aBcD", DurableNameFormat: schemas.UUIDDurableNameFormat}
	nsid := schemas.Identifier{DurableName: "0007", DurableNameFormat: schemas.NSIDDurableNameFormat}
	vendor := schemas.Identifier{DurableName: " Demo/Slot-A ", DurableNameFormat: "VendorLabel"}
	saved := readStorageGroupArchive(t)
	for _, tc := range []struct {
		id   string
		want []schemas.Identifier
	}{
		{"73", []schemas.Identifier{uuid, nsid, uuid, vendor}},
		{"41", []schemas.Identifier{nsid}},
	} {
		var volume schemas.Volume
		if err := json.Unmarshal(saved[disks+tc.id], &volume); err != nil {
			t.Fatal(err)
		}
		if volume.ID != tc.id || !slices.Equal(volume.Identifiers, tc.want) {
			t.Fatalf("volume %s: identity, identifier order or values differed", tc.id)
		}
	}
	for _, tc := range []struct {
		body string
		want []schemas.Identifier
	}{
		{`{}`, nil}, {`{"Identifiers":null}`, nil}, {`{"Identifiers":[]}`, []schemas.Identifier{}},
		{`{"Identifiers":[null,{},{"DurableName":null,"DurableNameFormat":""},{"DurableName":"","DurableNameFormat":null}]}`,
			[]schemas.Identifier{{}, {}, {}, {}}},
	} {
		var volume schemas.Volume
		if err := json.Unmarshal([]byte(tc.body), &volume); err != nil {
			t.Fatal(err)
		}
		if (volume.Identifiers == nil) != (tc.want == nil) || !slices.Equal(volume.Identifiers, tc.want) {
			t.Fatalf("unexpected identifier defaults for %s", tc.body)
		}
	}
}

func TestVolumeDeclaredStorageGroups(t *testing.T) {
	const disks = "/redfish/v1/Storage/array/Disks/"
	const sets = "/redfish/v1/Storage/array/AccessSets/"
	const missing = sets + "volume-group-missing"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	volume, err := schemas.GetVolume(f, disks+"73")
	if err != nil {
		t.Fatal(err)
	}
	groups, err := volume.StorageGroups()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(groups) != 2 || groups[0].ID != "A" || groups[0].Name != "Archive clients" ||
		groups[1].ID != "B" || len(groups[1].MappedVolumes) != 2 || groups[1].MappedVolumes[0].LogicalUnitNumber != "0007" {
		t.Fatal("expected group A, then B with its reported LUN mapping")
	}
	batch := groups[1].Status
	if batch.Health != schemas.OKHealth || batch.HealthRollup != schemas.WarningHealth || batch.State != schemas.EnabledState {
		t.Fatal("unexpected status for storage group B")
	}
	if volume.Status.Health != schemas.WarningHealth || volume.Status.State != schemas.StandbyOfflineState {
		t.Fatal("unexpected status for member volume 73")
	}
	absent := groups[0].Status
	if absent.Health != "" || absent.HealthRollup != "" || absent.State != "" {
		t.Fatal("unexpected Go defaults for missing group A status")
	}
	want := []string{disks + "73", sets + "A", missing, sets + "B"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("volume and group reads %v, want %v", f.calls, want)
	}
	// B lists 09 in Volumes. Both A and B map LUNs to 41.
	for _, id := range []string{"09", "41"} {
		f.calls = nil
		other, err := schemas.GetVolume(f, disks+id)
		if err != nil {
			t.Fatal(err)
		}
		if got, err := other.StorageGroups(); err != nil || got != nil || !slices.Equal(f.calls, []string{disks + id}) {
			t.Fatalf("volume %s inferred groups: %v, %v, reads %v", id, got, err, f.calls)
		}
	}
}

func TestStorageGroupDeclaredVolumes(t *testing.T) {
	const owner = "/redfish/v1/Storage/array/AccessSets/B"
	const base = "/redfish/v1/Storage/array/Disks/"
	const missing = base + "unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(200, string(body))
	}
	f.routes[missing] = driveVolumeReply(404, "{}")
	group, err := schemas.GetStorageGroup(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	volumes, err := group.Volumes()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("wanted one missing volume, got %v", err)
	}
	if len(volumes) != 2 || volumes[0].ID != "09" || volumes[1].ID != "73" {
		t.Fatal("expected declared volumes 09 and 73 in order")
	}
	want := []string{owner, base + "09", missing, base + "73"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("GETs %v, want %v", f.calls, want)
	}
}

func TestStorageGroupUndeclaredVolumes(t *testing.T) {
	f := &driveVolumeFixture{}
	const mapped = `"MappedVolumes":[{"LogicalUnitNumber":"7","Volume":{"@odata.id":"/redfish/v1/Volumes/41"}}]`
	for _, body := range []string{`{` + mapped + `}`, `{"Volumes":null,` + mapped + `}`, `{"Volumes":[],` + mapped + `}`} {
		var group schemas.StorageGroup
		if err := json.Unmarshal([]byte(body), &group); err != nil {
			t.Fatal(err)
		}
		group.SetClient(f)
		if vols, err := group.Volumes(); err != nil || vols != nil || len(f.calls) != 0 {
			t.Fatalf("expected no volume reads, got %v, %v", f.calls, err)
		}
	}
}

func TestStorageServiceHostingSystem(t *testing.T) {
	const services = "/redfish/v1/StorageServices/"
	const hostURI = "/redfish/v1/Systems/storage-node-4"
	const missing = "/redfish/v1/Systems/not-captured"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	site, err := schemas.GetStorageService(f, services+"site")
	if err != nil {
		t.Fatal(err)
	}
	host, err := site.HostingSystem()
	if err != nil || host == nil || host.ODataID != hostURI || host.ID != "storage-node-4" ||
		host.Name != "Archive controller" || host.ODataType != "#ComputerSystem.v1_20_0.ComputerSystem" {
		t.Fatalf("unexpected host resource %v, %v", host, err)
	}
	if !slices.Equal(f.calls, []string{services + "site", hostURI}) {
		t.Fatalf("host reads %v", f.calls)
	}
	standby, err := schemas.GetStorageService(f, services+"standby")
	if err != nil {
		t.Fatal(err)
	}
	f.calls = nil
	if host, err := standby.HostingSystem(); host != nil || status(err) != http.StatusNotFound || !slices.Equal(f.calls, []string{missing}) {
		t.Fatalf("unavailable host: %v, %v, reads %v", host, err, f.calls)
	}
	f.calls = nil
	for _, body := range []string{
		`{"HostingSystem":{"@odata.id":"/redfish/v1/Systems/nearby"},"Links":{"HostingStorageSystems":[{"@odata.id":"/redfish/v1/Systems/other"}]}}`,
		`{"Links":{"HostingSystem":null}}`, `{"Links":{"HostingSystem":{}}}`,
	} {
		var service schemas.StorageService
		if err := json.Unmarshal([]byte(body), &service); err != nil {
			t.Fatal(err)
		}
		service.SetClient(f)
		if host, err := service.HostingSystem(); host != nil || err != nil || len(f.calls) != 0 {
			t.Fatalf("expected no host or reads, got %v, %v, %v", host, err, f.calls)
		}
	}
}

func TestEndpointConnectedEntities(t *testing.T) {
	saved := readStorageGroupArchive(t)
	const base = "/redfish/v1/StorageServices/site/Endpoints/"
	var owner, other schemas.Endpoint
	if err := json.Unmarshal(saved[base+"E9"], &owner); err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(saved[base+"E3"], &other); err != nil {
		t.Fatal(err)
	}
	shared := schemas.Identifier{DurableName: "0088", DurableNameFormat: schemas.NSIDDurableNameFormat}
	label := schemas.Identifier{DurableName: " Row 09 ", DurableNameFormat: "VendorLabel"}
	rows := owner.ConnectedEntities
	if len(rows) != 2 || rows[0].EntityRole != schemas.TargetEntityRole || rows[1].EntityRole != schemas.InitiatorEntityRole {
		t.Fatal("expected the target before the initiator")
	}
	if !slices.Equal(rows[0].Identifiers, []schemas.Identifier{shared, label, shared}) || !slices.Equal(rows[1].Identifiers, []schemas.Identifier{shared}) {
		t.Fatal("expected identifiers on each entity in declaration order")
	}
	if len(owner.Identifiers) != 3 || owner.Identifiers[0].DurableNameFormat != schemas.UUIDDurableNameFormat || other.Identifiers != nil {
		t.Fatal("unexpected top-level endpoint identifiers")
	}
	rows = other.ConnectedEntities
	if len(rows) != 1 || rows[0].EntityRole != "" || !slices.Equal(rows[0].Identifiers, []schemas.Identifier{shared}) {
		t.Fatal("expected the reported identifier and an unreported role on E3's entity")
	}
}

func TestStorageServiceEndpoints(t *testing.T) {
	const owner = "/redfish/v1/StorageServices/site"
	const catalog = owner + "/ManagedPorts"
	const members = owner + "/Endpoints/"
	const missing = members + "not-captured"
	saved := readStorageGroupArchive(t)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range saved {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	service, err := schemas.GetStorageService(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	endpoints, err := service.Endpoints()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(endpoints) != 2 || endpoints[0].ID != "E9" || endpoints[0].EndpointProtocol != schemas.SASProtocol ||
		endpoints[1].ID != "E7" || endpoints[1].EndpointProtocol != schemas.FCProtocol {
		t.Fatal("expected managed endpoints E9 (SAS), then E7 (FC)")
	}
	shared := schemas.Identifier{DurableName: "00000000-0000-4000-8000-00000000aB09", DurableNameFormat: schemas.UUIDDurableNameFormat}
	label := schemas.Identifier{DurableName: " Port 009 ", DurableNameFormat: "VendorLabel"}
	if !slices.Equal(endpoints[0].Identifiers, []schemas.Identifier{shared, label, shared}) ||
		!slices.Equal(endpoints[1].Identifiers, []schemas.Identifier{shared}) {
		t.Fatal("expected ordered identifiers on both endpoint records")
	}
	var nested schemas.Endpoint
	if err := json.Unmarshal(saved[members+"E3"], &nested); err != nil {
		t.Fatal(err)
	}
	child := schemas.Identifier{DurableName: "0088", DurableNameFormat: schemas.NSIDDurableNameFormat}
	if nested.Identifiers != nil || len(nested.ConnectedEntities) != 1 || !slices.Equal(nested.ConnectedEntities[0].Identifiers, []schemas.Identifier{child}) {
		t.Fatal("expected the identifier only on the connected entity")
	}
	reported := endpoints[1].Status
	if reported.Health != schemas.CriticalHealth || reported.HealthRollup != schemas.CriticalHealth || reported.State != schemas.DisabledState {
		t.Fatal("unexpected status for saved endpoint E7")
	}
	absent := endpoints[0].Status
	if absent.Health != "" || absent.HealthRollup != "" || absent.State != "" {
		t.Fatal("unexpected status for endpoint E9 with no declaration")
	}
	want := []string{owner, catalog, catalog + "?page=2", members + "E9", missing, members + "E7"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("service endpoint GETs %v, want %v", f.calls, want)
	}
	f.calls = nil
	for _, body := range []string{
		`{"EndpointGroups":{"@odata.id":"/redfish/v1/StorageServices/site/PortSets"},"Links":{"Endpoints":[{"@odata.id":"/redfish/v1/StorageServices/site/Endpoints/E2"}]}}`,
		`{"Endpoints":null}`, `{"Endpoints":{}}`,
	} {
		var other schemas.StorageService
		if err := json.Unmarshal([]byte(body), &other); err != nil {
			t.Fatal(err)
		}
		other.SetClient(f)
		if endpoints, err := other.Endpoints(); err != nil || endpoints != nil || len(f.calls) != 0 {
			t.Fatalf("service without an endpoint link returned %v, %v with GETs %v", endpoints, err, f.calls)
		}
	}
}

func TestEndpointGroupDeclaredMembers(t *testing.T) {
	const owner = "/redfish/v1/StorageServices/site/PortSets/G7"
	const base = "/redfish/v1/StorageServices/site/Endpoints/"
	const missing = base + "unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	group, err := schemas.GetEndpointGroup(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	members, err := group.Endpoints()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(members) != 2 || members[0].ID != "E7" || members[0].Name != "Fabric port seven" || members[0].EndpointProtocol != schemas.FCProtocol ||
		members[1].ID != "E2" || members[1].Name != "Fabric port two" || members[1].EndpointProtocol != schemas.SASProtocol {
		t.Fatal("unexpected member identities, order or protocols")
	}
	want := []string{owner, base + "E7", missing, base + "E2"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("one-hop GETs %v, want %v", f.calls, want)
	}
	f.calls = nil
	for _, body := range []string{
		`{"Endpoints":[{"@odata.id":"/redfish/v1/Fabrics/other/Endpoints/E1"}],"Links":{"Connections":[{"@odata.id":"/redfish/v1/Connections/C7"}]}}`,
		`{"Links":{"Endpoints":null}}`, `{"Links":{"Endpoints":[]}}`,
	} {
		var empty schemas.EndpointGroup
		if err := json.Unmarshal([]byte(body), &empty); err != nil {
			t.Fatal(err)
		}
		empty.SetClient(f)
		if endpoints, err := empty.Endpoints(); err != nil || endpoints != nil || len(f.calls) != 0 {
			t.Fatalf("undeclared members returned %v, %v with GETs %v", endpoints, err, f.calls)
		}
	}
}

func TestVolumeDeclaredClientEndpoints(t *testing.T) {
	const volumeURI = "/redfish/v1/Storage/array/Disks/73"
	const base = "/redfish/v1/StorageServices/site/Endpoints/"
	const missing = base + "client-not-captured"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	volume, err := schemas.GetVolume(f, volumeURI)
	if err != nil {
		t.Fatal(err)
	}
	endpoints, err := volume.ClientEndpoints()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(endpoints) != 2 || endpoints[0].ID != "E9" || endpoints[0].EndpointProtocol != schemas.SASProtocol ||
		endpoints[1].ID != "E3" || endpoints[1].Name != "Fabric port three" || endpoints[1].EndpointProtocol != schemas.FCProtocol {
		t.Fatal("expected volume client endpoints E9 (SAS), then E3 (FC)")
	}
	want := []string{volumeURI, base + "E9", missing, base + "E3"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("saved inventory GETs %v, want %v", f.calls, want)
	}
	f.calls = nil
	for _, body := range []string{
		`{"ClientEndpoints":[{"@odata.id":"/redfish/v1/Endpoints/E7"}],"Connections":[{"@odata.id":"/redfish/v1/Connections/C7"}]}`,
		`{"Links":{"ClientEndpoints":null}}`, `{"Links":{"ClientEndpoints":[]}}`,
	} {
		var other schemas.Volume
		if err := json.Unmarshal([]byte(body), &other); err != nil {
			t.Fatal(err)
		}
		other.SetClient(f)
		if got, err := other.ClientEndpoints(); err != nil || got != nil || len(f.calls) != 0 {
			t.Fatalf("expected no client endpoints or GETs, got %v, %v, %v", got, err, f.calls)
		}
	}
}

func TestVolumeDeclaredConnections(t *testing.T) {
	const owner = "/redfish/v1/Storage/array/Disks/73"
	const records = "/redfish/v1/StorageServices/site/RecordedPaths/"
	const missing = records + "volume-record-missing"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	volume, err := schemas.GetVolume(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	connections, err := volume.Connections()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(connections) != 2 || connections[0].ID != "C2" || connections[0].Name != "Archive path" ||
		connections[1].ID != "C7" || connections[1].ConnectionType != schemas.StorageConnectionType {
		t.Fatal("expected volume connection records C2 and C7 in declaration order")
	}
	want := []string{owner, records + "C2", missing, records + "C7"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("saved record GETs %v, want %v", f.calls, want)
	}
	f.calls = nil
	for _, body := range []string{
		`{"Connections@odata.count":1,"Links":{"Connections":[{"@odata.id":"/redfish/v1/Connections/C7"}]}}`,
		`{"Connections":null}`, `{"Connections":[]}`,
	} {
		var other schemas.Volume
		if err := json.Unmarshal([]byte(body), &other); err != nil {
			t.Fatal(err)
		}
		other.SetClient(f)
		if got, err := other.Connections(); err != nil || got != nil || len(f.calls) != 0 {
			t.Fatalf("expected no records or GETs, got %v, %v, %v", got, err, f.calls)
		}
	}
}

func TestStorageServiceConnectionRecords(t *testing.T) {
	const owner = "/redfish/v1/StorageServices/site"
	const catalog = owner + "/RecordedPaths"
	const groups = owner + "/PortSets/"
	const missing = catalog + "/unavailable"
	saved := readStorageGroupArchive(t)
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range saved {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	service, err := schemas.GetStorageService(f, owner)
	if err != nil {
		t.Fatal(err)
	}
	records, err := service.Connections()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(records) != 2 || records[0].ID != "C7" || records[0].Name != "Ledger path" || records[0].ConnectionType != schemas.StorageConnectionType || records[1].ID != "C2" {
		t.Fatal("expected saved connections C7 and C2 in order")
	}
	reported := records[0].Status
	if reported.Health != schemas.OKHealth || reported.HealthRollup != schemas.WarningHealth || reported.State != schemas.EnabledState {
		t.Fatal("unexpected status for saved connection C7")
	}
	absent := records[1].Status
	if absent.Health != "" || absent.HealthRollup != "" || absent.State != "" {
		t.Fatal("unexpected status for connection C2 with no declaration")
	}
	// Decode group declarations from the same saved bytes without resolving them.
	var refs struct {
		Links struct {
			InitiatorEndpointGroups schemas.Links
			TargetEndpointGroups    schemas.Links
		}
	}
	if err := json.Unmarshal(saved[catalog+"/C7"], &refs); err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(refs.Links.InitiatorEndpointGroups.ToStrings(), []string{groups + "G3", groups + "G1"}) ||
		!slices.Equal(refs.Links.TargetEndpointGroups.ToStrings(), []string{groups + "G7"}) {
		t.Fatal("unexpected connection group declarations")
	}
	want := []string{owner, catalog, catalog + "?page=2", catalog + "/C7", missing, catalog + "/C2"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("saved record GETs %v, want %v", f.calls, want)
	}
}

func TestStorageServiceGroupCollections(t *testing.T) {
	const owner = "/redfish/v1/StorageServices/site"
	const catalog = owner + "/Checkpoints"
	const ports = owner + "/PortSets"
	const groups = owner + "/ConsistencyGroups/"
	const sets = "/redfish/v1/Storage/array/AccessSets"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	for _, missing := range []string{groups + "unavailable", sets + "/unavailable", ports + "/unavailable"} {
		f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	}
	service, err := schemas.GetStorageService(f, owner)
	if err != nil || !slices.Equal(f.calls, []string{owner}) {
		t.Fatalf("reading service: GETs %v, error %v", f.calls, err)
	}
	check := func(err error, missing string, want []string) {
		t.Helper()
		var partial *schemas.CollectionError
		if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
			t.Fatalf("expected one 404 at %s, got %v", missing, err)
		}
		slices.Sort(want)
		slices.Sort(f.calls)
		if !slices.Equal(f.calls, want) {
			t.Fatalf("GETs %v, want %v", f.calls, want)
		}
	}
	f.calls = nil
	consistency, err := service.ConsistencyGroups()
	check(err, groups+"unavailable", []string{catalog, catalog + "?page=2", groups + "9", groups + "unavailable", groups + "2"})
	if len(consistency) != 2 || consistency[0].ID != "9" || consistency[1].ID != "2" || consistency[0].ConsistencyType != schemas.ApplicationConsistentConsistencyType {
		t.Fatal("expected application-consistent group 9, then group 2")
	}
	f.calls = nil
	storage, err := service.StorageGroups()
	check(err, sets+"/unavailable", []string{sets, sets + "?page=2", sets + "/B", sets + "/unavailable", sets + "/A"})
	if len(storage) != 2 || storage[0].ID != "B" || storage[1].ID != "A" || len(storage[0].MappedVolumes) != 2 || storage[0].MappedVolumes[0].LogicalUnitNumber != "0007" {
		t.Fatal("expected storage group B with its LUN mapping, then group A")
	}
	f.calls = nil
	endpointGroups, err := service.EndpointGroups()
	check(err, ports+"/unavailable", []string{ports, ports + "?page=2", ports + "/G7", ports + "/unavailable", ports + "/G1"})
	if len(endpointGroups) != 2 {
		t.Fatalf("expected two readable endpoint groups, got %d", len(endpointGroups))
	}
	first, last := endpointGroups[0], endpointGroups[1]
	if first.ID != "G7" || first.Name != "Set seven" || first.GroupType != schemas.TargetGroupType ||
		last.ID != "G1" || last.Name != "Set one" || last.GroupType != schemas.InitiatorGroupType {
		t.Fatal("unexpected endpoint group identities, order or roles")
	}
}

func TestStorageServiceUndeclaredGroups(t *testing.T) {
	f := &driveVolumeFixture{}
	for _, body := range []string{
		`{"ClientEndpointGroups":{"@odata.id":"/redfish/v1/StorageServices/site/Clients"},"ServerEndpointGroups":{"@odata.id":"/redfish/v1/StorageServices/site/Servers"},"Endpoints":{"@odata.id":"/redfish/v1/StorageServices/site/Endpoints"},"Connections":{"@odata.id":"/redfish/v1/StorageServices/site/Connections"}}`,
		`{"ConsistencyGroups":null,"StorageGroups":{}}`,
		`{"ConsistencyGroups":{},"StorageGroups":null}`,
	} {
		var service schemas.StorageService
		if err := json.Unmarshal([]byte(body), &service); err != nil {
			t.Fatal(err)
		}
		service.SetClient(f)
		if groups, err := service.ConsistencyGroups(); groups != nil || err != nil {
			t.Fatalf("undeclared consistency groups: %v, %v", groups, err)
		}
		if groups, err := service.StorageGroups(); groups != nil || err != nil {
			t.Fatalf("undeclared storage groups: %v, %v", groups, err)
		}
		if groups, err := service.EndpointGroups(); groups != nil || err != nil {
			t.Fatalf("undeclared endpoint groups: %v, %v", groups, err)
		}
	}
	if len(f.calls) != 0 {
		t.Fatalf("unexpected GETs %v", f.calls)
	}
}

func TestReportedReplicaTypeAndRequest(t *testing.T) {
	saved := readStorageGroupArchive(t)
	var group schemas.ConsistencyGroup
	if err := json.Unmarshal(saved["/redfish/v1/StorageServices/site/ConsistencyGroups/9"], &group); err != nil {
		t.Fatal(err)
	}
	g := group.ReplicaInfo
	if g.ReplicaType != schemas.MirrorReplicaType || g.ReplicaState != schemas.SuspendedReplicaState || g.RequestedReplicaState != schemas.SynchronizedReplicaState {
		t.Fatal("unexpected group replication type, current state or requested state")
	}
	for _, tc := range []struct {
		id        string
		kind      schemas.ReplicaType
		current   schemas.ReplicaState
		requested schemas.ReplicaState
	}{
		{"snapshot", schemas.SnapshotReplicaType, schemas.SynchronizedReplicaState, ""},
		{"41", "", "", schemas.SynchronizedReplicaState},
	} {
		var v schemas.Volume
		if err := json.Unmarshal(saved["/redfish/v1/Storage/array/Disks/"+tc.id], &v); err != nil {
			t.Fatal(err)
		}
		r := v.ReplicaInfo
		if v.ID != tc.id || r.ReplicaType != tc.kind || r.ReplicaState != tc.current || r.RequestedReplicaState != tc.requested {
			t.Fatalf("unexpected replica observations for volume %s", tc.id)
		}
	}
}

func TestReportedReplicaProgress(t *testing.T) {
	saved := readStorageGroupArchive(t)
	var group schemas.ConsistencyGroup
	if err := json.Unmarshal(saved["/redfish/v1/StorageServices/site/ConsistencyGroups/mixed"], &group); err != nil {
		t.Fatal(err)
	}
	g := group.ReplicaInfo
	if g.ReplicaState != schemas.MixedReplicaState || g.PercentSynced == nil || *g.PercentSynced != 50 || g.SyncMaintained {
		t.Fatal("unexpected group replica state, reported average or maintenance flag")
	}
	var volume schemas.Volume
	if err := json.Unmarshal(saved["/redfish/v1/Storage/array/Disks/snapshot"], &volume); err != nil {
		t.Fatal(err)
	}
	v := volume.ReplicaInfo
	if v.ReplicaType != schemas.SnapshotReplicaType || v.ReplicaState != schemas.SynchronizedReplicaState || v.PercentSynced == nil || *v.PercentSynced != 100 || v.SyncMaintained {
		t.Fatal("unexpected snapshot replica observations")
	}
	for _, body := range []string{`{}`, `{"PercentSynced":null,"SyncMaintained":null}`} {
		var info schemas.ReplicaInfo
		if err := json.Unmarshal([]byte(body), &info); err != nil || info.PercentSynced != nil || info.SyncMaintained {
			t.Fatalf("unexpected Go defaults for absent or null observations: %v", err)
		}
	}
}

func TestConsistencyGroupReplicaInfo(t *testing.T) {
	const groups = "/redfish/v1/StorageServices/site/ConsistencyGroups/"
	saved := readStorageGroupArchive(t)
	var group, other schemas.ConsistencyGroup
	var member schemas.Volume
	if err := json.Unmarshal(saved[groups+"9"], &group); err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(saved[groups+"2"], &other); err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(saved["/redfish/v1/Storage/array/Disks/73"], &member); err != nil {
		t.Fatal(err)
	}
	info := group.ReplicaInfo
	if group.ID != "9" || info.ReplicaRole != schemas.TargetReplicaRole || info.ReplicaState != schemas.SuspendedReplicaState || info.RequestedReplicaState != schemas.SynchronizedReplicaState {
		t.Fatal("unexpected saved group role, current state or requested state")
	}
	if member.ID != "73" || member.ReplicaInfo.ReplicaState != schemas.UnsynchronizedReplicaState {
		t.Fatal("unexpected member replica state")
	}
	if other.ID != "2" || other.ReplicaInfo.ReplicaRole != "" || other.ReplicaInfo.ReplicaState != "" {
		t.Fatal("unexpected role or state for the group without replica info")
	}
}

func TestConsistencyGroupVolumes(t *testing.T) {
	const groups = "/redfish/v1/StorageServices/site/ConsistencyGroups/"
	const disks = "/redfish/v1/Storage/array/Disks/"
	const missing = disks + "unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	group, err := schemas.GetConsistencyGroup(f, groups+"9")
	if err != nil {
		t.Fatal(err)
	}
	volumes, err := group.Volumes()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 for %s, got %v", missing, err)
	}
	if len(volumes) != 2 || volumes[0].ID != "73" || volumes[1].ID != "09" {
		t.Fatal("expected readable volumes 73 and 09 in declaration order")
	}
	want := []string{groups + "9", disks + "73", missing, disks + "09"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("one-hop GETs %v, want %v", f.calls, want)
	}
	// Volume 73 lists group 2, but that group does not declare any volumes.
	f.calls = nil
	other, err := schemas.GetConsistencyGroup(f, groups+"2")
	if err != nil {
		t.Fatal(err)
	}
	if volumes, err := other.Volumes(); err != nil || volumes != nil || !slices.Equal(f.calls, []string{groups + "2"}) {
		t.Fatalf("unexpected reverse discovery: %v, %v, GETs %v", volumes, err, f.calls)
	}
}

func TestVolumeConsistencyGroups(t *testing.T) {
	const disks = "/redfish/v1/Storage/array/Disks/"
	const groups = "/redfish/v1/StorageServices/site/ConsistencyGroups/"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	const missing = groups + "unavailable"
	f.routes[missing] = driveVolumeReply(http.StatusNotFound, "{}")
	volume, err := schemas.GetVolume(f, disks+"73")
	if err != nil {
		t.Fatal(err)
	}
	found, err := volume.ConsistencyGroups()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected one 404 at %s, got %v", missing, err)
	}
	if len(found) != 2 || found[0].ID != "9" || found[1].ID != "2" ||
		found[0].ConsistencyType != schemas.ApplicationConsistentConsistencyType || found[1].ConsistencyType != schemas.CrashConsistentConsistencyType {
		t.Fatal("expected readable groups 9 (application) and 2 (crash) in declaration order")
	}
	reported := found[0].Status
	if reported.State != schemas.EnabledState || reported.Health != schemas.OKHealth || reported.HealthRollup != schemas.CriticalHealth {
		t.Fatal("unexpected status for group 9")
	}
	if volume.Status.State != schemas.StandbyOfflineState || volume.Status.Health != schemas.WarningHealth {
		t.Fatal("unexpected member volume status")
	}
	absent := found[1].Status
	if absent.State != "" || absent.Health != "" || absent.HealthRollup != "" {
		t.Fatal("unexpected Go defaults for missing group status")
	}
	want := []string{disks + "73", groups + "9", missing, groups + "2"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("one-hop GETs %v, want %v", f.calls, want)
	}
	// Group 9 lists disk 09. That disk declares no groups of its own.
	f.calls = nil
	other, err := schemas.GetVolume(f, disks+"09")
	if err != nil {
		t.Fatal(err)
	}
	if result, err := other.ConsistencyGroups(); err != nil || result != nil || !slices.Equal(f.calls, []string{disks + "09"}) {
		t.Fatalf("unexpected reverse discovery: %v, %v, GETs %v", result, err, f.calls)
	}
}

func TestStorageGroupClassOfService(t *testing.T) {
	const groups = "/redfish/v1/Storage/array/AccessSets/"
	const classes = "/redfish/v1/StorageServices/site/ClassesOfService/"
	for _, tc := range []struct{ group, target string }{
		{"B", "batch"}, {"A", ""}, {"1", ""}, {"2", "unavailable"},
	} {
		t.Run(tc.group, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
			for uri, body := range readStorageGroupArchive(t) {
				f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
			}
			f.routes[classes+"unavailable"] = driveVolumeReply(http.StatusNotFound, "{}")
			group, err := schemas.GetStorageGroup(f, groups+tc.group)
			if err != nil {
				t.Fatal(err)
			}
			class, err := group.ClassOfService()
			want := []string{groups + tc.group}
			if tc.target != "" {
				want = append(want, classes+tc.target)
			}
			if !slices.Equal(f.calls, want) {
				t.Fatalf("GETs %v, want %v", f.calls, want)
			}
			switch tc.target {
			case "":
				if class != nil || err != nil {
					t.Fatalf("undeclared class: %v, %v", class, err)
				}
			case "unavailable":
				if class != nil || status(err) != http.StatusNotFound {
					t.Fatalf("expected the declared class's 404, got %v, %v", class, err)
				}
			default:
				if err != nil || class == nil || class.ID != "batch" || class.Name != "Batch storage" || class.ClassOfServiceVersion != "01.04.002" {
					t.Fatalf("unexpected declared class: %v, %v", class, err)
				}
			}
		})
	}
}

func TestStorageGroupEndpointGroups(t *testing.T) {
	const owner = "/redfish/v1/Storage/array/AccessSets/B"
	const base = "/redfish/v1/StorageServices/site/PortSets/"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	for _, id := range []string{"client-missing", "server-missing"} {
		f.routes[base+id] = driveVolumeReply(http.StatusNotFound, "{}")
	}
	group, err := schemas.GetStorageGroup(f, owner)
	if err != nil || !slices.Equal(f.calls, []string{owner}) {
		t.Fatalf("reading storage group: %v, GETs %v", err, f.calls)
	}
	for _, tc := range []struct {
		side                 string
		read                 func() ([]*schemas.EndpointGroup, error)
		first, missing, last string
		firstType, lastType  schemas.GroupType
	}{
		{"client", group.ClientEndpointGroups, "G5", "client-missing", "G1", schemas.ClientGroupType, schemas.InitiatorGroupType},
		{"server", group.ServerEndpointGroups, "G7", "server-missing", "G4", schemas.TargetGroupType, ""},
	} {
		t.Run(tc.side, func(t *testing.T) {
			f.calls = nil
			groups, err := tc.read()
			var partial *schemas.CollectionError
			if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[base+tc.missing]) != http.StatusNotFound {
				t.Fatalf("expected one 404 at %s, got %v", tc.missing, err)
			}
			if len(groups) != 2 || groups[0].ID != tc.first || groups[0].GroupType != tc.firstType ||
				groups[1].ID != tc.last || groups[1].GroupType != tc.lastType {
				t.Fatal("unexpected endpoint group identities, order or reported types")
			}
			want := []string{base + tc.first, base + tc.missing, base + tc.last}
			slices.Sort(want)
			slices.Sort(f.calls)
			if !slices.Equal(f.calls, want) {
				t.Fatalf("GETs %v, want %v", f.calls, want)
			}
		})
	}
	f.calls = nil
	for _, body := range []string{
		`{"Links":{"ClientEndpointGroups":[{"@odata.id":"/redfish/v1/EndpointGroups/G5"}],"ServerEndpointGroups":[{"@odata.id":"/redfish/v1/EndpointGroups/G7"}]}}`,
		`{"ClientEndpointGroups":null,"ServerEndpointGroups":[]}`,
		`{"ClientEndpointGroups":[],"ServerEndpointGroups":null}`,
	} {
		var other schemas.StorageGroup
		if err := json.Unmarshal([]byte(body), &other); err != nil {
			t.Fatal(err)
		}
		other.SetClient(f)
		for _, read := range []func() ([]*schemas.EndpointGroup, error){other.ClientEndpointGroups, other.ServerEndpointGroups} {
			if groups, err := read(); err != nil || groups != nil || len(f.calls) != 0 {
				t.Fatalf("undeclared members: %v, %v, GETs %v", groups, err, f.calls)
			}
		}
	}
}

func TestStorageGroupHierarchy(t *testing.T) {
	const base = "/redfish/v1/Storage/array/AccessSets/"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range readStorageGroupArchive(t) {
		f.routes[uri] = driveVolumeReply(http.StatusOK, string(body))
	}
	for _, id := range []string{"child-unavailable", "parent-unavailable"} {
		f.routes[base+id] = driveVolumeReply(http.StatusNotFound, "{}")
	}
	group, err := schemas.GetStorageGroup(f, base+"B")
	if err != nil || !slices.Equal(f.calls, []string{base + "B"}) {
		t.Fatalf("reading group B: GETs %v, error %v", f.calls, err)
	}
	for _, tc := range []struct {
		name                 string
		read                 func() ([]*schemas.StorageGroup, error)
		reverse              func(*schemas.StorageGroup) ([]*schemas.StorageGroup, error)
		first, missing, last string
	}{
		{"children", group.ChildStorageGroups, (*schemas.StorageGroup).ParentStorageGroups, "9", "child-unavailable", "2"},
		{"parents", group.ParentStorageGroups, (*schemas.StorageGroup).ChildStorageGroups, "7", "parent-unavailable", "1"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f.calls = nil
			groups, err := tc.read()
			var partial *schemas.CollectionError
			if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[base+tc.missing]) != http.StatusNotFound {
				t.Fatalf("expected one 404 at %s, got %v", tc.missing, err)
			}
			if len(groups) != 2 || groups[0].ID != tc.first || groups[1].ID != tc.last {
				t.Fatalf("expected successful groups in order %s, %s", tc.first, tc.last)
			}
			reported := groups[0].Status
			if tc.name == "parents" && (reported.Health != schemas.CriticalHealth || reported.HealthRollup != schemas.CriticalHealth || reported.State != schemas.DisabledState) {
				t.Fatal("unexpected status for parent storage group 7")
			}
			if tc.name == "children" && (reported.Health != "" || reported.HealthRollup != "" || reported.State != "") {
				t.Fatal("child storage group 9 inherited status")
			}
			want := []string{base + tc.first, base + tc.missing, base + tc.last}
			slices.Sort(want)
			slices.Sort(f.calls)
			if !slices.Equal(f.calls, want) {
				t.Fatalf("one-hop GETs %v, want %v", f.calls, want)
			}
			f.calls = nil
			if reverse, err := tc.reverse(groups[1]); reverse != nil || err != nil || len(f.calls) != 0 {
				t.Fatalf("undeclared inverse: %v, error %v, GETs %v", reverse, err, f.calls)
			}
		})
	}
}

func TestStorageWithoutGroupDeclaration(t *testing.T) {
	f := &driveVolumeFixture{}
	for _, body := range []string{
		`{"StoragePools":{"@odata.id":"/redfish/v1/Pools"},"Volumes":{"@odata.id":"/redfish/v1/Volumes"},"Connections":{"@odata.id":"/redfish/v1/Connections"}}`,
		`{"StorageGroups":null}`, `{"StorageGroups":{}}`, `{"StorageGroups":{"@odata.id":""}}`,
	} {
		var storage schemas.Storage
		if err := json.Unmarshal([]byte(body), &storage); err != nil {
			t.Fatal(err)
		}
		storage.SetClient(f)
		if groups, err := storage.StorageGroups(); err != nil || groups != nil {
			t.Fatalf("undeclared group collection returned %v, %v", groups, err)
		}
	}
	if len(f.calls) != 0 {
		t.Fatalf("unexpected reads %v", f.calls)
	}
}
