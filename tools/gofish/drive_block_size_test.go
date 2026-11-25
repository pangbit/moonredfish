package main

import (
	"encoding/json"
	"strconv"
	"testing"

	"github.com/stmcginnis/gofish/schemas"
)

func TestDriveBlockSize(t *testing.T) {
	if strconv.IntSize != 64 {
		t.Skip("the comparison uses the 64-bit Go int contract")
	}
	const prefix = `{"CapacityBytes":1048576,"CapableSpeedGbs":22.5,"NegotiatedSpeedGbs":12`
	cases := []struct{ suffix, want string }{
		{"", "nil"},
		{`,"BlockSizeBytes":null`, "nil"},
		{`,"BlockSizeBytes":0`, "0"},
		{`,"BlockSizeBytes":512`, "512"},
		{`,"BlockSizeBytes":4096`, "4096"},
		{`,"BlockSizeBytes":9007199254740993`, "9007199254740993"},
		{`,"BlockSizeBytes":9223372036854775807`, "9223372036854775807"},
		{`,"BlockSizeBytes":9223372036854775808`, "invalid"},
		{`,"BlockSizeBytes":4096.0`, "invalid"},
		{`,"BlockSizeBytes":4096.0000000000000001`, "invalid"},
		{`,"BlockSizeBytes":"4096"`, "invalid"},
		{`,"BlockSizeBytes":false`, "invalid"},
	}
	for _, c := range cases {
		var drive schemas.Drive
		err := json.Unmarshal([]byte(prefix+c.suffix+"}"), &drive)
		if err != nil {
			if c.want != "invalid" {
				t.Errorf("%s: %v", c.suffix, err)
			}
			continue
		}
		if drive.CapacityBytes == nil || *drive.CapacityBytes != 1048576 ||
			drive.CapableSpeedGbs == nil || *drive.CapableSpeedGbs != 22.5 ||
			drive.NegotiatedSpeedGbs == nil || *drive.NegotiatedSpeedGbs != 12 {
			t.Fatalf("%s: unexpected drive capacity or speed", c.suffix)
		}
		got := "nil"
		if drive.BlockSizeBytes != nil {
			got = strconv.Itoa(*drive.BlockSizeBytes)
		}
		if got != c.want {
			t.Errorf("%s: block size = %s, want %s", c.suffix, got, c.want)
		}
	}
	for _, field := range []string{"CapacityBytes", "CapableSpeedGbs", "NegotiatedSpeedGbs"} {
		body := map[string]any{
			"CapacityBytes": 1048576, "BlockSizeBytes": 512,
			"CapableSpeedGbs": 22.5, "NegotiatedSpeedGbs": 12,
		}
		body[field] = "invalid"
		data, err := json.Marshal(body)
		if err != nil {
			t.Fatal(err)
		}
		var drive schemas.Drive
		if json.Unmarshal(data, &drive) == nil {
			t.Errorf("expected invalid %s to fail Drive decoding", field)
		}
	}
}

func TestDriveCapacityBytesExact(t *testing.T) {
	if strconv.IntSize != 64 {
		t.Skip("the comparison uses the 64-bit Go int contract")
	}
	cases := []struct{ body, want string }{
		{`{}`, "nil"},
		{`{"CapacityBytes":null}`, "nil"},
		{`{"CapacityBytes":0}`, "0"},
		{`{"CapacityBytes":1048576}`, "1048576"},
		{`{"CapacityBytes":9007199254740992}`, "9007199254740992"},
		{`{"CapacityBytes":9007199254740993}`, "9007199254740993"},
		{`{"CapacityBytes":9223372036854775807}`, "9223372036854775807"},
		{`{"CapacityBytes":9223372036854775808}`, "invalid"},
		{`{"CapacityBytes":1.0}`, "invalid"},
		{`{"CapacityBytes":1e3}`, "invalid"},
		{`{"CapacityBytes":1.0000000000000001}`, "invalid"},
		{`{"CapacityBytes":"42"}`, "invalid"},
		// GoFish decodes a signed value; MoonRedfish requires a nonnegative count.
		{`{"CapacityBytes":-1}`, "-1"},
	}
	for _, tc := range cases {
		var drive schemas.Drive
		err := json.Unmarshal([]byte(tc.body), &drive)
		got := "nil"
		if err != nil {
			got = "invalid"
		} else if drive.CapacityBytes != nil {
			got = strconv.Itoa(*drive.CapacityBytes)
		}
		if got != tc.want {
			t.Errorf("%s: capacity = %s, want %s", tc.body, got, tc.want)
		}
	}
}
