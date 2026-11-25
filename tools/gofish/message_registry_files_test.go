package main

import (
	"errors"
	"fmt"
	"net/http"
	"slices"
	"testing"

	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func TestServiceRootRegistryLocatorMetadata(t *testing.T) {
	const catalogs = "/redfish/v1/Registries/catalog"
	const next = catalogs + "?$skiptoken=second"
	const base, unavailable, demo = catalogs + "/Base", catalogs + "/unavailable", catalogs + "/DemoOps"
	const local, external = "/redfish/v1/RegistryFiles/Base.en.json", "https://registry.example.invalid/public/Base.en.json"
	const archive = "/redfish/v1/RegistryFiles/Base-locales.zip"
	demoBody := `{"Id":"DemoOps","Registry":"Acme.Operations.2.3","Languages":[],"Location":null}`
	f := &driveVolumeFixture{routes: map[string]*schemas.TestClient{
		schemas.DefaultServiceRoot: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Registries":{"@odata.id":%q}}`, catalogs)),
		catalogs:                   driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q},{"@odata.id":%q}],"Members@odata.nextLink":%q}`, base, unavailable, next)),
		next:                       driveVolumeReply(http.StatusOK, fmt.Sprintf(`{"Members":[{"@odata.id":%q}]}`, demo)),
		base: driveVolumeReply(http.StatusOK, fmt.Sprintf(`{
			"Id":"Base","Registry":"Base.1.20","Languages":["en-US","zh-Hans"],
			"Location":[{"Language":"en-US","Uri":%q,"PublicationUri":%q},{"Language":"zh-Hans","ArchiveUri":%q,"ArchiveFile":"Base.zh-Hans.json"}]
		}`, local, external, archive)),
		unavailable: driveVolumeReply(http.StatusNotFound, `{}`),
		demo:        driveVolumeReply(http.StatusOK, demoBody, demoBody),
	}}
	root, err := gofish.ServiceRoot(f)
	if err != nil {
		t.Fatal(err)
	}
	items, err := root.Registries()
	var partial *schemas.CollectionError
	if !errors.As(err, &partial) || len(partial.Failures) != 1 || status(partial.Failures[unavailable]) != http.StatusNotFound ||
		len(items) != 2 || items[0].ID != "Base" || items[1].ID != "DemoOps" {
		t.Fatalf("unexpected registry locator resources: %+v %v", items, err)
	}
	a, b := items[0], items[1]
	if a.Registry != "Base.1.20" || !slices.Equal(a.Languages, []string{"en-US", "zh-Hans"}) ||
		len(a.Location) != 2 || a.Location[0].Language != "en-US" || a.Location[0].URI != local ||
		a.Location[0].PublicationURI != external || a.Location[1].Language != "zh-Hans" ||
		a.Location[1].ArchiveURI != archive || a.Location[1].ArchiveFile != "Base.zh-Hans.json" ||
		b.Registry != "Acme.Operations.2.3" || len(b.Languages) != 0 || b.Location != nil {
		t.Fatalf("unexpected registry language, version, or locator fields: %+v %+v", a, b)
	}
	direct, err := schemas.GetMessageRegistryFile(f, demo)
	if err != nil || direct == nil || direct.Registry != b.Registry {
		t.Fatalf("unexpected registry locator direct read: %+v %v", direct, err)
	}
	actual := slices.Clone(f.calls)
	expected := []string{schemas.DefaultServiceRoot, catalogs, next, base, unavailable, demo, demo}
	slices.Sort(actual)
	slices.Sort(expected)
	if !slices.Equal(actual, expected) {
		t.Fatalf("unexpected download, external URI request or archive read: %v", f.calls)
	}
}
