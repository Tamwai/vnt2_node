# VNT2 Node

[中文](#chinese) | [English](#english)

---

<a id="chinese"></a>

VNT2 组网 · 外网访问 HA

使 Home Assistant 主机加入 VNT2 虚拟网络。主机获得虚拟 IP 后，已加入同一 VNT2 网络的设备可通过该 IP 访问 HA，无需公网 IP 或端口映射。默认配置仅使 HA 主机入网，不共享家庭局域网、不修改主机路由。

---

## 一、前置条件

- HA 主机已启用 `/dev/net/tun`（加载项需创建虚拟网卡）。
- 已有一个 VNT2 组网。可使用官方公共服务器体验，生产环境建议自建服务端。
- 访问端设备（手机、电脑）同样安装 VNT2 客户端并加入**同一组网**，否则无法访问虚拟 IP。本加载项只负责 HA 主机一侧的入网，不提供对未入网设备的入口。
- 同一网络内所有设备的组网编号一致；如设置密码，密码也须一致。
- 官方服务端地址已预置：`vnt2.rustvnt.com:29872`。

> 镜像构建阶段按主机架构（amd64 / aarch64）下载对应的 VNT2 v2.0.11 客户端，仅下载一个压缩包并执行官方 sha256 校验；该过程不在运行时进行。

---

## 二、安装

两种方式任选其一。推荐使用自定义仓库，可由 HA 自动检查更新。

### 方式 A：自定义仓库（公开仓库）

1. HA 界面 →「设置」→「加载项」→「加载项商店」（2026.11 起为「设置」→「应用」→「安装应用」）。
2. 右上角 ⋮ →「仓库」（Repositories）。
3. 填入 `https://github.com/Tamwai/vnt2_node`，点击「添加」。
4. 再次打开 ⋮ →「重载」，等待页面刷新。
5. 在商店中找到「VNT2 Node」，进入后点击「安装」。

> 自定义仓库仅支持公开仓库。Supervisor 使用匿名 `git clone` 拉取，不提供凭据输入入口，私有仓库无法添加。

### 方式 B：本地目录 / 离线压缩包

1. 获取加载项文件：直接复制本仓库文件，或从 [GitHub Releases](https://github.com/Tamwai/vnt2_node/releases) 下载对应版本的 `vnt2_node-<版本>.zip` 并解压。
2. 将文件复制至 HA 的 `/addons/local/vnt2_node/`（HAOS 虚拟机可通过 Samba 共享 `\\<HA-IP>\addons\local\vnt2_node\` 访问）。目录须包含 `config.yaml`、`Dockerfile`、`run.sh`、`icon.png` 等文件，`config.yaml` 直接位于该目录内，不要多套一层。
3. 在加载项商店点击右上角「检查更新」，在「本地加载项」中找到「VNT2 Node」。
4. 点击「安装」。

首次安装需构建镜像并下载 VNT2 客户端。两种方式安装完成后的配置与使用方法一致。本地目录方式不支持自动更新，每次升级需手动复制文件。离线压缩包适合无外网环境或无法添加自定义仓库的 HA 实例。

---

## 三、快速开始

1. **启动前**进入「配置」页，仅填写必填项「组网编号」（官方客户端称「网络编号 / Token」）。其余字段留空即为纯入网。
2. 保存配置，点击「启动」，打开「日志」页。出现形如 `10.26.0.x` 的虚拟 IP 即表示入网成功。
3. 在已加入同一 VNT2 网络的访问端设备上，通过浏览器访问 `http://<虚拟IP>:<HA端口>`（端口按 HA 实际配置填写）。

> 固定虚拟 IP 或设备名时，填写配置页的「虚拟 IP」「设备名称」。多台设备互通时，须设置相同的组网密码。

---

## 四、配置参考

多数字段收在配置页底部的「显示未使用的可选配置选项」开关内，默认无需设置。以下按使用频率列出。

### 连接

| 字段 | 必填性 | 说明 |
| --- | --- | --- |
| 组网编号 | 必填 | 同一虚拟网络内所有设备须一致。不写入文件，不进入日志。 |
| 服务端地址 | 可选（有默认值） | 可填写多条，每行一条，客户端同时连接并实现容灾 / 负载均衡。支持 `quic://`、`tcp://`、`wss://`、`dynamic://` 前缀。自建服务端时改为对应地址。 |
| 组网密码 | 建议填写 | 同一网络内所有设备须一致，否则无法互通；设置后节点间数据端到端加密。 |
| 订阅链接 | 可选 | 服务端签发 `vnt2://join/...` 链接时填写。含凭据，不写入文件，不进入日志。 |
| 证书校验 | 可选 | 自建服务端启用 TLS 时按需设置：`skip`（默认）/ `standard` / `finger`。 |

### 设备

| 字段 | 必填性 | 说明 |
| --- | --- | --- |
| 设备名称 | 可选 | 虚拟网络中的显示名称，留空时使用主机名。 |
| 设备 ID | 可选 | 固定后重启保持同一身份。同一主机不应运行两个相同 ID 的客户端。 |
| 虚拟 IP | 可选 | 需固定 IP 时填写，须位于该网络网段内且不与其他节点冲突；留空时由服务端分配。 |
| 网卡模式 | 可选（默认 `tun`） | `tun`（三层，默认，纯入网使用）、`tap`（二层）、`no`（无网卡）。修改前须确认影响。 |
| 出口网卡 / 网卡名称 | 可选 | 多网卡环境需指定线路时填写。 |

### 传输与高级策略

以下字段留空即为纯入网，仅在明确需要时设置：

- **传输**：MTU、隧道端口 / 隧道监听地址（二者互斥）、控制端口、压缩、QUIC 优化传输、前向纠错、关闭打洞、关闭广播组播、允许 IKEv2 / WireGuard。
- **直连 / 中转 / 打洞策略**：可直连节点地址、优先中转节点、打洞方式。格式为「目标网段,值」，多条规则以换行分隔（规则内的逗号不作为分隔符）。
- **点对网 / 端口映射**：入栈监听网段、出栈允许网段、出栈网段映射、自动同步出口子网、关闭内置 NAT、端口映射、允许作为映射出口。填写后改变本机路由与转发行为。
- **事件脚本**：网卡创建、掉线、重连、IP 变化时调用的脚本路径或命令。留空不启用。
- **STUN 服务器**：UDP / TCP STUN 地址，多个以英文逗号分隔。此类字段通过临时配置文件传递，不走命令行。

### 加载项

| 字段 | 说明 |
| --- | --- |
| 附加参数 | 上述字段未覆盖的原生命令行参数，以空格分隔。不可填写 `--conf`，该参数由加载项占用。仅 `cli` 模式生效。 |
| 启动延迟（秒） | 启动前等待的秒数。网络未就绪导致偶发连接失败时可设为 10–30，默认 0。 |

---

## 五、多套配置（预设）

需在不同网络、不同服务端之间切换时，使用配置页顶部的「多套配置」列表，可新增 / 编辑 / 删除预设。

- 仅勾选「启用此预设」的条目生效；多条同时勾选时，按列表顺序取第一条。
- 未勾选任何预设、列表为空或解析失败时，回退至单配置字段，原有配置无需修改。
- 预设字段不继承顶层值，每套预设为完整配置，至少填写组网编号和服务端地址。
- 预设内多值字段（server / peer_address / input / output / port_mapping / udp_stun / tcp_stun）以英文逗号分隔；规则型字段（turn / punch_model / subnet_mapping）以换行分隔。
- 同一主机、同一组网编号仅运行一个客户端，因此此处仅选择一套预设运行，不提供多实例。

YAML 模式结构示例：

```yaml
token: "my-network-code"
server:
  - "vnt2.rustvnt.com:29872"
startup_delay: 0

profiles:
  - name: "家庭网络"
    enabled: true
    token: "home-network-code"
    server: "vnt2.rustvnt.com:29872,tcp://192.168.1.10:29872"
    password: "home-secret"
    device_id: "ha-home-01"
    virtual_ip: "10.26.0.8"
```

---

## 六、运行模式

配置页顶层「运行模式」决定启动的程序，默认 `cli`。同一主机、同一组网编号仅运行一个客户端，两种模式严格二选一；切换后须重启加载项生效。

| 模式 | 启动程序 | 适用场景 |
| --- | --- | --- |
| `cli`（默认） | `vnt2_cli` 入网客户端 | 仅使 HA 入网并从外网访问 HA。组网凭据仅通过命令行传递，不写入文件，不进入日志。 |
| `web` | `vnt2_web` 管理端 | 使用 vnt2_web 提供的 Web 管理页。当前生效配置写成 `StartConfig` TOML，经 `--conf` 传递给 vnt2_web；管理页监听与鉴权仅认命令行参数，不写入该 TOML。 |

`web` 模式下配置页另有下列可选字段，仅在 `web` 模式生效：

- `web_auth`：管理页鉴权方式，`token`（默认）/ `none`。选择 `token` 且令牌留空时自动生成，保存至加载项数据目录 `/data/vnt2_web_token`（权限 600），重启后保持不变，并将带令牌的完整访问地址打印到日志；需固定令牌时填写 `web_api_token`。选择 `none` 时不设令牌，日志打印风险警告，仅限可信网络使用。
- `web_addr` / `web_port`：管理页监听地址与端口，默认 `0.0.0.0` / `19099`（配合 `host_network` 供局域网访问）。端口须在 1–65535 范围内，非法值回退默认值。
- 不提供 `ingress` / `ports` / `webui`，管理页不经 HA 侧边栏暴露，直接访问 `http://<HA主机IP>:<web_port>/?token=<令牌>`。
- 启动前将工作目录切换至 `/data`，配置文件生成于 `/data/vnt_config/`，`--conf` 使用相对路径，使网页「配置管理」读写的即为当前生效配置。

> 填写多条 `server` 时须同时指定「虚拟 IP」，否则 `vnt2_web` 启动报错。此为上游 `StartConfig` 的校验规则，用于避免管理页可用但网络不通的状态。

---

## 七、安全说明

- **`web` 模式默认启用令牌鉴权**（`web_auth=token`）。令牌留空时自动生成并写入 `/data/vnt2_web_token`，日志打印带令牌的完整访问地址，须妥善保管日志。改为 `web_auth=none` 后管理页无鉴权，日志打印醒目警告，仅限可信网络使用。`web_addr` 默认 `0.0.0.0`，加载项启用 `host_network`，端口直接监听在 HA 主机上，不受 HA ingress 鉴权保护；须确认仅可信网络可访问，必要时改为 `127.0.0.1`。
- 组网编号、密码、订阅链接、附加参数的内容不打印到日志。例外：`web` 模式的管理页令牌写入 `/data/vnt2_web_token` 并随完整访问地址打印到日志；启动用的 `StartConfig` TOML 含组网编号 / 密码，保留在 `/data/vnt_config/` 供网页管理页读写。须确保加载项数据目录仅对可信主体开放。`cli` 模式下凭据通过命令行参数传递，同容器内进程理论上可读取命令行。
- 点对网、端口映射、允许作为映射出口等字段会改变本机路由与转发行为。含义不明时保持留空。
- `server` 留空（使用默认值）时连接公共服务端，便于体验；生产环境建议自建服务端并填入 `server`，避免组网凭据长期交由公共节点。

---

## 八、故障排查

### 外网无法访问虚拟 IP

依次确认：访问端设备已加入同一 VNT2 网络；手机蜂窝数据已启用（非 Wi-Fi）；HA 日志中已分配虚拟 IP；访问端口为 HA 实际端口（非 8123 时按实际值填写）。

### 日志提示「profiles 解析失败，使用顶层扁平配置」

检查配置页预设是否保存成功，保存后重启加载项。该状态不影响基本使用，仅回退至单配置。

### 日志提示「组网编号(token)为空」

在配置页填写必填的「组网编号」，不可使用空格代替。

### 升级后配置页字段不匹配或加载项无法启动

在商店点击「检查更新」使 Supervisor 重新读取配置；仍未恢复时重载 Supervisor 或重启 HA，并强制刷新浏览器缓存。

### 从旧版本升级后 `server` 提示格式错误

0.2.0 起 `server` 由逗号分隔的单值字符串改为列表。在配置页改为每行一条的列表，或在 YAML 模式写为 `- "地址"`。新安装用户无需处理。

### 升级 VNT2 版本

修改 `Dockerfile` 中的 `VNT2_VERSION` 时，须同步更新两个 `VNT2_SHA256_*` 值（取自官方 release 资产摘要），否则构建因校验失败中断。

---

## 九、版本记录

| 版本 | 摘要 |
| --- | --- |
| 1.0.1 | 缩短加载项标题与仓库显示名；README 合并中英内容，语言切换改为页内锚点。 |
| 1.0.0 | 首个稳定版本，版本号由 0.3.11 升至 1.0.0；修复 web 模式 server 读取与令牌输入框折叠问题，新增 MIT 许可证与离线安装包，配置页文案订正。 |
| 0.3.11 | web 模式鉴权与配置路径调整，文档订正。 |
| 0.3.10 | 版本号递增，用于验证自定义仓库在线更新链路。 |
| 0.3.9 | 修复 TOML 特殊字符丢失，构建增加摘要校验，补充安全提示。 |
| 0.3.8 | 新增 `cli` / `web` 运行模式。 |
| 0.3.0 ~ 0.3.7 | 新增多套配置，`server` 改为多值列表，配置页调整。 |

完整变更记录见 [CHANGELOG.md](https://github.com/Tamwai/vnt2_node/blob/main/CHANGELOG.md)。

字段与命令行长名对照：配置文件字段依据 VNT2 v2.0.11 的 `FileConfig`，命令行长名取自同版本 `Args`。`subscription` 对应 `--sub`，`udp_stun` / `tcp_stun` 仅可通过配置文件设置，`no_tun` 已废弃且不再提供。

---

## 十、上游项目与版权

本加载项是 VNT2 客户端的 Home Assistant 封装，不含且未修改上游源码；构建时从上游官方 release 下载对应架构的预编译包，并在 `Dockerfile` 中固定 SHA-256 摘要。

- **上游项目**：VNT2 — 简便高效的异地组网、内网穿透工具
  - 官网：https://rustvnt.com
  - 仓库：https://github.com/vnt-dev/vnt
  - 许可证：Apache License 2.0（https://www.apache.org/licenses/LICENSE-2.0）
- **使用版本**：v2.0.11（见 `Dockerfile` 中的 `VNT2_VERSION`）；升级时须同步更新两个架构的 SHA-256 摘要。
- **本加载项**：打包脚本、配置 schema 与文档由本仓库维护，仓库地址 https://github.com/Tamwai/vnt2_node ，采用 MIT License（见仓库根目录 `LICENSE`）。

VNT2 客户端的版权归上游项目作者所有，依 Apache License 2.0 授权使用与分发。本加载项未对上游源码作任何修改；重新分发时请保留上游许可与版权声明。MIT License 仅适用于本仓库原创的打包脚本、配置 schema 与文档，不覆盖上游 VNT2 客户端及其图标。

本仓库根目录的 `icon.png` 取自上游 VNT 桌面版图标（`vnt-desktop/src-tauri/icons/icon.png`），缩放为 256×256，同样遵循上游的 Apache License 2.0。

---

<a id="english"></a>

VNT2 Networking · Remote Access to HA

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
| 1.0.1 | Shortened the add-on title and repository display name; merged bilingual README content and switched to in-page language anchors. |
| 1.0.0 | First stable release, bumped from 0.3.11; fixed web-mode server parsing and collapsed token field, added MIT license and offline archive, configuration page wording corrections. |
| 0.3.11 | Web mode authentication and configuration path changes; documentation corrections. |
| 0.3.10 | Version bump only, used to verify custom repository online updates. |
| 0.3.9 | Fixed loss of special characters in TOML, added build digest verification, expanded security notes. |
| 0.3.8 | Added `cli` / `web` run modes. |
| 0.3.0 – 0.3.7 | Added configuration profiles, changed `server` to a multi-value list, configuration page adjustments. |

See [CHANGELOG.md](https://github.com/Tamwai/vnt2_node/blob/main/CHANGELOG.md) for the complete change log.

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
