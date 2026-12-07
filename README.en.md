# VNT2 Node

VNT2 Networking · Remote Access to HA

[简体中文](README.md) | English

Joins a Home Assistant host to a VNT2 virtual network. Once the host has a virtual IP, devices that are also members of the same VNT2 network can reach HA at that IP, without a public IP or port forwarding. By default the add-on only joins the HA host to the network; it does not share the home LAN or modify host routes.

---

## 1. Prerequisites

- The HA host has `/dev/net/tun` available (required for the virtual network interface).
- A VNT2 network exists. The official public server can be used for evaluation; a self-hosted server is recommended for production.
- Access devices (phones, computers) also run a VNT2 client and have joined the **same network**. Otherwise the virtual IP is unreachable. This add-on only handles the HA host side and does not provide an entry point for devices outside the network.
- All devices in the same network use the same network code; if a password is set, it must match as well.
- The official server address is pre-filled: `vnt2.rustvnt.com:29872`.

> During image build, the VNT2 v2.0.11 client matching the host architecture (amd64 / aarch64) is downloaded once and verified against its official sha256 digest. This does not happen at runtime.

---

## 2. Installation

Choose one of the following methods. The custom repository is recommended because HA can then check for updates automatically.

### Method A: Custom repository (public repository)

1. In HA, go to "Settings" → "Add-ons" → "Add-on Store" (from 2026.11: "Settings" → "Applications" → "Install application").
2. Open the three-dot menu ⋮ at the top right → "Repositories".
3. Enter `https://github.com/Tamwai/vnt2_node` and click "Add".
4. Open ⋮ again → "Reload" and wait for the page to refresh.
5. Find "VNT2 Node" in the store, open it, and click "Install".

> Custom repositories must be public. Supervisor clones them anonymously and offers no credential prompt, so a private repository cannot be added.

### Method B: Local directory / offline archive

1. Get the add-on files: copy the files in this repository, or download `vnt2_node-<version>.zip` for the desired version from [GitHub Releases](https://github.com/Tamwai/vnt2_node/releases) and extract it.
2. Copy the files to `/addons/local/vnt2_node/` on HA (on HAOS, use the Samba share `\\<HA-IP>\addons\local\vnt2_node\`). The directory must contain `config.yaml`, `Dockerfile`, `run.sh`, `icon.png`, etc., with `config.yaml` directly in that directory — do not nest an extra level.
3. Click "Check for updates" in the Add-on Store and find "VNT2 Node" under "Local add-ons".
4. Click "Install".

The first installation builds the image and downloads the VNT2 client. Both methods produce the same configuration and usage. The local directory method does not support automatic updates; each upgrade requires copying files manually. The offline archive suits HA instances without internet access or unable to add custom repositories.

---

## 3. Quick start

1. **Before starting**, open the "Configuration" tab and fill in only the required field, "Network code" (called "Network code / Token" in the official client). Leave the rest empty for a plain network join.
2. Save the configuration, click "Start", and open the "Log" tab. A virtual IP such as `10.26.0.x` indicates a successful join.
3. On an access device that has joined the same VNT2 network, open `http://<virtual-IP>:<HA-port>` in a browser (use HA's actual port).

> To pin the virtual IP or device name, set "Virtual IP" and "Device name" on the configuration page. For communication between multiple devices, set the same network password on each.

---

## 4. Configuration reference

Most fields are collapsed under the "Show unused optional configuration options" switch at the bottom of the configuration page and need no change by default. The following are listed by frequency of use.

### Connection

| Field | Requirement | Description |
| --- | --- | --- |
| Network code | Required | Must match on all devices in the same virtual network. Not written to disk, not logged. |
| Server address | Optional (default present) | Multiple entries are allowed, one per line; the client connects to all of them for failover / load balancing. Supports `quic://`, `tcp://`, `wss://`, and `dynamic://` prefixes. Replace with your own address when self-hosting. |
| Network password | Recommended | Must match on all devices in the same network, otherwise peers cannot communicate. Enables end-to-end encryption between nodes. |
| Subscription URL | Optional | Required only when the server issues a `vnt2://join/...` link. Contains a credential; not written to disk, not logged. |
| Certificate mode | Optional | Adjust when the self-hosted server enables TLS: `skip` (default) / `standard` / `finger`. |

### Device

| Field | Requirement | Description |
| --- | --- | --- |
| Device name | Optional | Display name in the virtual network; the hostname is used when empty. |
| Device ID | Optional | Keeps the same identity across restarts. Do not run two clients with the same ID on one host. |
| Virtual IP | Optional | Set when a fixed IP is required; must be within the network subnet and unused by other nodes. Assigned by the server when empty. |
| Device mode | Optional (default `tun`) | `tun` (Layer 3, default, for a plain join), `tap` (Layer 2), `no` (no interface). Confirm the implications before changing. |
| Outbound interface / Interface name | Optional | Set when a specific interface must be used on a multi-interface host. |

### Transport and advanced policies

Leave these empty for a plain network join; set them only when needed:

- **Transport**: MTU, tunnel port / tunnel listen address (mutually exclusive), control port, compression, QUIC RTX, FEC, disable punching, disable broadcast/multicast, allow IKEv2 / WireGuard.
- **Direct / relay / punching policies**: peer addresses, preferred relay nodes, punching models. Format is `target-network,value`; separate multiple rules with newlines (commas inside a rule are not separators).
- **Network-to-network / port mapping**: inbound listening networks, outbound allowed networks, outbound subnet mapping, automatic exit-subnet sync, disable built-in NAT, port mapping, allow as mapping exit. Setting these changes host routing and forwarding.
- **Event scripts**: script path or command invoked on interface creation, disconnect, reconnect, and IP change. Disabled when empty.
- **STUN servers**: UDP / TCP STUN addresses, separated by English commas. These fields are passed through a temporary configuration file, not the command line.

### Add-on

| Field | Description |
| --- | --- |
| Extra arguments | Native command-line arguments not covered above, separated by spaces. Do not set `--conf`; it is reserved by the add-on. Effective in `cli` mode only. |
| Startup delay (seconds) | Wait time before startup. Set to 10–30 when connectivity occasionally fails because the network is not ready. Default 0. |

---

## 5. Configuration profiles

To switch between networks or servers, use the "Configuration profiles" list at the top of the configuration page to add, edit, and remove profiles.

- Only profiles with "Enable this profile" checked are used; when several are checked, the first in list order is applied.
- With no enabled profile, an empty list, or a parse failure, the top-level single-config fields are used and existing settings need no change.
- Profile fields do not inherit top-level values. Each profile is a complete configuration; at minimum set the network code and server address.
- Multi-value fields inside a profile (server / peer_address / input / output / port_mapping / udp_stun / tcp_stun) use English commas; rule fields (turn / punch_model / subnet_mapping) use newlines.
- Only one client per host and network code is supported, so profiles select one configuration to run; multiple instances are not provided.

YAML example:

```yaml
token: "my-network-code"
server:
  - "vnt2.rustvnt.com:29872"
startup_delay: 0

profiles:
  - name: "Home network"
    enabled: true
    token: "home-network-code"
    server: "vnt2.rustvnt.com:29872,tcp://192.168.1.10:29872"
    password: "home-secret"
    device_id: "ha-home-01"
    virtual_ip: "10.26.0.8"
```

---

## 6. Run modes

The top-level "Run mode" field selects the program to start; the default is `cli`. Only one client per host and network code is supported, so the two modes are mutually exclusive; a restart is required after switching.

| Mode | Program | Intended use |
| --- | --- | --- |
| `cli` (default) | `vnt2_cli` client | Join HA to the network and access it remotely. Network credentials are passed on the command line only; not written to disk, not logged. |
| `web` | `vnt2_web` management page | Use the Web management page provided by vnt2_web. The active configuration is written as a `StartConfig` TOML and passed via `--conf`; listen address and authentication are accepted only through command-line arguments and are not written into the TOML. |

The following optional fields are available only in `web` mode:

- `web_auth`: management page authentication, `token` (default) / `none`. With `token` and an empty token, one is generated automatically, saved to `/data/vnt2_web_token` (mode 600), and preserved across restarts; the full access URL including the token is printed to the log. Set `web_api_token` to fix the token. With `none`, no token is set, a warning is logged, and use is restricted to trusted networks.
- `web_addr` / `web_port`: listen address and port of the management page, default `0.0.0.0` / `19099` (with `host_network` for LAN access). The port must be in 1–65535; invalid values fall back to the default.
- `ingress` / `ports` / `webui` are not exposed. The management page is not available through the HA sidebar; open `http://<HA-host-IP>:<web_port>/?token=<token>` directly.
- Before startup the working directory is switched to `/data` and the configuration file is written under `/data/vnt_config/`, with `--conf` using a relative path, so the Web UI "Configuration management" reads and writes the configuration actually in use.

> When multiple `server` entries are set, "Virtual IP" must also be specified or `vnt2_web` fails to start. This is an upstream `StartConfig` validation rule that avoids a reachable management page without network connectivity.

---

## 7. Security notes

- **`web` mode enables token authentication by default** (`web_auth=token`). When the token is empty, one is generated and written to `/data/vnt2_web_token`; the full access URL including the token is printed to the log and the log must be protected. With `web_auth=none` the management page has no authentication, a prominent warning is logged, and use is restricted to trusted networks. `web_addr` defaults to `0.0.0.0`; with `host_network` the port is bound directly on the HA host and is not protected by HA ingress authentication. Verify that only trusted networks can reach it; use `127.0.0.1` if remote access is unnecessary.
- Network code, password, subscription URL, and extra arguments are not printed to the log. Exceptions: in `web` mode the management token is written to `/data/vnt2_web_token` and printed with the full access URL; the startup `StartConfig` TOML contains the network code / password and remains under `/data/vnt_config/` for the Web management page to read and write. Ensure the add-on data directory is accessible only to trusted parties. In `cli` mode credentials are passed as command-line arguments and are theoretically visible to other processes in the same container.
- Network-to-network, port mapping, and "allow as mapping exit" fields change host routing and forwarding. Leave them empty unless their meaning is clear.
- An empty `server` (using the default) connects to the public server for evaluation. For production, self-host a server and set `server` accordingly rather than leaving credentials with a public node long term.

---

## 8. Troubleshooting

### The virtual IP is unreachable from outside

Check in order: the access device has joined the same VNT2 network; mobile data is enabled on a phone (not Wi-Fi); the HA log shows an assigned virtual IP; the port in use is HA's actual port (not 8123, substitute the real value).

### Log shows "profiles parse failed, using flat configuration"

Verify that the profiles on the configuration page were saved, then restart the add-on. Basic operation is unaffected; only single-config mode is used.

### Log shows "network code (token) is empty"

Fill in the required "Network code" on the configuration page. Spaces are not a valid substitute.

### Configuration fields do not match after an upgrade, or the add-on fails to start

Click "Check for updates" in the store so Supervisor re-reads the configuration. If that does not help, reload Supervisor or restart HA and force-refresh the browser cache.

### `server` reports a format error after upgrading from an older version

From 0.2.0 onward, `server` changed from a comma-separated string to a list. Change it to a list with one entry per line on the configuration page, or use `- "address"` in YAML mode. New installations are unaffected.

### Upgrading the VNT2 version

When changing `VNT2_VERSION` in `Dockerfile`, both `VNT2_SHA256_*` values must be updated from the official release asset digests; otherwise the build fails verification.

---

## 9. Version history

| Version | Summary |
| --- | --- |
| 1.0.1 | Shortened the add-on title and repository display name. |
| 1.0.0 | First stable release, bumped from 0.3.11; fixed web-mode server parsing and collapsed token field, added MIT license and offline archive, configuration page wording corrections. |
| 0.3.11 | Web mode authentication and configuration path changes; documentation corrections. |
| 0.3.10 | Version bump only, used to verify custom repository online updates. |
| 0.3.9 | Fixed loss of special characters in TOML, added build digest verification, expanded security notes. |
| 0.3.8 | Added `cli` / `web` run modes. |
| 0.3.0 – 0.3.7 | Added configuration profiles, changed `server` to a multi-value list, configuration page adjustments. |

See [CHANGELOG.md](CHANGELOG.md) for the complete change log.

Field-to-command-line mapping: configuration fields follow VNT2 v2.0.11 `FileConfig`; long option names come from `Args` in the same version. `subscription` maps to `--sub`, `udp_stun` / `tcp_stun` are configuration-file only, and `no_tun` is deprecated and no longer provided.

---

## 10. Upstream project and credits

This add-on is a Home Assistant wrapper around the VNT2 client. It contains no upstream source code and does not modify it; the build downloads the prebuilt package for the target architecture from the official upstream release and pins its SHA-256 digest in the `Dockerfile`.

- **Upstream project**: VNT2 — an efficient VPN for remote networking and NAT traversal.
  - Website: https://rustvnt.com
  - Repository: https://github.com/vnt-dev/vnt
  - License: Apache License 2.0 (https://www.apache.org/licenses/LICENSE-2.0)
- **Version used**: v2.0.11 (see `VNT2_VERSION` in the `Dockerfile`); upgrading requires updating both architecture-specific SHA-256 digests.
- **This add-on**: the packaging scripts, configuration schema, and documentation are maintained in this repository at https://github.com/Tamwai/vnt2_node , licensed under the MIT License (see `LICENSE` in the repository root).

The VNT2 client is copyright of the upstream project authors and is licensed under the Apache License 2.0. This add-on makes no modifications to the upstream source; when redistributing, retain the upstream license and copyright notices. The MIT License applies only to the original packaging scripts, configuration schema, and documentation in this repository; it does not cover the upstream VNT2 client or its icon.

The `icon.png` in this repository is derived from the upstream VNT desktop icon (`vnt-desktop/src-tauri/icons/icon.png`), resized to 256×256, and is likewise licensed under the upstream Apache License 2.0.
