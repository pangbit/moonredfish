///|
pub type CertificateType = String

///|
pub const PEMCertificateType : CertificateType = "PEM"

///|
pub const PEMchainCertificateType : CertificateType = "PEMchain"

///|
pub const PKCS7CertificateType : CertificateType = "PKCS7"

///|
pub const PKCS12CertificateType : CertificateType = "PKCS12"

///|
pub type CertificateUsageType = String

///|
pub const UserCertificateUsageType : CertificateUsageType = "User"

///|
pub const WebCertificateUsageType : CertificateUsageType = "Web"

///|
pub const SSHCertificateUsageType : CertificateUsageType = "SSH"

///|
pub const DeviceCertificateUsageType : CertificateUsageType = "Device"

///|
pub const PlatformCertificateUsageType : CertificateUsageType = "Platform"

///|
pub const BIOSCertificateUsageType : CertificateUsageType = "BIOS"

///|
pub const IDevIDCertificateUsageType : CertificateUsageType = "IDevID"

///|
pub const LDevIDCertificateUsageType : CertificateUsageType = "LDevID"

///|
pub const IAKCertificateUsageType : CertificateUsageType = "IAK"

///|
pub const LAKCertificateUsageType : CertificateUsageType = "LAK"

///|
pub const EKCertificateUsageType : CertificateUsageType = "EK"

///|
pub type KeyUsage = String

///|
pub const DigitalSignatureKeyUsage : KeyUsage = "DigitalSignature"

///|
pub const NonRepudiationKeyUsage : KeyUsage = "NonRepudiation"

///|
pub const KeyEnciphermentKeyUsage : KeyUsage = "KeyEncipherment"

///|
pub const DataEnciphermentKeyUsage : KeyUsage = "DataEncipherment"

///|
pub const KeyAgreementKeyUsage : KeyUsage = "KeyAgreement"

///|
pub const KeyCertSignKeyUsage : KeyUsage = "KeyCertSign"

///|
pub const CRLSigningKeyUsage : KeyUsage = "CRLSigning"

///|
pub const EncipherOnlyKeyUsage : KeyUsage = "EncipherOnly"

///|
pub const DecipherOnlyKeyUsage : KeyUsage = "DecipherOnly"

///|
pub const ServerAuthenticationKeyUsage : KeyUsage = "ServerAuthentication"

///|
pub const ClientAuthenticationKeyUsage : KeyUsage = "ClientAuthentication"

///|
pub const CodeSigningKeyUsage : KeyUsage = "CodeSigning"

///|
pub const EmailProtectionKeyUsage : KeyUsage = "EmailProtection"

///|
pub const TimestampingKeyUsage : KeyUsage = "Timestamping"

///|
pub const OCSPSigningKeyUsage : KeyUsage = "OCSPSigning"
