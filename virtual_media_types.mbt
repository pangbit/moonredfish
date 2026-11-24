///|
pub type ConnectedVia = String

///|
pub const NotConnectedConnectedVia : ConnectedVia = "NotConnected"

///|
pub const URIConnectedVia : ConnectedVia = "URI"

///|
pub const AppletConnectedVia : ConnectedVia = "Applet"

///|
pub const OemConnectedVia : ConnectedVia = "Oem"

///|
pub type EjectPolicy = String

///|
pub const OnPowerOffEjectPolicy : EjectPolicy = "OnPowerOff"

///|
pub const SessionEjectPolicy : EjectPolicy = "Session"

///|
pub const TimedEjectPolicy : EjectPolicy = "Timed"

///|
pub const AfterUseEjectPolicy : EjectPolicy = "AfterUse"

///|
pub const PersistentEjectPolicy : EjectPolicy = "Persistent"

///|
pub type VirtualMediaType = String

///|
pub const CDVirtualMediaType : VirtualMediaType = "CD"

///|
pub const FloppyVirtualMediaType : VirtualMediaType = "Floppy"

///|
pub const USBStickVirtualMediaType : VirtualMediaType = "USBStick"

///|
pub const DVDVirtualMediaType : VirtualMediaType = "DVD"

///|
pub type TransferMethod = String

///|
pub const StreamTransferMethod : TransferMethod = "Stream"

///|
pub const UploadTransferMethod : TransferMethod = "Upload"

///|
pub type VirtualMediaTransferProtocolType = String

///|
pub const CIFSVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "CIFS"

///|
pub const FTPVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "FTP"

///|
pub const SFTPVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "SFTP"

///|
pub const HTTPVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "HTTP"

///|
pub const HTTPSVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "HTTPS"

///|
pub const NFSVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "NFS"

///|
pub const SCPVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "SCP"

///|
pub const TFTPVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "TFTP"

///|
pub const OEMVirtualMediaTransferProtocolType : VirtualMediaTransferProtocolType = "OEM"
