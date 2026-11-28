# AirDrop for ORIZON

`orizon-airdrop` is the helper behind the AirDrop page of the Quick Share window in the tray.

AirDrop is not an ordinary network protocol. Apple devices talk over **AWDL** (Apple Wireless Direct Link), a special
mode of the Wi-Fi chip. On Linux it is provided by OWL, which needs a Wi-Fi adapter that can run in **monitor
mode**; it then creates the interface `awdl0`. Nothing is sent over the normal network, so there is no software-only
way around this: a computer whose only Wi-Fi adapter cannot do monitor mode cannot use AirDrop (Google's own
Quick Share <-> AirDrop bridge on Pixel 10 relies on Wi-Fi Aware, which ordinary Linux adapters do not have).

* `orizon-airdrop status` shows what is missing and which adapters could be used;
* `orizon-asroot orizon-owl start wlan1` gives an adapter to AWDL (it then carries no normal network);
* the Apple device must be set to AirDrop -> **Everyone** (for 10 minutes), because without an Apple ID
  certificate only devices that accept everyone can be reached;
* received files go to the Downloads folder.

Components (GPL-3.0): the AirDrop client OpenDrop https://github.com/seemoo-lab/opendrop and OWL
https://github.com/seemoo-lab/owl. The helper is tested against a stand-in client, not against real Apple devices.
