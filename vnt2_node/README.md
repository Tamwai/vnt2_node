# Home Assistant App: VNT2 Node

让 Home Assistant 主机加入 VNT2 虚拟网络，通过虚拟 IP 从外网访问 HA。

Joins your Home Assistant host to a VNT2 virtual network and reaches HA remotely via a virtual IP.

![Supports aarch64 Architecture][aarch64-shield]
![Supports amd64 Architecture][amd64-shield]
![Project Maintenance][maintenance-shield]
![Version][version-shield]
![MIT License][license-shield]

## About

本加载项在 Home Assistant 主机上运行 VNT2 客户端，把主机接入 VNT2 虚拟网络。安装并启动后，其他设备即可通过虚拟 IP 直接访问 Home Assistant。支持 `cli` / `web` 两种运行模式与多套配置预设，网页管理页默认启用令牌鉴权。

This add-on runs the VNT2 client on your Home Assistant host and joins it to a VNT2 virtual network. Once started, Home Assistant is reachable from other devices via the assigned virtual IP. It supports `cli` / `web` modes and multiple configuration profiles, and the web management page is protected by a token by default.

完整说明（安装方式、配置项逐项解释、安全说明与常见问题）见加载项详情页的「文档」标签，或访问 GitHub 仓库：<https://github.com/Tamwai/vnt2_node>

Full documentation (installation, per-option explanations, security notes, and troubleshooting) is available in the add-on's Documentation tab, or on GitHub: <https://github.com/Tamwai/vnt2_node>

[aarch64-shield]: https://img.shields.io/badge/aarch64-yes-success
[amd64-shield]: https://img.shields.io/badge/amd64-yes-success
[maintenance-shield]: https://img.shields.io/badge/Maintained-yes-success
[version-shield]: https://img.shields.io/github/v/tag/Tamwai/vnt2_node?label=Version&sort=semver
[license-shield]: https://img.shields.io/github/license/Tamwai/vnt2_node?label=License
