# 版本记录

## 1.0.2
- 删除管理页鉴权方式里的 `none` 档：上游 `vnt2_web` 不支持无鉴权，`none` 实际会生成随机令牌。
- 管理页令牌留空时改为每次启动生成新令牌，不再沿用上次保存的值；填固定值则每次启动复用同一令牌。令牌仍随完整访问地址打印到日志。
- 加载项信息页精简为简版，完整说明移至加载项「文档」页。

**English:**
- Removed the `none` authentication option: upstream `vnt2_web` always requires a token and generates a random one when none is provided.
- Leaving the management token empty now generates a new token on every start instead of reusing the saved value; setting a fixed value reuses the same token on every start. The token is still printed with the full access URL in the log.
- The add-on info page was shortened; the full documentation moved to the add-on documentation tab.

## 1.0.1
- 调整加载项标题与 README 文案。

**English:**
- Adjusted the add-on title and README wording.

## 1.0.0
- 修复 `web` 模式多条服务端地址读取失败，兼容 bashio 返回换行纯文本的情况。
- 修复管理页 API 令牌输入框默认被折叠、无法直接填写的问题。
- README 新增英文版，补充上游项目引用、版权说明与 MIT 许可证（`LICENSE`），并添加加载项图标。
- 修正加载项详情页「更多详情」的跳转地址。
- 修正配置页若干字段的说明文字与过期章节引用。
- 提供离线安装压缩包。

**English:**
- Fixed web mode failing to read multiple server addresses when bashio returns newline-separated plain text.
- Fixed the management page API token field being collapsed by default and not directly editable.
- Added an English README, upstream project credits, copyright notes, an MIT license (`LICENSE`), and an add-on icon.
- Corrected the "More info" link on the add-on details page.
- Corrected wording and outdated chapter references in several configuration page fields.
- Provided an offline installation archive.

## 0.3.11
- 网页管理页默认开启令牌鉴权：令牌留空会自动生成并保存，日志里会给出带令牌的完整访问地址；也可以关闭鉴权，此时日志会打出醒目的风险警告。
- 配置多条服务端地址却没填虚拟 IP 时，启动前会明确报错。
- 附加参数只在命令行模式下生效，并会校验填写内容是否合法。
- 构建自检失败时会直接中断，不再放行。
- 安全提醒补充了令牌会落盘、完整访问地址会进日志的例外说明；配置页相关文案做了订正。

**English:**
- Token authentication is enabled by default on the web management page: an empty token is generated and saved automatically, and the full access URL is printed to the log; authentication can be disabled, which logs a prominent warning.
- Starting with multiple server addresses but no virtual IP now fails with a clear error before launch.
- Extra arguments apply only in CLI mode and are validated.
- A failed build check now aborts the build instead of letting it pass.
- Security notes cover the exceptions where the token is written to disk and the full access URL is logged; configuration page wording was corrected.

## 0.3.10
仅递增版本号，用于验证自定义仓库的在线更新；功能与 0.3.9 一致。

**English:** Version bump only, used to verify custom repository online updates; functionality is identical to 0.3.9.

## 0.3.9
- 修复配置里带 `tcp://` 前缀的地址、含特殊字符的密码等被吞掉、导致设置失效的问题。
- 构建时加入官方摘要校验，避免安装包被篡改。
- 配置页补充管理页暴露风险的提示；管理页端口增加范围校验，填错会提示。
- 加载项显示名改为「VNT2 组网 · 外网访问 HA」。

**English:**
- Fixed addresses with a `tcp://` prefix and passwords containing special characters being dropped, which invalidated settings.
- Added official digest verification during the build to prevent tampering with the client package.
- Added a configuration page warning about exposing the management page, and range validation for its port.
- Renamed the add-on to "VNT2 组网 · 外网访问 HA".

## 0.3.8
新增命令行与网页管理页两种运行模式，可按需切换。

**English:** Added CLI and web management page run modes, switchable as needed.

## 0.3.5 ~ 0.3.7
调整配置页的层次与文案，字段结构未变。

**English:** Adjusted the configuration page layout and wording; the field structure is unchanged.

## 0.3.0 ~ 0.3.4
新增多套配置（预设），服务端地址可以填多个。

**English:** Added configuration profiles and support for multiple server addresses.
