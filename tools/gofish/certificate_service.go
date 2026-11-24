// Synthetic certificate service reads only. No enrollment, CSR or replacement calls.
package main

import (
	"encoding/json"
	"github.com/stmcginnis/gofish"
	"github.com/stmcginnis/gofish/schemas"
)

func certificateOEM(raw json.RawMessage) any {
	if raw == nil {
		return map[string]any{"state": "missing"}
	}
	if string(raw) == "null" {
		return map[string]any{"state": "nil"}
	}
	var value any
	must(json.Unmarshal(raw, &value), "certificate OEM projection")
	return parityValue(value)
}

func certificateServiceJSON(item *schemas.CertificateService) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": certificateOEM(item.OEM),
		"AutomaticCertificateEnrollment": map[string]any{
			"CertificatesSupported": bootStrings(item.AutomaticCertificateEnrollment.CertificatesSupported),
			"EnrollmentTypes":       bootStrings(item.AutomaticCertificateEnrollment.EnrollmentTypes),
			"ServiceEnabled":        parityValue(item.AutomaticCertificateEnrollment.ServiceEnabled),
		}}
}

func certificateLocationsJSON(item *schemas.CertificateLocations) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": certificateOEM(item.OEM)}
}

func certificateEnrollmentJSON(item *schemas.CertificateEnrollment) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID,
		"ODataContext": parityValue(item.ODataContext), "ODataType": parityValue(item.ODataType), "Oem": certificateOEM(item.OEM),
		"Enabled": parityValue(item.Enabled), "EnrollmentType": parityValue(item.EnrollmentType),
		"ACME": map[string]any{
			"ChallengeType": parityValue(item.ACME.ChallengeType), "EABKeyId": parityValue(item.ACME.EABKeyID), "Email": parityValue(item.ACME.Email),
		},
		"CSRParameters": map[string]any{
			"AlternativeNames": bootStrings(item.CSRParameters.AlternativeNames), "City": parityValue(item.CSRParameters.City),
			"CommonName": parityValue(item.CSRParameters.CommonName), "ContactPerson": parityValue(item.CSRParameters.ContactPerson),
			"Country": parityValue(item.CSRParameters.Country), "Email": parityValue(item.CSRParameters.Email),
			"GivenName": parityValue(item.CSRParameters.GivenName), "Initials": parityValue(item.CSRParameters.Initials),
			"KeyBitLength": policyOptionalSigned(item.CSRParameters.KeyBitLength), "KeyCurveId": parityValue(item.CSRParameters.KeyCurveID),
			"KeyPairAlgorithm": parityValue(item.CSRParameters.KeyPairAlgorithm), "KeyUsage": bootStrings(item.CSRParameters.KeyUsage),
			"Organization": parityValue(item.CSRParameters.Organization), "OrganizationalUnit": parityValue(item.CSRParameters.OrganizationalUnit),
			"State": parityValue(item.CSRParameters.State), "Surname": parityValue(item.CSRParameters.Surname), "UnstructuredName": parityValue(item.CSRParameters.UnstructuredName),
		},
		"EnrollmentState": map[string]any{
			"LastOperation": parityValue(item.EnrollmentState.LastOperation), "LastOperationStatus": parityValue(item.EnrollmentState.LastOperationStatus), "LastOperationTime": parityValue(item.EnrollmentState.LastOperationTime),
		},
		"RenewBeforeExpiryDays": policyOptionalUnsigned(item.RenewBeforeExpiryDays), "ServerURI": parityValue(item.ServerURI), "VerifyCertificate": parityValue(item.VerifyCertificate)}
}

func linkedCertificateJSON(item *schemas.Certificate) any {
	return map[string]any{"uri": item.ODataID, "id": item.ID, "CertificateString": parityValue(item.CertificateString)}
}

func certificateServiceObservation(value any, err error) any {
	if value == nil && err == nil {
		value = map[string]any{"state": "nil"}
	} else if err == nil {
		value = parityValue(value)
	}
	return map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
}

func certificateServiceInventory(c *gofish.APIClient) any {
	resp, err := c.Get("/redfish/v1/CertificateServiceReadTests")
	must(err, "certificate service manifest")
	defer schemas.DeferredCleanupHTTPResponse(resp)
	var manifest struct {
		Cases []struct{ ID, URI, Kind string }
	}
	must(json.NewDecoder(resp.Body).Decode(&manifest), "certificate service manifest JSON")
	out := map[string]any{}
	for _, probe := range manifest.Cases {
		switch probe.Kind {
		case "service_enrollments", "service_locations", "service_ca":
			service, err := schemas.GetCertificateService(c, probe.URI)
			must(err, "certificate service link owner")
			read := func() any {
				switch probe.Kind {
				case "service_enrollments":
					item, err := service.CertificateEnrollments()
					if item == nil {
						return certificateServiceObservation(nil, err)
					}
					return certificateServiceObservation(certificateEnrollmentJSON(item), err)
				case "service_locations":
					item, err := service.CertificateLocations()
					if item == nil {
						return certificateServiceObservation(nil, err)
					}
					return certificateServiceObservation(certificateLocationsJSON(item), err)
				default:
					item, err := service.EnrollmentCACertificates()
					if item == nil {
						return certificateServiceObservation(nil, err)
					}
					return certificateServiceObservation(linkedCertificateJSON(item), err)
				}
			}
			out[probe.ID] = map[string]any{"calls": []any{read(), read()}}
			continue
		case "service_collection":
			items, err := schemas.ListReferencedCertificateServices(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, certificateServiceJSON)
			continue
		case "locations_collection":
			items, err := schemas.ListReferencedCertificateLocations(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, certificateLocationsJSON)
			continue
		case "enrollment_collection":
			items, err := schemas.ListReferencedCertificateEnrollments(c, probe.URI)
			out[probe.ID] = typedCollectionJSON(items, err, certificateEnrollmentJSON)
			continue
		case "enrollment_ca":
			enrollment, err := schemas.GetCertificateEnrollment(c, probe.URI)
			must(err, "enrollment CA owner")
			items, err := enrollment.CACertificates()
			out[probe.ID] = typedCollectionJSON(items, err, linkedCertificateJSON)
			continue
		case "enrolled_certificate", "enrolled_location":
			enrollment, err := schemas.GetCertificateEnrollment(c, probe.URI)
			must(err, "enrolled certificate owner")
			var item *schemas.Certificate
			if probe.Kind == "enrolled_certificate" {
				item, err = enrollment.EnrolledCertificate()
			} else {
				item, err = enrollment.EnrolledCertificateLocation()
			}
			if item == nil {
				out[probe.ID] = certificateServiceObservation(nil, err)
			} else {
				out[probe.ID] = certificateServiceObservation(linkedCertificateJSON(item), err)
			}
			continue
		case "located":
			locations, err := schemas.GetCertificateLocations(c, probe.URI)
			must(err, "certificate locations owner")
			items, err := locations.Certificates()
			out[probe.ID] = typedCollectionJSON(items, err, linkedCertificateJSON)
			continue
		}
		var value any
		switch probe.Kind {
		case "service":
			item, err := schemas.GetCertificateService(c, probe.URI)
			if err == nil {
				value = certificateServiceJSON(item)
			}
			out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
		case "locations":
			item, err := schemas.GetCertificateLocations(c, probe.URI)
			if err == nil {
				value = certificateLocationsJSON(item)
			}
			out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
		case "enrollment":
			item, err := schemas.GetCertificateEnrollment(c, probe.URI)
			if err == nil {
				value = certificateEnrollmentJSON(item)
			}
			out[probe.ID] = map[string]any{"ok": err == nil, "error": parityError(err), "value": value}
		default:
			panic("unexpected certificate service operation")
		}
	}
	return map[string]any{"cases": out}
}
