#!/usr/bin/env bash
# IPsec QoS V7：nft 打标记 + tc(HTB) 整形
# ICMP、UDP/53 不打标记，因此不限速
# 按客户端内层 IP 匹配；上行和下行各自限速
# 适用：单网卡服务器，strongSwan 策略模式（流量经 forward 链转发）

CONF="/etc/ipsec-qos-v7.conf"   # single|IP|Mbps  group|组名|Mbps  gip|组名|IP
TABLE="ipsec_qos"
WAN_IF=$(ip route show default | awk '{print $5; exit}')
touch "$CONF"

new_class() {   # $1=编号 $2=Mbps
    local id
    id=$(printf '%x' "$1")
    tc class add dev "$WAN_IF" parent 1: classid "1:$id" htb rate "${2}mbit" ceil "${2}mbit" quantum 60000
    tc qdisc add dev "$WAN_IF" parent "1:$id" fq_codel
    tc filter add dev "$WAN_IF" parent 1: protocol ip prio 1 handle "$1" fw flowid "1:$id"
}

mark_ip() {     # $1=IP $2=上行标记 $3=下行标记
    nft add rule ip $TABLE forward ip saddr "$1" meta mark set "$2"
    nft add rule ip $TABLE forward ip daddr "$1" meta mark set "$3"
}

enable_autostart() {   # 写入开机任务，重复执行只保留一行
    local self line
    self=$(readlink -f "$0")
    [[ -f $self ]] || { echo "警告：找不到脚本文件，未设置开机启动"; return 1; }
    command -v crontab >/dev/null || { echo "警告：没有 crontab，未设置开机启动（apt install cron）"; return 1; }
    line="@reboot sleep 15 && bash '$self' --apply >/var/log/ipsec_qos.log 2>&1"
    { crontab -l 2>/dev/null | grep -vF -e "$(basename "$self")"; echo "$line"; } | crontab - &&
        echo "开机自动恢复已设置"
}

apply() {
    # 清理旧规则（包括 V6 的 ingress / ifb0）
    tc qdisc del dev "$WAN_IF" root 2>/dev/null
    tc qdisc del dev "$WAN_IF" ingress 2>/dev/null
    ip link del ifb0 2>/dev/null
    nft delete table ip $TABLE 2>/dev/null

    nft add table ip $TABLE
    nft add chain ip $TABLE forward '{ type filter hook forward priority -150; policy accept; }'
    nft add rule ip $TABLE forward ip protocol icmp return
    nft add rule ip $TABLE forward udp dport 53 return
    nft add rule ip $TABLE forward udp sport 53 return

    tc qdisc add dev "$WAN_IF" root handle 1: htb default 1
    tc class add dev "$WAN_IF" parent 1: classid 1:1 htb rate 10000mbit quantum 60000

    local n=16 type a b t g ip
    while IFS='|' read -r type a b; do
        case "$type" in
            single)
                new_class $n "$b"; new_class $((n+1)) "$b"
                mark_ip "$a" $n $((n+1))
                n=$((n+2)) ;;
            group)
                new_class $n "$b"; new_class $((n+1)) "$b"
                while IFS='|' read -r t g ip; do
                    [[ $t == gip && $g == "$a" ]] && mark_ip "$ip" $n $((n+1))
                done < "$CONF"
                n=$((n+2)) ;;
        esac
    done < "$CONF"
    echo "规则已应用（网卡 $WAN_IF）"
    enable_autostart
}

del_line() {    # 删除与 $1 前缀完全匹配的行
    awk -v p="$1" 'index($0, p) != 1' "$CONF" > "$CONF.tmp" && mv "$CONF.tmp" "$CONF"
}

valid_rate() { [[ $1 =~ ^[1-9][0-9]*$ ]] || { echo "带宽请输入正整数"; return 1; }; }

pick_ip() {
    local list i n
    mapfile -t list < <(ipsec statusall 2>/dev/null | grep '===' | grep -oE '([0-9]+\.){3}[0-9]+/32' | cut -d/ -f1 | sort -u)
    for i in "${!list[@]}"; do echo "$((i+1))) ${list[$i]}"; done
    read -rp "输入序号，或直接输入内层 IP：" n
    if [[ $n =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#list[@]} )); then
        IP=${list[$((n-1))]}
    elif [[ $n =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
        IP=$n
    else
        echo "无效输入"; return 1
    fi
}

pick_line() {   # $1=类型，结果放在 A、B
    local list n i
    mapfile -t list < <(grep "^$1|" "$CONF")
    (( ${#list[@]} )) || { echo "没有记录"; return 1; }
    for i in "${!list[@]}"; do echo "$((i+1))) ${list[$i]#*|}"; done
    read -rp "选择序号：" n
    [[ $n =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#list[@]} )) || { echo "无效选择"; return 1; }
    IFS='|' read -r _ A B <<< "${list[$((n-1))]}"
}

set_single() {  # $1=IP $2=Mbps
    del_line "single|$1|"
    # 独立限速的 IP 从共享组移除
    awk -F'|' -v ip="$1" '!($1=="gip" && $3==ip)' "$CONF" > "$CONF.tmp" && mv "$CONF.tmp" "$CONF"
    echo "single|$1|$2" >> "$CONF"
}

add_members() {  # $1=组名，支持 1,2 多选
    local list sel item ip picked=()
    mapfile -t list < <(ipsec statusall 2>/dev/null | grep '===' | grep -oE '([0-9]+\.){3}[0-9]+/32' | cut -d/ -f1 | sort -u)
    for item in "${!list[@]}"; do echo "$((item+1))) ${list[$item]}"; done
    read -rp "输入序号或内层 IP，多个用逗号分隔：" sel
    sel=${sel//，/,}    # 兼容中文逗号
    for item in ${sel//,/ }; do
        if [[ $item =~ ^[0-9]+$ ]] && (( item >= 1 && item <= ${#list[@]} )); then
            picked+=("${list[$((item-1))]}")
        elif [[ $item =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
            picked+=("$item")
        else
            echo "无效输入：$item"; return 1
        fi
    done
    (( ${#picked[@]} )) || { echo "没有选择 IP"; return 1; }
    for ip in "${picked[@]}"; do
        del_line "single|$ip|"
        awk -F'|' -v ip="$ip" '!($1=="gip" && $3==ip)' "$CONF" > "$CONF.tmp" && mv "$CONF.tmp" "$CONF"
        echo "gip|$1|$ip" >> "$CONF"
        echo "已添加 $ip 到 $1"
    done
    apply
}

show_status() {
    local sep="────────────────────────────────────────────"
    local stats n=16 type a b t g ip found
    stats=$(tc -s class show dev "$WAN_IF")

    traffic() {     # $1=方向名称 $2=编号
        local id bytes drop
        id="1:$(printf '%x' "$2")"
        read -r bytes drop < <(awk -v id="$id" '
            $1=="class" {cur=$3}
            $1=="Sent" && cur==id {print $2, $7+0; exit}' <<< "$stats")
        if [[ -n $bytes ]]; then
            echo "  $1：$(numfmt --to=iec --suffix=B "$bytes")，丢包 $drop"
        else
            echo "  $1：规则未生效（请选 9 重新应用）"
        fi
    }

    # 按配置文件顺序编号，与 apply 保持一致
    while IFS='|' read -r type a b; do
        case "$type" in
            single) echo "$sep"; echo "【独立限速】$a    上下行各 ${b} Mbps" ;;
            group)
                echo "$sep"; echo "【共享组】$a    上下行各 ${b} Mbps（组内共享）"
                found=0
                while IFS='|' read -r t g ip; do
                    [[ $t == gip && $g == "$a" ]] && { echo "  成员：$ip"; found=1; }
                done < "$CONF"
                (( found )) || echo "  成员：（无）" ;;
            *) continue ;;
        esac
        traffic "上行" $n
        traffic "下行" $((n+1))
        n=$((n+2))
    done < "$CONF"

    if (( n == 16 )); then echo "还没有任何限速规则"; else echo "$sep"; fi
}

menu() {
    local c r g
    while true; do
        echo
        echo "===== IPsec QoS V7 ====="
        echo "1) 添加独立限速     2) 删除独立限速     3) 修改独立限速"
        echo "4) 添加共享组       5) 添加IP到共享组   6) 删除共享组IP"
        echo "7) 修改共享组带宽   8) 查看状态         9) 重新应用规则"
        echo "0) 退出"
        read -rp "选择：" c || exit 0
        case $c in
            1) pick_ip && read -rp "Mbps：" r && valid_rate "$r" && { set_single "$IP" "$r"; apply; } ;;
            2) pick_line single && { del_line "single|$A|"; apply; } ;;
            3) pick_line single && read -rp "新 Mbps：" r && valid_rate "$r" && { set_single "$A" "$r"; apply; } ;;
            4) read -rp "组名：" g && [[ -n $g && $g != *"|"* ]] && read -rp "Mbps：" r && valid_rate "$r" &&
                   { del_line "group|$g|"; echo "group|$g|$r" >> "$CONF"; apply; } ;;
            5) pick_line group && add_members "$A" ;;
            6) pick_line gip && { del_line "gip|$A|$B"; apply; } ;;
            7) pick_line group && read -rp "新 Mbps：" r && valid_rate "$r" &&
                   { del_line "group|$A|"; echo "group|$A|$r" >> "$CONF"; apply; } ;;
            8) show_status ;;
            9) apply ;;
            0) exit 0 ;;
        esac
    done
}

[[ $EUID -eq 0 ]] || { echo "请使用 root 运行"; exit 1; }
[[ -n $WAN_IF ]] || { echo "找不到默认网卡"; exit 1; }
if [[ $1 == --apply ]]; then apply; else menu; fi
