#!/command/with-contenv bashio
# VNT2 节点入网启动脚本（VNT2 v2.0.11；cli 模式用 vnt2_cli，web 模式用 vnt2_web）
#
# 覆盖 v2.0.11 src/args_config.rs 中 FileConfig / Args 的全部可调字段：
#   1) 命令行支持的字段：用 Args 结构体的真实 clap 长名拼参；
#   2) 仅配置文件支持的 udp_stun / tcp_stun：写入临时 TOML 并经 --conf 加载；
#   3) 同时提供命令行与 --conf 时，v2.0.11 build_from_args_and_file 采用
#      「命令行优先、配置文件兜底」合并；TOML 只写数组类字段，不干扰其余参数。
# 不填写任何新增 / 点对网 / 端口映射 / STUN 项时即纯入网，命令行与旧版等价。
# server 自 0.2.0 起改为多值数组（schema "- str"），由 add_server 用 jq 逐项拼 --server，
# 并兼容旧版「逗号分隔单值字符串」；其余列表字段仍走 add_list。
#
# 0.3.0 多套配置（profiles）：
#   - 取第一条 enabled=true 的预设，把它的字段当作配置值来源（pv）；
#   - 预设内数组类字段（server/peer_address/turn/punch_model/input/output/
#     subnet_mapping/port_mapping/udp_stun/tcp_stun）转成 TOML 字符串数组经 --conf 加载，
#     命令行不再重复拼这些字段，避免被「命令行优先」覆盖；
#   - cli 模式：凭据（token/password/subscription）与其余标量字段仍走命令行，不写 TOML、不进日志；
#     web 模式：凭据写进 /data/vnt_config/ 下的 StartConfig TOML 供管理页读写，管理页令牌
#     另存 /data/vnt2_web_token 并随完整访问地址打印到日志（详见 README「七、安全说明」）；
#   - tunnel_addr 为 CLI 专属（FileConfig 无此键）也走命令行；
#   - profiles 为空 / 全部未启用 / 解析失败时 PROFILE_JSON 为空，pv 直接透传
#     bashio::config，脚本行为与 0.2.x 逐字一致。

set -e

bashio::log.info "VNT2 节点入网启动"

# --- 多套配置：选取第一条 enabled=true 的预设 ---
PROFILE_JSON=""
profiles_raw=""
if bashio::config.has_value 'profiles'; then
    profiles_raw="$(bashio::config 'profiles')"
fi
if [[ -n "${profiles_raw}" && "${profiles_raw}" != "null" && "${profiles_raw}" != "[]" ]]; then
    # HA 配置页的 enabled 可能落成布尔 true，也可能落成字符串 "true"，这里两种都兼容（M5）。
    PROFILE_JSON="$(printf '%s' "${profiles_raw}" \
        | jq -c '[.[] | select((.enabled == true) or (.enabled == "true"))][0] // empty' 2>/dev/null || true)"
    if [[ -z "${PROFILE_JSON}" ]]; then
        if [[ "${profiles_raw:0:1}" == "[" ]]; then
            bashio::log.info "未勾选任何启用的预设，使用顶层扁平配置"
        else
            bashio::log.info "profiles 解析失败，使用顶层扁平配置"
        fi
    fi
fi

if [[ -n "${PROFILE_JSON}" ]]; then
    profile_name="$(printf '%s' "${PROFILE_JSON}" | jq -r '.name // empty' 2>/dev/null || true)"
    bashio::log.info "已启用配置预设：${profile_name:-（未命名）}（顶层扁平字段本次不生效）"
fi

# 值来源：预设模式从 PROFILE_JSON 取；否则透传 bashio::config。
# 注：pv 的 tostring 假设预设内字段都是标量字符串；顶层扁平模式的数组（server 等）
#     由 add_server / bashio::config 直接按 JSON 数组处理，不经 pv 的 tostring（M3）。
pv() {
    local key="$1" val=""
    if [[ -n "${PROFILE_JSON}" ]]; then
        val="$(printf '%s' "${PROFILE_JSON}" \
            | jq -r --arg k "${key}" 'if has($k) and (.[$k] != null) then (.[$k] | tostring) else "" end' 2>/dev/null || true)"
    elif bashio::config.has_value "${key}"; then
        val="$(bashio::config "${key}")"
    fi
    printf '%s' "${val}"
}

# 预设模式下由 --conf 的 TOML 数组提供的字段（命令行不再拼，避免被覆盖）
toml_field() {
    [[ -n "${PROFILE_JSON}" ]] || return 1
    case "$1" in
        server|peer_address|turn|punch_model|input|output|subnet_mapping|port_mapping|udp_stun|tcp_stun)
            return 0 ;;
    esac
    return 1
}

# --- 运行模式（0.3.8 新增）---
# mode 是顶层字段，不属于 profiles 预设，因此直接读顶层配置，不走 pv 的预设优先逻辑。
# cli（默认）：保持 0.3.7 的拼参与 exec vnt2_cli，逐字零回归。
# web：把当前生效的那套配置写成 StartConfig TOML 经 --conf 喂给 vnt2_web，配置文件落在
#      /data/vnt_config/ 供网页读写；管理页监听与鉴权只认命令行 --addr / --token，不写进 TOML。
#      同一台机器上同一组网编号只跑一个客户端，严格二选一。
# 切的是启动时跑哪个工作形态，不是运行时热切换，改完需重启加载项。
mode="cli"
if bashio::config.has_value 'mode'; then
    _mode="$(bashio::config 'mode')"
    if [[ -n "${_mode}" ]]; then
        mode="${_mode}"
    fi
fi
if [[ "${mode}" != "cli" && "${mode}" != "web" ]]; then
    bashio::log.warning "未知运行模式「${mode}」，按 cli 启动"
    mode="cli"
fi

# web_auth / web_* 为 web 模式专属字段，统一挪到下方 web 分支内读取（cli 分支不读，零回归）。

token="$(pv 'token')"
delay="$(pv 'startup_delay')"

if [[ -z "${token}" ]]; then
    echo "[ERROR] 组网编号(token)为空，请到加载项『配置』页填写。" >&2
    exit 1
fi

if [[ "${delay}" =~ ^[0-9]+$ ]] && (( delay > 0 )); then
    bashio::log.info "按配置延迟 ${delay} 秒启动"
    sleep "${delay}"
fi

# 网卡模式默认 tun（三层，纯入网所需）；配置页可覆盖为 tap / no
device_mode="tun"
if [[ -n "$(pv 'device_mode')" ]]; then
    device_mode="$(pv 'device_mode')"
fi

args=( --network-code "${token}" --device-mode "${device_mode}" )

# 单值参数：仅当配置页显式填写且非空时追加
add_value() {
    local key="$1" flag="$2" val
    if toml_field "${key}"; then return 0; fi
    val="$(pv "${key}")"
    if [[ -n "${val}" ]]; then
        args+=( "${flag}" "${val}" )
    fi
    return 0
}

# 布尔开关：仅当显式为 true 时追加（false / 留空都不追加，保持客户端默认）
add_flag() {
    local key="$1" flag="$2" val
    if toml_field "${key}"; then return 0; fi
    val="$(pv "${key}")"
    if [[ "${val}" == "true" ]]; then
        args+=( "${flag}" )
    fi
    return 0
}

# 列表参数：逗号或换行分隔，逐项重复同一长名（对应 Args 的 Vec 字段，值内不含逗号）
add_list() {
    local key="$1" flag="$2" raw item
    local -a parts
    if toml_field "${key}"; then return 0; fi
    raw="$(pv "${key}")"
    [[ -z "${raw}" ]] && return 0
    raw="${raw//$'\n'/,}"
    IFS=',' read -r -a parts <<< "${raw}"
    for item in "${parts[@]}"; do
        item="${item#"${item%%[![:space:]]*}"}"
        item="${item%"${item##*[![:space:]]}"}"
        if [[ -n "${item}" ]]; then
            args+=( "${flag}" "${item}" )
        fi
    done
    return 0
}

# 规则型列表：按「换行」分隔多条，每行作为一条完整规则重复同一长名。
# 用于单值内含逗号的结构化规则（如 turn 的「目标网段,中转IP」），
# 逗号是值内格式符，不能当条目分隔符，故只按行拆、不按逗号拆。
add_rules() {
    local key="$1" flag="$2" raw line
    if toml_field "${key}"; then return 0; fi
    raw="$(pv "${key}")"
    [[ -z "${raw}" ]] && return 0
    while IFS= read -r line; do
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        if [[ -n "${line}" ]]; then
            args+=( "${flag}" "${line}" )
        fi
    done <<< "${raw}"
    return 0
}

# --- 连接 ---
# server 为多值数组（schema "- str"）：bashio::config 返回 JSON 数组文本，用 jq 逐项取值；
# HA 基础镜像自带 jq（bashio 依赖）；兼容旧版「逗号分隔的单值字符串」；全程不打印地址内容。
add_server() {
    local raw item
    local -a items=()
    if toml_field 'server'; then return 0; fi
    raw="$(pv 'server')"
    [[ -z "${raw}" ]] && return 0
    if [[ "${raw:0:1}" == "[" ]]; then
        while IFS= read -r item; do items+=( "${item}" ); done < <(printf '%s' "${raw}" | jq -r '.[]? // empty')
    else
        IFS=',' read -r -a items <<< "${raw//$'\n'/,}"
    fi
    for item in "${items[@]}"; do
        item="${item#"${item%%[![:space:]]*}"}"
        item="${item%"${item##*[![:space:]]}"}"
        [[ -n "${item}" ]] && args+=( '--server' "${item}" )
    done
    return 0
}
add_server
add_value  'subscription'       '--sub'

# --- 安全 ---
add_value  'password'           '--password'
add_value  'cert_mode'          '--cert-mode'

# --- 设备 ---
add_value  'device_name'        '--device-name'
add_value  'device_id'          '--device-id'
add_value  'virtual_ip'         '--ip'
add_value  'tun_name'           '--tun-name'
add_value  'outbound_interface' '--outbound-interface'

# --- 传输 ---
add_value  'mtu'                '--mtu'
# tunnel_addr 与 tunnel_port 在 v2.0.11 互斥，二者只拼其一（同时填写时以 tunnel_addr 为准）
if [[ -n "$(pv 'tunnel_addr')" ]]; then
    add_list 'tunnel_addr' '--tunnel-addr'
else
    add_value 'tunnel_port' '--tunnel-port'
fi
add_value  'ctrl_port'          '--ctrl-port'
add_flag   'compression'        '--compress'
add_flag   'rtx'                '--rtx'
add_flag   'fec'                '--fec'
add_flag   'no_punch'           '--no-punch'
add_flag   'no_broadcast'       '--no-broadcast'
add_flag   'allow_ikev2'        '--allow-ikev2'
add_flag   'allow_wireguard'    '--allow-wireguard'

# --- 直连 / 中转 / 打洞策略（v2.0.11 新增 CLI 长名） ---
add_list   'peer_address'       '--peer-address'
add_rules  'turn'               '--turn'
add_rules  'punch_model'        '--punch-model'

# --- 点对网 / 端口映射（留空即不追加任何参数，保持纯入网） ---
add_list   'input'              '--input'
add_list   'output'             '--output'
add_rules  'subnet_mapping'     '--subnet-mapping'
add_flag   'auto_sync_subnet'   '--auto-sync-subnet'
add_list   'port_mapping'       '--port-mapping'
add_flag   'no_nat'             '--no-nat'
add_flag   'allow_mapping'      '--allow-mapping'

# --- 事件脚本（v2.0.11 新增） ---
add_value  'event_script'       '--event-script'

# --- 数组类字段写 TOML，经 --conf 加载 ---
# 扁平模式、预设模式与 web 模式的 StartConfig 统一用 jq 生成 TOML 基本字符串。
toml_item() {
    # jq -Rs 产出的 JSON 字符串是 TOML 基本字符串的合法子集，
    # 会正确转义引号 / 反斜杠 / 控制字符，并保留 / @ ! = , : - 空格等合法字符。
    # 0.3.9 前扁平模式曾用 tr -cd 白名单静默删字符：tcp://a:1 -> tcp:a:1、
    # 含特殊字符的密码被篡改、事件脚本路径失效，已统一改为 jq。
    printf '%s' "$1" | jq -Rs '.'
}

# 逗号 / 换行分隔的普通数组
toml_array_csv() {
    local raw="$1" out="" item
    local -a parts
    raw="${raw//$'\n'/,}"
    IFS=',' read -r -a parts <<< "${raw}"
    for item in "${parts[@]}"; do
        item="${item#"${item%%[![:space:]]*}"}"
        item="${item%"${item##*[![:space:]]}"}"
        if [[ -z "${item}" ]]; then
            continue
        fi
        if [[ -n "${out}" ]]; then
            out+=", "
        fi
        out+="$(toml_item "${item}")"
    done
    printf '[%s]' "${out}"
}

# 按行分隔的规则数组（元素内逗号是格式符，不能当分隔符）
toml_array_lines() {
    local raw="$1" out="" line
    while IFS= read -r line; do
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        if [[ -z "${line}" ]]; then
            continue
        fi
        if [[ -n "${out}" ]]; then
            out+=", "
        fi
        out+="$(toml_item "${line}")"
    done <<< "${raw}"
    printf '[%s]' "${out}"
}

conf_lines=()
if [[ -n "${PROFILE_JSON}" ]]; then
    # 预设模式：数组字段名与 v2.0.11 FileConfig 完全一致，全部转成字符串数组
    for spec in \
        'server:csv' 'peer_address:csv' 'turn:lines' 'punch_model:lines' \
        'input:csv' 'output:csv' 'subnet_mapping:lines' 'port_mapping:csv' \
        'udp_stun:csv' 'tcp_stun:csv'; do
        key="${spec%%:*}"
        mode="${spec##*:}"
        raw="$(pv "${key}")"
        [[ -z "${raw}" ]] && continue
        if [[ "${mode}" == "lines" ]]; then
            arr="$(toml_array_lines "${raw}")"
        else
            arr="$(toml_array_csv "${raw}")"
        fi
        [[ "${arr}" == "[]" ]] && continue
        conf_lines+=( "${key} = ${arr}" )
    done
else
    # 扁平模式：与 0.2.x 一致，仅 STUN 两项
    udp_raw="$(pv 'udp_stun')"
    tcp_raw="$(pv 'tcp_stun')"
    if [[ -n "${udp_raw}" ]]; then conf_lines+=( "udp_stun = $(toml_array_csv "${udp_raw}")" ); fi
    if [[ -n "${tcp_raw}" ]]; then conf_lines+=( "tcp_stun = $(toml_array_csv "${tcp_raw}")" ); fi
fi

if (( ${#conf_lines[@]} > 0 )); then
    conf_file="/tmp/vnt2_addon_fileconf.toml"
    (
        umask 077
        {
            if [[ -n "${PROFILE_JSON}" ]]; then
                echo "# VNT2 add-on: array options (v2.0.11 FileConfig)"
            else
                echo "# VNT2 add-on: file-only options (v2.0.11 FileConfig)"
            fi
            printf '%s\n' "${conf_lines[@]}"
        } > "${conf_file}"
        chmod 600 "${conf_file}"
    )
    args+=( --conf "${conf_file}" )
    if [[ -n "${PROFILE_JSON}" ]]; then
        bashio::log.info "预设中的数组类配置已写入临时配置文件（权限 600，不含任何凭据）"
    else
        bashio::log.info "STUN 服务器已写入临时配置文件（权限 600，不含任何凭据）"
    fi
fi

# --- 附加参数：仅 cli 模式生效，web 模式不读取、不参与启动（P1-2） ---
# 只按空白分词、不做 shell 解析；拒绝 --conf 与白名单外字符，避免把任意字符串带进 exec。
extra_args="$(pv 'extra_args')"
if [[ "${mode}" != "web" && -n "${extra_args}" ]]; then
    if [[ "${extra_args}" == *--conf* ]] || printf '%s' "${extra_args}" | grep -qE '[^A-Za-z0-9_./:=@+,[:space:]-]'; then
        echo "[ERROR] 附加参数含 --conf 或白名单外的字符，已拒绝。只填原生参数（单行、空格分隔），加载项不做 shell 解析。" >&2
        exit 1
    fi
    read -r -a extra_arr <<< "${extra_args}"
    args+=( "${extra_arr[@]}" )
fi

# 日志不打印组网编号 / 密码 / 订阅链接 / 附加参数内容
if [[ "${mode}" == "web" ]]; then
    bashio::log.info "网卡模式=${device_mode} 附加参数=web 模式不适用"
elif [[ -n "${extra_args}" ]]; then
    bashio::log.info "网卡模式=${device_mode} 参数项=${#args[@]} 附加参数=已设置（内容不打印）"
else
    bashio::log.info "网卡模式=${device_mode} 参数项=${#args[@]} 附加参数=无"
fi
bashio::log.info "启动后请在日志里查看分配到的虚拟 IP，用 http://<虚拟IP>:<HA端口> 访问 HA"

if [[ "${mode}" == "web" ]]; then
    # ---- web 模式（方案 B）----
    # vnt2_web 的监听地址与鉴权只认命令行 --addr / --token，写进 TOML 不生效；
    # 这里把 web_auth / web_* 全部改走命令行，TOML 只写 StartConfig 支持的组网字段。
    # CONFIG_DIR 固定为相对目录 vnt_config：先 cd /data，再把 TOML 生成到
    # /data/vnt_config/，--conf 用相对路径，保证网页「配置管理」读写的就是启动用的那一份。

    # --- web 专属字段（顶层可选，只在 web 分支读取；cli 分支不读，零回归）---
    web_auth="token"
    if bashio::config.has_value 'web_auth'; then
        _wa="$(bashio::config 'web_auth')"
        if [[ -n "${_wa}" ]]; then web_auth="${_wa}"; fi
    fi
    if [[ "${web_auth}" != "token" && "${web_auth}" != "none" ]]; then
        bashio::log.warning "未知 web_auth「${web_auth}」，按 token 启动"
        web_auth="token"
    fi

    web_addr="0.0.0.0"
    if bashio::config.has_value 'web_addr'; then
        _waddr="$(bashio::config 'web_addr')"
        if [[ -n "${_waddr}" ]]; then web_addr="${_waddr}"; fi
    fi

    web_port=19099
    if bashio::config.has_value 'web_port'; then
        _wp="$(bashio::config 'web_port')"
        if [[ "${_wp}" =~ ^[0-9]+$ ]] && (( 10#${_wp} >= 1 && 10#${_wp} <= 65535 )); then
            web_port=$((10#${_wp}))
        elif [[ -n "${_wp}" ]]; then
            bashio::log.warning "web_port「${_wp}」不是 1-65535 的有效端口，回退默认 19099"
        fi
    fi

    web_api_token=""
    if bashio::config.has_value 'web_api_token'; then
        web_api_token="$(bashio::config 'web_api_token')"
    fi

    # 工作目录：vnt2_web 的 CONFIG_DIR 是相对目录 vnt_config，必须落在 /data 下
    cd /data || { echo "[ERROR] 无法进入 /data，web 模式无法生成配置。" >&2; exit 1; }
    mkdir -p vnt_config
    chmod 700 vnt_config

    # --- 多 server 未指定虚拟 IP：上游 StartConfig::validate 要求 ip，启动前明确报错（P1-3）---
    _server_json=""
    if [[ -n "${PROFILE_JSON}" ]]; then
        _server_json="$(printf '%s' "${PROFILE_JSON}" \
            | jq -c '[.server // empty | tostring | split(",")[] | select(length>0)]' 2>/dev/null || true)"
    else
        # bashio::config 对 "- str" 列表的返回可能是 JSON 数组，也可能是换行分隔的
        # 纯文本（与 cli 模式 add_server 的处理一致）。这里按首字符分流后再归一化，
        # 避免把纯文本直接喂给 jq 导致解析失败、server 被静默丢弃。
        _server_raw="$(pv 'server')"
        if [[ "${_server_raw:0:1}" == "[" ]]; then
            _server_json="$(printf '%s' "${_server_raw}" \
                | jq -c 'if type=="array" then [.[] | select(length>0)] else [] end' 2>/dev/null || echo '[]')"
        else
            _server_json="$(printf '%s' "${_server_raw}" \
                | jq -Rsc 'gsub(","; "\n") | split("\n") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length>0))' 2>/dev/null || echo '[]')"
        fi
    fi
    _server_cnt="$(printf '%s' "${_server_json}" | jq -r 'length' 2>/dev/null || echo 0)"
    _vip="$(pv 'virtual_ip')"
    if (( _server_cnt > 1 )) && [[ -z "${_vip}" ]]; then
        echo "[ERROR] 配置了多条 server（${_server_cnt} 条）但未填写「虚拟 IP」；vnt2_web 的 StartConfig 校验会失败。请到配置页补上虚拟 IP 后重启加载项。" >&2
        exit 1
    fi

    # ---- StartConfig TOML 生成器（复用 toml_item / toml_array_csv / toml_array_lines）----
    # 键名按 v2.0.11 StartConfig：token→network_code、virtual_ip→ip、compression→compress；
    # tunnel_addr 为数组；StartConfig 无 ctrl_port / web_*，一律不写（P1-1）。
    web_conf_lines=()

    # 字符串标量
    for spec in \
        'token:network_code' 'subscription:subscription' 'password:password' \
        'cert_mode:cert_mode' 'device_name:device_name' 'device_id:device_id' \
        'virtual_ip:ip' 'tun_name:tun_name' 'outbound_interface:outbound_interface' \
        'event_script:event_script'; do
        _k="${spec%%:*}"; _fk="${spec##*:}"
        _v="$(pv "${_k}")"
        [[ -z "${_v}" ]] && continue
        web_conf_lines+=( "${_fk} = $(toml_item "${_v}")" )
    done

    # 网卡模式：留空默认 tun（与 cli 一致）
    _dm="$(pv 'device_mode')"
    [[ -z "${_dm}" ]] && _dm="tun"
    web_conf_lines+=( "device_mode = $(toml_item "${_dm}")" )

    # 整数标量（StartConfig 无 ctrl_port，故不再写）
    for spec in 'mtu:mtu' 'tunnel_port:tunnel_port'; do
        _k="${spec%%:*}"; _fk="${spec##*:}"
        _v="$(pv "${_k}")"
        [[ -z "${_v}" ]] && continue
        if [[ "${_v}" =~ ^[0-9]+$ ]]; then
            web_conf_lines+=( "${_fk} = ${_v}" )
        fi
    done

    # 布尔标量：只在显式 true 时写
    for spec in \
        'compression:compress' 'rtx:rtx' 'fec:fec' 'no_punch:no_punch' \
        'no_broadcast:no_broadcast' 'allow_ikev2:allow_ikev2' 'allow_wireguard:allow_wireguard' \
        'auto_sync_subnet:auto_sync_subnet' 'no_nat:no_nat' 'allow_mapping:allow_mapping'; do
        _k="${spec%%:*}"; _fk="${spec##*:}"
        _v="$(pv "${_k}")"
        [[ "${_v}" == "true" ]] && web_conf_lines+=( "${_fk} = true" )
    done

    # server 数组（上面已算好 _server_json）
    if [[ -n "${_server_json}" && "${_server_json}" != "[]" ]]; then
        _fil=""
        while IFS= read -r _p; do
            _p="${_p%$'\r'}"
            _p="${_p#"${_p%%[![:space:]]*}"}"
            _p="${_p%"${_p##*[![:space:]]}"}"
            [[ -z "${_p}" ]] && continue
            [[ -n "${_fil}" ]] && _fil+=", "
            _fil+="$(toml_item "${_p}")"
        done < <(printf '%s' "${_server_json}" | jq -r '.[]')
        [[ -n "${_fil}" ]] && web_conf_lines+=( "server = [ ${_fil} ]" )
    fi

    # tunnel_addr：StartConfig 里是数组（CLI 里才是重复 --tunnel-addr）
    _ta="$(pv 'tunnel_addr')"
    if [[ -n "${_ta}" ]]; then
        _ta_arr="$(toml_array_csv "${_ta}")"
        [[ "${_ta_arr}" != "[]" ]] && web_conf_lines+=( "tunnel_addr = ${_ta_arr}" )
    fi

    # 其余数组字段（StartConfig 与 FileConfig 同名的数组；ctrl_port / web_* 不存在，不写）
    for spec in \
        'peer_address:csv' 'turn:lines' 'punch_model:lines' \
        'input:csv' 'output:csv' 'subnet_mapping:lines' 'port_mapping:csv' \
        'udp_stun:csv' 'tcp_stun:csv'; do
        _k="${spec%%:*}"; _kind="${spec##*:}"
        _v="$(pv "${_k}")"
        [[ -z "${_v}" ]] && continue
        if [[ "${_kind}" == "csv" ]]; then
            _arr="$(toml_array_csv "${_v}")"
        else
            _arr="$(toml_array_lines "${_v}")"
        fi
        [[ "${_arr}" == "[]" ]] && continue
        web_conf_lines+=( "${_k} = ${_arr}" )
    done

    # 写 StartConfig：/data/vnt_config/ 下、权限 600；含组网编号/密码，内容不打印、不进日志。
    # 刻意不删除：网页「配置管理」和后续重启都要复用这一份（exec 后 trap 无法清理，收敛到受控目录）。
    web_conf_file="vnt_config/vnt2_addon_startconf.toml"
    (
        umask 077
        {
            echo "# VNT2 add-on web mode: StartConfig TOML (v2.0.11)"
            printf '%s\n' "${web_conf_lines[@]}"
        } > "${web_conf_file}"
        chmod 600 "${web_conf_file}"
    )

    # --- 管理页令牌：token 档自动生成并持久化，none 档不设令牌 ---
    web_args=( --addr "${web_addr}:${web_port}" --conf "${web_conf_file}" )
    _token_file="/data/vnt2_web_token"
    _url_host="${web_addr}"
    if [[ "${web_addr}" == "0.0.0.0" || "${web_addr}" == "::" ]]; then
        _url_host="<HA主机IP>"
    fi

    if [[ "${web_auth}" == "none" ]]; then
        bashio::log.warning "============================================================"
        bashio::log.warning "web_auth=none：管理页没有启用任何鉴权，任何能访问该端口的人都能操作组网！"
        bashio::log.warning "监听 ${web_addr}:${web_port}（host_network，端口直接落在 HA 主机上，没有 ingress 鉴权）。"
        bashio::log.warning "仅在可信网络里使用；生产环境请改回 web_auth=token。"
        bashio::log.warning "============================================================"
        bashio::log.info "运行模式=web：StartConfig 已写入 /data/vnt_config/（权限 600，内容不打印），启动 vnt2_web（无令牌）"
        bashio::log.info "管理页地址：http://${_url_host}:${web_port}/"
    else
        if [[ -z "${web_api_token}" ]]; then
            if [[ -s "${_token_file}" ]]; then
                web_api_token="$(cat "${_token_file}")"
                bashio::log.info "管理页令牌沿用 /data/vnt2_web_token 中已保存的值"
            else
                web_api_token="$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 24)"
                if [[ ${#web_api_token} -lt 16 ]]; then
                    web_api_token="$(date +%s%N)-$$-${RANDOM}${RANDOM}"
                fi
                ( umask 077; printf '%s' "${web_api_token}" > "${_token_file}"; chmod 600 "${_token_file}" )
                bashio::log.info "已自动生成管理页令牌并保存到 /data/vnt2_web_token（权限 600，重启后不变）"
            fi
        fi
        web_args+=( --token "${web_api_token}" )
        bashio::log.info "运行模式=web：StartConfig 已写入 /data/vnt_config/（权限 600，内容不打印），启动 vnt2_web（令牌鉴权）"
        bashio::log.info "管理页完整地址（含令牌，复制即可打开）：http://${_url_host}:${web_port}/?token=${web_api_token}"
    fi
    if [[ "${web_addr}" == "0.0.0.0" || "${web_addr}" == "::" ]]; then
        bashio::log.info "上面地址里的 <HA主机IP> 请换成 HA 主机的实际 IP；0.0.0.0 只表示监听所有网卡。"
    fi

    exec /usr/local/bin/vnt2_web "${web_args[@]}"
else
    bashio::log.info "运行模式=cli：启动 vnt2_cli"
    exec /usr/local/bin/vnt2_cli "${args[@]}"
fi
