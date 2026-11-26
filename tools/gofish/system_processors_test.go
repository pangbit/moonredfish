package main

import (
	"encoding/json"
	"errors"
	"net/http"
	"os"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestSystemCPUAndDIMMInventory(t *testing.T) {
	const systems = "/redfish/v1/Systems"
	const node = systems + "/node-4"
	const p = node + "/Processors"
	const memory = node + "/Memory"
	const next = p + "?$skip=2"
	type resource = map[string]any
	link := func(uri string) resource { return resource{"@odata.id": uri} }
	cpu := func(id, model string, cores int) resource {
		return resource{"Id": id, "ProcessorType": "CPU", "Model": model, "TotalCores": cores}
	}
	bodies := map[string]resource{
		schemas.DefaultServiceRoot: {"Systems": link(systems)},
		systems:                    {"Members": []resource{link(node)}},
		node:                       {"Id": "node-4", "AssetTag": "NODE-4", "Processors": link(p), "Memory": link(memory)},
		p:                          {"Members": []resource{link(p + "/7"), link(p + "/5")}, "Members@odata.nextLink": next},
		next:                       {"Members": []resource{link(p + "/2"), link(p + "/gpu")}},
		p + "/7":                   cpu("7", "Demo 24", 24), p + "/5": cpu("5", "Demo 16", 16), p + "/2": cpu("2", "Demo 8", 8),
		p + "/gpu": {"Id": "gpu", "ProcessorType": "GPU", "Model": "Demo Graphics", "TotalCores": 32},
		memory:     {"Members": []resource{link(memory + "/B"), link(memory + "/A")}},
		memory + "/B": {"Id": "B", "DeviceLocator": "DIMM B1", "CapacityMiB": 32768, "MemoryLocation": resource{"Slot": 3},
			"Location": resource{"PartLocation": resource{"ServiceLabel": "B blue"}, "PartLocationContext": "Front riser"}},
		memory + "/A": {"Id": "A", "DeviceLocator": "DIMM A1", "CapacityMiB": 16384, "MemoryLocation": resource{"Slot": 1}},
	}
	bodies[p+"/7"]["Location"] = resource{"PartLocation": resource{"ServiceLabel": " CPU bay 7 "}, "PartLocationContext": "Rear board"}
	bodies[p+"/7"]["Socket"] = "Socket 7"
	bodies[p+"/5"]["Socket"] = "Socket 5"
	for _, tc := range []struct{ name, processor404, memory404 string }{
		{"success", "", ""}, {"cpu_404", p + "/5", ""}, {"dimm_404", "", memory + "/B"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
			for uri, body := range bodies {
				data, err := json.Marshal(body)
				if err != nil {
					t.Fatal(err)
				}
				if uri == tc.processor404 || uri == tc.memory404 {
					f.routes[uri] = driveVolumeReply(404, `{}`)
				} else {
					f.routes[uri] = driveVolumeReply(200, string(data))
				}
			}
			root, err := gofish.ServiceRoot(f)
			if err != nil {
				t.Fatal(err)
			}
			nodes, err := root.Systems()
			if err != nil || len(nodes) != 1 || nodes[0].ID != "node-4" {
				t.Fatalf("unexpected system result: %v", err)
			}
			checkError := func(err error, missing string) {
				t.Helper()
				if missing == "" {
					if err != nil {
						t.Fatal(err)
					}
					return
				}
				var partial *schemas.CollectionError
				if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
					t.Fatalf("expected a single 404 at %s, got %v", missing, err)
				}
			}
			processors, err := nodes[0].Processors()
			checkError(err, tc.processor404)
			type reading struct {
				label string
				value int
			}
			var cpus, dimms []reading
			var ids []string
			for _, proc := range processors {
				ids = append(ids, proc.ID)
				if proc.ProcessorType == schemas.CPUProcessorType {
					if proc.TotalCores == nil {
						t.Fatal("missing core count")
					}
					cpus = append(cpus, reading{proc.Model, *proc.TotalCores})
				}
			}
			wantIDs := []string{"7", "5", "2", "gpu"}
			wantCPUs := []reading{{"Demo 24", 24}, {"Demo 16", 16}, {"Demo 8", 8}}
			if tc.processor404 != "" {
				wantIDs = []string{"7", "2", "gpu"}
				wantCPUs = []reading{{"Demo 24", 24}, {"Demo 8", 8}}
			}
			if !slices.Equal(ids, wantIDs) || !slices.Equal(cpus, wantCPUs) {
				t.Fatalf("unexpected processors %v, CPU readings %v", ids, cpus)
			}
			modules, err := nodes[0].Memory()
			checkError(err, tc.memory404)
			for _, module := range modules {
				if module.CapacityMiB == nil {
					t.Fatal("missing DIMM capacity")
				}
				dimms = append(dimms, reading{module.DeviceLocator, *module.CapacityMiB})
			}
			wantDIMMs := []reading{{"DIMM B1", 32768}, {"DIMM A1", 16384}}
			if tc.memory404 != "" {
				wantDIMMs = wantDIMMs[1:]
			}
			if !slices.Equal(dimms, wantDIMMs) {
				t.Fatalf("unexpected DIMMs %v", dimms)
			}
			if tc.name == "success" {
				first, other := processors[0], processors[1]
				if first.Socket != "Socket 7" || first.Location.PartLocation.ServiceLabel != " CPU bay 7 " || first.Location.PartLocationContext != "Rear board" ||
					other.Socket != "Socket 5" || other.Location.PartLocation.ServiceLabel != "" || other.Location.PartLocationContext != "" {
					t.Fatal("processor service labels or contexts differ from the saved records")
				}
				b, a := modules[0], modules[1]
				if b.MemoryLocation.Slot == nil || *b.MemoryLocation.Slot != 3 || b.Location.PartLocation.ServiceLabel != "B blue" || b.Location.PartLocationContext != "Front riser" ||
					a.MemoryLocation.Slot == nil || *a.MemoryLocation.Slot != 1 || a.Location.PartLocation.ServiceLabel != "" || a.Location.PartLocationContext != "" {
					t.Fatal("DIMM service labels or contexts differ from the saved records")
				}
			}
			var wantGETs []string
			for uri := range bodies {
				wantGETs = append(wantGETs, uri)
			}
			slices.Sort(wantGETs)
			slices.Sort(f.calls)
			if !slices.Equal(f.calls, wantGETs) {
				t.Fatalf("GETs = %v, want %v", f.calls, wantGETs)
			}
		})
	}
}

func savedComputeFixture(t *testing.T, name string) *driveVolumeFixture {
	t.Helper()
	data, err := os.ReadFile("../fixtures/" + name + ".json")
	if err != nil {
		t.Fatal(err)
	}
	var saved struct{ Resources map[string]json.RawMessage }
	if err := json.Unmarshal(data, &saved); err != nil {
		t.Fatal(err)
	}
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{}}
	for uri, body := range saved.Resources {
		f.routes[uri] = driveVolumeReply(200, string(body))
	}
	return f
}

func TestDIMMRanksAndWidths(t *testing.T) {
	const memory = "/redfish/v1/Systems/node-4/Memory/"
	f := savedComputeFixture(t, "dimm-processors")
	b, err := schemas.GetMemory(f, memory+"B")
	if err != nil {
		t.Fatal(err)
	}
	if b.RankCount == nil || *b.RankCount != 2 || b.DataWidthBits == nil || *b.DataWidthBits != 64 ||
		b.BusWidthBits == nil || *b.BusWidthBits != 72 {
		t.Fatal("expected 2 ranks, 64 data bits and 72 bus bits")
	}
	a, err := schemas.GetMemory(f, memory+"A")
	if err != nil {
		t.Fatal(err)
	}
	if a.RankCount == nil || *a.RankCount != 0 || a.DataWidthBits != nil || a.BusWidthBits == nil || *a.BusWidthBits != 64 {
		t.Fatal("expected 0 ranks, an unreported data width and 64 bus bits")
	}
	if !slices.Equal(f.calls, []string{memory + "B", memory + "A"}) {
		t.Fatalf("unexpected inventory requests: %v", f.calls)
	}
}

func TestDIMMMemoryLocation(t *testing.T) {
	const memory = "/redfish/v1/Systems/node-4/Memory/"
	f := savedComputeFixture(t, "dimm-processors")
	b, err := schemas.GetMemory(f, memory+"B")
	if err != nil {
		t.Fatal(err)
	}
	loc := b.MemoryLocation
	if loc.Socket == nil || *loc.Socket != 7 || loc.MemoryController == nil || *loc.MemoryController != 0 ||
		loc.Channel == nil || *loc.Channel != 2 || loc.Slot == nil || *loc.Slot != 3 {
		t.Fatal("expected socket 7, controller 0, channel 2 and slot 3")
	}
	a, err := schemas.GetMemory(f, memory+"A")
	if err != nil {
		t.Fatal(err)
	}
	loc = a.MemoryLocation
	if loc.Socket == nil || *loc.Socket != 7 || loc.Slot == nil || *loc.Slot != 1 ||
		loc.MemoryController != nil || loc.Channel != nil || a.Location.PartLocation.ServiceLabel != "Controller 4 Channel 9" {
		t.Fatal("unexpected coordinates on the labelled DIMM")
	}
	if !slices.Equal(f.calls, []string{memory + "B", memory + "A"}) {
		t.Fatalf("unexpected inventory requests: %v", f.calls)
	}

	// The pinned decoder also accepts numeric text for Channel.
	var quoted schemas.MemoryLocation
	if err := json.Unmarshal([]byte(`{"Channel":"2"}`), &quoted); err != nil || quoted.Channel == nil || *quoted.Channel != 2 {
		t.Fatalf("expected quoted channel 2, got %v (%v)", quoted.Channel, err)
	}
}

func TestDIMMProcessors(t *testing.T) {
	const node = "/redfish/v1/Systems/node-4"
	const cpu = node + "/Processors/"
	f := savedComputeFixture(t, "dimm-processors")
	f.routes[cpu+"5"] = driveVolumeReply(404, "{}")
	b, err := schemas.GetMemory(f, node+"/Memory/B")
	if err != nil {
		t.Fatal(err)
	}
	items, err := b.Processors()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[cpu+"5"]) != http.StatusNotFound {
		t.Fatalf("expected one 404 for processor 5, got %v", err)
	}
	if len(items) != 2 || items[0].ID != "2" || items[0].Model != "Demo 8" || items[1].ID != "7" || items[1].Model != "Demo 24" {
		t.Fatalf("unexpected readable processors: %v", items)
	}
	a, err := schemas.GetMemory(f, node+"/Memory/A")
	if err != nil {
		t.Fatal(err)
	}
	if extra, err := a.Processors(); extra != nil || err != nil {
		t.Fatalf("DIMM without links returned %v, %v", extra, err)
	}
	want := []string{node + "/Memory/A", node + "/Memory/B", cpu + "2", cpu + "5", cpu + "7"}
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("requests = %v, want %v", f.calls, want)
	}
}

func TestNetworkAdapterIdentifiers(t *testing.T) {
	const chassisURI = "/redfish/v1/Chassis/enclosure"
	const base = chassisURI + "/NetworkAdapters"
	f := savedComputeFixture(t, "dimm-processors")
	chassis, err := schemas.GetChassis(f, chassisURI)
	if err != nil {
		t.Fatal(err)
	}
	adapters, err := chassis.NetworkAdapters()
	if err != nil || len(adapters) != 3 {
		t.Fatalf("expected three adapter records: %v, %v", adapters, err)
	}
	io, basic, peer := adapters[0], adapters[1], adapters[2]
	if io.ID != "io" || basic.ID != "basic" || peer.ID != "peer" {
		t.Fatalf("unexpected adapter records: %q, %q, %q", io.ID, basic.ID, peer.ID)
	}
	shared := schemas.Identifier{DurableName: "00000000-0000-4000-8000-00000000aB17", DurableNameFormat: schemas.UUIDDurableNameFormat}
	second := schemas.Identifier{DurableName: "50000000000000aB", DurableNameFormat: schemas.NAADurableNameFormat}
	if !slices.Equal(io.Identifiers, []schemas.Identifier{shared, second, shared}) ||
		!slices.Equal(peer.Identifiers, []schemas.Identifier{shared}) {
		t.Fatalf("unexpected adapter identifiers: %v, %v", io.Identifiers, peer.Identifiers)
	}
	if basic.Identifiers != nil || len(basic.Controllers) != 1 ||
		!slices.Equal(basic.Controllers[0].Identifiers, []schemas.Identifier{{DurableName: "00000000-0000-4000-8000-00000000cD05", DurableNameFormat: schemas.UUIDDurableNameFormat}}) {
		t.Fatal("expected identifiers only on the inline controller")
	}
	want := []string{chassisURI, base, base + "/basic", base + "/io", base + "/peer"}
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("unexpected inventory requests: %v", f.calls)
	}
}

func TestNetworkAdapterProcessors(t *testing.T) {
	const adapters = "/redfish/v1/Chassis/enclosure/NetworkAdapters"
	const page = adapters + "/io/Offload"
	f := savedComputeFixture(t, "dimm-processors")
	f.routes[page+"/M"] = driveVolumeReply(404, "{}")
	adapter, err := schemas.GetNetworkAdapter(f, adapters+"/io")
	if err != nil {
		t.Fatal(err)
	}
	items, err := adapter.Processors()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[page+"/M"]) != http.StatusNotFound {
		t.Fatalf("expected one 404 for engine M, got %v", err)
	}
	if len(items) != 2 || items[0].ID != "Z" || items[0].Model != "Packet engine" || items[1].ID != "A" || items[1].Model != "Flow engine" {
		t.Fatalf("unexpected readable engines: %v", items)
	}
	basic, err := schemas.GetNetworkAdapter(f, adapters+"/basic")
	if err != nil {
		t.Fatal(err)
	}
	if extra, err := basic.Processors(); extra != nil || err != nil {
		t.Fatalf("adapter without a declaration returned %v, %v", extra, err)
	}
	want := []string{adapters + "/io", page, page + "?$skip=2", page + "/Z", page + "/M", page + "/A", adapters + "/basic"}
	slices.Sort(want)
	slices.Sort(f.calls)
	if !slices.Equal(f.calls, want) {
		t.Fatalf("requests = %v, want %v", f.calls, want)
	}
}

func TestRootSystemsRetainsReadableMember(t *testing.T) {
	const collection = "/redfish/v1/Systems"
	const missing = collection + "/unavailable"
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(200, `{"Systems":{"@odata.id":"/redfish/v1/Systems"}}`),
		collection:                 driveVolumeReply(200, `{"Members":[{"@odata.id":"/redfish/v1/Systems/unavailable"},{"@odata.id":"/redfish/v1/Systems/node"}]}`),
		missing:                    driveVolumeReply(404, `{}`),
		collection + "/node":       driveVolumeReply(200, `{"Id":"node"}`),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	nodes, err := root.Systems()
	if len(nodes) != 1 || nodes[0].ID != "node" {
		t.Fatalf("unexpected systems: %v", nodes)
	}
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[missing]) != http.StatusNotFound {
		t.Fatalf("expected a single error for the unavailable system: %v", err)
	}
}
