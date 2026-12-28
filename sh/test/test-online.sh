#!/bin/sh
# 用相互矛盾的结果验证优先级，避免代理干扰外网探测时重复登录。
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
CSU_TESTING=1
CONFIG_FILE=/dev/null

curl() {
    case "$*" in
        *'https://portal.csu.edu.cn:802/eportal/portal/online_list'*)
            case " $* " in
                *' -k '*|*' --insecure '*|*user_password*) return 1 ;;
                *' --noproxy * --resolve portal.csu.edu.cn:802:10.1.1.1 '*) ;;
                *) return 1 ;;
            esac
            printf '%s' "$portal"
            return "$curl_status" ;;
        *captive.apple.com*) printf '%s' "$apple" ;;
        *) return 1 ;;
    esac
}

check() {
    label=$1 portal=$2 apple=$3 expected=$4 curl_status=${5:-0}
    if is_online; then actual=up; else actual=down; fi
    if [ "$actual" != "$expected" ]; then
        printf 'FAIL: %s expected %s, got %s\n' "$label" "$expected" "$actual"
        exit 1
    fi
    printf 'PASS: %s\n' "$label"
}

for target in common openwrt; do
    echo "sh/$target"
    . "$root/sh/$target/csu-net-auth.sh"
    check '代理阻止外网探测，本机仍在线' 'jsonpReturn({"result":1,"list":[{"is_owner_ip":"1"}],"total":1});' '' up
    check '多台设备中包含本机' '{"result":"1", "list":[{"is_owner_ip":"0"},
        {"is_owner_ip": 1}]}' '' up
    check '只有其他设备在线' '{"result":1,"list":[{"is_owner_ip":0}]}' Success down
    check '在线列表为空' '{"result":1,"list":[],"total":0}' Success down
    check '未知响应回退外网探测' '<html>unavailable</html>' Success up
    check '忽略列表外的标记' '{"result":1,"is_owner_ip":1}' '' down
    check '缺少设备归属信息' '{"result":1,"list":[{}]}' Success up
    check '不匹配相似数值' '{"result":1,"list":[{"is_owner_ip":10}]}' '' down
    check '接口报错时忽略列表' '{"result":0,"list":[{"is_owner_ip":1}]}' '' down
    check '超时丢弃不完整响应' '{"result":1,"list":[{"is_owner_ip":0}]}' Success up 28
    check '两种探测均失败' '' '' down 28
done
