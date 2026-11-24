///|
pub type ECDSACurveType = String

///|
pub const NISTP256ECDSACurveType : ECDSACurveType = "NISTP256"

///|
pub const NISTP384ECDSACurveType : ECDSACurveType = "NISTP384"

///|
pub const NISTP521ECDSACurveType : ECDSACurveType = "NISTP521"

///|
pub const NISTK163ECDSACurveType : ECDSACurveType = "NISTK163"

///|
pub const NISTP192ECDSACurveType : ECDSACurveType = "NISTP192"

///|
pub const NISTP224ECDSACurveType : ECDSACurveType = "NISTP224"

///|
pub const NISTK233ECDSACurveType : ECDSACurveType = "NISTK233"

///|
pub const NISTB233ECDSACurveType : ECDSACurveType = "NISTB233"

///|
pub const NISTK283ECDSACurveType : ECDSACurveType = "NISTK283"

///|
pub const NISTK409ECDSACurveType : ECDSACurveType = "NISTK409"

///|
pub const NISTB409ECDSACurveType : ECDSACurveType = "NISTB409"

///|
pub const NISTT571ECDSACurveType : ECDSACurveType = "NISTT571"

///|
pub type KeyType = String

///|
pub const NVMeoFKeyType : KeyType = "NVMeoF"

///|
pub const SSHKeyType : KeyType = "SSH"

///|
pub type SSHAlgoKeyType = String

///|
pub const RSASSHAlgoKeyType : SSHAlgoKeyType = "RSA"

///|
pub const DSASSHAlgoKeyType : SSHAlgoKeyType = "DSA"

///|
pub const ECDSASSHAlgoKeyType : SSHAlgoKeyType = "ECDSA"

///|
pub const Ed25519SSHAlgoKeyType : SSHAlgoKeyType = "Ed25519"

///|
pub type NVMeoFSecureHashType = String

///|
pub const SHA256NVMeoFSecureHashType : NVMeoFSecureHashType = "SHA256"

///|
pub const SHA384NVMeoFSecureHashType : NVMeoFSecureHashType = "SHA384"

///|
pub const SHA512NVMeoFSecureHashType : NVMeoFSecureHashType = "SHA512"

///|
pub type NVMeoFSecurityProtocolType = String

///|
pub const DHHCNVMeoFSecurityProtocolType : NVMeoFSecurityProtocolType = "DHHC"

///|
pub const TLSPSKNVMeoFSecurityProtocolType : NVMeoFSecurityProtocolType = "TLS_PSK"

///|
pub const OEMNVMeoFSecurityProtocolType : NVMeoFSecurityProtocolType = "OEM"

///|
pub type KeyPolicyType = String

///|
pub const NVMeoFKeyPolicyType : KeyPolicyType = "NVMeoF"

///|
pub type NVMeoFCipherSuiteType = String

///|
pub const TLSAES128GCMSHA256NVMeoFCipherSuiteType : NVMeoFCipherSuiteType = "TLS_AES_128_GCM_SHA256"

///|
pub const TLSAES256GCMSHA384NVMeoFCipherSuiteType : NVMeoFCipherSuiteType = "TLS_AES_256_GCM_SHA384"

///|
pub type NVMeoFDHGroupType = String

///|
pub const FFDHE2048NVMeoFDHGroupType : NVMeoFDHGroupType = "FFDHE2048"

///|
pub const FFDHE3072NVMeoFDHGroupType : NVMeoFDHGroupType = "FFDHE3072"

///|
pub const FFDHE4096NVMeoFDHGroupType : NVMeoFDHGroupType = "FFDHE4096"

///|
pub const FFDHE6144NVMeoFDHGroupType : NVMeoFDHGroupType = "FFDHE6144"

///|
pub const FFDHE8192NVMeoFDHGroupType : NVMeoFDHGroupType = "FFDHE8192"

///|
pub type NVMeoFSecurityTransportType = String

///|
pub const TLSv2NVMeoFSecurityTransportType : NVMeoFSecurityTransportType = "TLSv2"

///|
pub const TLSv3NVMeoFSecurityTransportType : NVMeoFSecurityTransportType = "TLSv3"
