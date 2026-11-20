#!/bin/zsh
# 目录首次创建时是空的，避免 zsh 对空 glob 报 "no matches found"
setopt NULL_GLOB

# 启动 dev 服务：ai-store-api / serverless / uniapp / storehub-web / store-app-center(Java)
# 用法：./start-dev.sh            → 全部启动
#       ./start-dev.sh uni sl     → 只启动 uniapp + serverless（可任意组合）
# 启动后会自动监听各服务日志，解析 ready 信号与端口，全部就绪后打印
# 服务地址表 + 持久化到 .dev-addresses.json

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_DIR="$ROOT_DIR/.dev-logs"
ADDR_FILE="$ROOT_DIR/.dev-addresses.json"
STATE_DIR="$ROOT_DIR/.dev-state"

pids=()
watcher_pid=""

cleanup() {
  echo
  echo "🛑 正在关闭所有 dev 进程..."
  if [ -n "$watcher_pid" ] && kill -0 "$watcher_pid" 2>/dev/null; then
    kill "$watcher_pid" 2>/dev/null || true
  fi
  for pid in "${pids[@]}"; do
    if kill -0 "$pid" 2>/dev/null; then
      kill "$pid" 2>/dev/null || true
    fi
  done
  for pid in "${pids[@]}"; do
    wait "$pid" 2>/dev/null
  done
  rm -rf "$STATE_DIR"
  # 退出后不要把上一次的 ready=true 留在地址文件里，否则下次排查会被误导
  echo '{}' > "$ADDR_FILE"
  echo "✅ 所有进程已关闭"
  exit 0
}
trap cleanup INT TERM

# 获取本机 LAN IP（用于拼 network URL）
# macOS: ipconfig getifaddr en0；Linux: hostname -I
LAN_IP=""
get_lan_ip() {
  if command -v ipconfig >/dev/null 2>&1; then
    ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null
  else
    hostname -I 2>/dev/null | awk '{print $1}'
  fi
}

# 用法：./start-dev.sh [ai] [sl] [uni] [web] [java]
#   不传参数 = 全部启动；传参 = 只启动指定的服务（可多个，顺序随意）
#   ai=ai-store-api  sl=serverless  uni=uniapp H5  web=storehub-web  java=store-app-center
typeset -A SERVICE_DEFS
SERVICE_DEFS=(
  # 服务元数据：name|logfile|default_port|ready_regex|port_re
  # port_re 既要能匹配 Local 行也要能匹配 Network 行（vite 两种都会打）
  ai   "ai-store-api|ai-store.log|3000|successfully started|:3000"
  # ready 信号按各服务真实日志校准（2026-11-19 核对）：
  #   serverless 打印的是「服务启动成功：http://localhost:3001」，不是 "listening on port"
  #   uniapp 打印的是小写「vite v5.2.8 ... ready in 5800ms」，大写 VITE.* 匹配不到
  sl   "serverless|sl.log|3001|服务启动成功|3001"
  uni  "uniapp|uniapp.log|5173|ready in [0-9]+|Local:.*:([0-9]+)|Network:.*://([^/]+):([0-9]+)"
  web  "storehub-web|web.log|5174|VITE.*ready in|Local:.*:([0-9]+)|Network:.*://([^/]+):([0-9]+)"
  # Java：首次启动要 Maven 编译，ready 信号是 Spring Boot 的 "Started StoreApplication in X seconds"
  # 注意：ready_re 里不能出现 `|`，它和这里的字段分隔符冲突
  java "store-app-center|java.log|8080|Started StoreApplication in|:8080"
)

ALL_KEYS=(ai sl uni web java)
selected=()
if [ $# -eq 0 ]; then
  selected=("${ALL_KEYS[@]}")
else
  for arg in "$@"; do
    if [ -n "${SERVICE_DEFS[$arg]}" ]; then
      selected+=("$arg")
    else
      echo "❌ 未知服务：$arg"
      echo "   可用入参：ai sl uni web java（可组合，例如 ./start-dev.sh uni sl）"
      exit 1
    fi
  done
  # 去重（./start-dev.sh uni uni）
  selected=("${(@u)selected}")
fi

SERVICES=()
for key in "${selected[@]}"; do
  SERVICES+=("${SERVICE_DEFS[$key]}")
done

# 参数校验通过后再清理上次的日志/状态，避免输错参数把正在跑的 dev 日志清掉
mkdir -p "$LOG_DIR" "$STATE_DIR"
rm -f "$LOG_DIR"/*.log "$STATE_DIR"/*
echo '{}' > "$ADDR_FILE"

# 初始化 state 文件
for svc in "${SERVICES[@]}"; do
  IFS='|' read -r name _ def_port _ _ _ <<< "$svc"
  LAN_IP="$(get_lan_ip)"
  cat > "$STATE_DIR/$name" <<EOF
name=$name
port=$def_port
local_url=http://localhost:$def_port
network_url=http://$LAN_IP:$def_port
ready=false
EOF
done

write_addr_file() {
  local first=true
  LAN_IP="$(get_lan_ip)"
  {
    printf '{"updatedAt":"%s","lanIp":"%s","services":{' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$LAN_IP"
    for svc in "${SERVICES[@]}"; do
      IFS='|' read -r name _ _ _ _ _ <<< "$svc"
      source "$STATE_DIR/$name"
      local ready_lc="$ready"
      if [ "$first" = true ]; then
        first=false
      else
        printf ','
      fi
      printf '"%s":{"localUrl":"http://localhost:%s","networkUrl":"%s","port":%s,"ready":%s}' \
        "$name" "$port" "$network_url" "$port" "$ready_lc"
    done
    printf '}}'
  } > "$ADDR_FILE"
}

print_summary() {
  # $1 = true 表示等到了全部就绪；false 表示超时打印的当时状态
  local all_ready="${1:-false}"
  local lan_ip
  lan_ip="$(get_lan_ip)"
  echo
  echo "────────────────────────────────────────────"
  if [ "$all_ready" = "true" ]; then
    echo "✅ 全部服务就绪（LAN IP: $lan_ip）"
  else
    echo "⚠️  等待超时，以下是当前状态（LAN IP: $lan_ip）"
  fi
  echo "┌──────────────────┬─────────┬───────────────────────────┬─────────────────────────────┐"
  echo "│ Service          │ Status  │ Local                     │ Network                     │"
  echo "├──────────────────┼─────────┼───────────────────────────┼─────────────────────────────┤"
  for svc in "${SERVICES[@]}"; do
    IFS='|' read -r name _ _ _ _ _ <<< "$svc"
    source "$STATE_DIR/$name"
    local st="pending"
    [ "$ready" = "true" ] && st="ready"
    printf "│ %-16s │ %-7s │ %-25s │ %-27s │\n" "$name" "$st" "http://localhost:$port" "$network_url"
  done
  echo "└──────────────────┴─────────┴───────────────────────────┴─────────────────────────────┘"
  echo "📋 地址文件：$ADDR_FILE"
  echo "   读取方式：cat $ADDR_FILE | jq .services.uniapp.networkUrl"
  echo "────────────────────────────────────────────"
}

run_with_prefix() {
  local name="$1"
  local color="$2"
  local dir="$3"
  local logfile="$4"
  shift 4
  local cmd=("$@")

  (
    cd "$dir" || exit 1
    exec "${cmd[@]}"
  ) 2>&1 | tee -a "$LOG_DIR/$logfile" | while IFS= read -r line; do
    printf "%b[%s]%b %s\n" "$color" "$name" '\033[0m' "$line"
  done &
  pids+=("$!")
}

# Watcher: 周期性扫描日志，更新 state
# 注意：必须用 function 而不是 ( ... ) & 子 shell，
#       zsh 在子 shell 中用 `local VAR; VAR=value` 会把赋值打到 stdout
watcher() {
  local TIMEOUT=120   # Java 首次启动要编译，给它留足时间
  local START
  START=$(date +%s)
  local printed_summary=false
  local timed_out=false
  local lan_ip="$(get_lan_ip)"

  while true; do
    local all_ready=true
    for svc in "${SERVICES[@]}"; do
      # zsh 数组切分（避免 background 函数中 `IFS='|' read ... <<<` 触发赋值打印 bug）
      local parts=("${(@s:|:)svc}")
      local name=$parts[1]
      local log=$parts[2]
      local def_port=$parts[3]
      local ready_re=$parts[4]
      local port_re=$parts[5]
      source "$STATE_DIR/$name"

      if [ "$ready" != "true" ] && [ -f "$LOG_DIR/$log" ]; then
        if grep -Eq "$ready_re" "$LOG_DIR/$log" 2>/dev/null; then
          # 提取纯数字端口（先按 port_re 匹配整段，再抓末尾数字）
          # 注意：必须用 `local VAR=$(...)` 合并写法，避免 zsh 在 background 函数 + 循环中
          #       将 `local VAR; VAR=value` 的赋值打到 stdout
          local extracted=$(grep -Eo "$port_re" "$LOG_DIR/$log" 2>/dev/null | tail -1 | grep -oE '[0-9]+$' | head -1)
          if [ -n "$extracted" ]; then
            port="$extracted"
          fi
          # vite 日志里同时有 Local 和 Network 两行，重新生成更精准的 URL
          local net_url=$(grep -Eo 'Network:[[:space:]]+http://[^[:space:]]+' "$LOG_DIR/$log" 2>/dev/null | tail -1 | sed 's/^Network:[[:space:]]*//' | sed 's:/*$::')
          if [ -n "$net_url" ]; then
            network_url="$net_url"
          else
            network_url="http://$lan_ip:$port"
          fi
          local local_url="http://localhost:$port"
          ready="true"
          cat > "$STATE_DIR/$name" <<EOF
name=$name
port=$port
local_url=$local_url
network_url=$network_url
ready=$ready
EOF
          echo "  ✓ $name ready ($local_url / $network_url)"
        fi
      fi

      if [ "$ready" != "true" ]; then
        all_ready=false
      fi
    done

    if [ "$all_ready" = "true" ]; then
      write_addr_file
      if [ "$printed_summary" = "false" ]; then
        print_summary true
        printed_summary=true
      elif [ "$timed_out" = "true" ]; then
        # 超时后才补齐的服务：地址文件已经更新，这里只补一句提示（且只补一次）
        timed_out=false
        echo "✅ 全部服务就绪（地址已更新：$ADDR_FILE）"
      fi
      # watcher 继续运行保持 addr 文件最新；只打印一次
    fi

    local NOW=$(date +%s)
    local ELAPSED=$((NOW - START))
    if [ "$ELAPSED" -gt "$TIMEOUT" ] && [ "$printed_summary" = "false" ]; then
      echo
      write_addr_file
      print_summary false
      printed_summary=true
      timed_out=true
    fi

    sleep 1
  done
}
watcher &
watcher_pid=$!

# 启动横幅
CYAN='\033[36m'
GREEN='\033[32m'
YELLOW='\033[33m'
MAGENTA='\033[35m'
BLUE='\033[34m'
BOLD='\033[1m'
RESET='\033[0m'

echo "${BOLD}🚀 StoreHub Dev Environment 启动中...${RESET}"
for key in "${selected[@]}"; do
  case "$key" in
    ai)   echo "   📦 ai-store-api :3000  → ${MAGENTA}ai-store${RESET}  npm run start:debug" ;;
    sl)   echo "   📦 serverless   :3001  → ${YELLOW}sl${RESET}        npm run debug" ;;
    uni)  echo "   📦 uniapp H5    :5173? → ${CYAN}uniapp${RESET}     yarn dev:h5:dev" ;;
    web)  echo "   📦 storehub-web :5174? → ${GREEN}web${RESET}        yarn dev" ;;
    java) echo "   📦 store-app-center :8080 → ${BLUE}java${RESET}     ./mvnw -s ./settings.xml spring-boot:run（首次要编译）" ;;
  esac
done
echo
echo "   按 Ctrl+C 一次性关闭所有进程"
echo "   全部 ready 后会自动打印地址表 + 写 .dev-addresses.json"
echo "────────────────────────────────────────────"

start_service() {
  local key="$1"
  case "$key" in
    ai)   run_with_prefix "ai-store" "$MAGENTA" "$ROOT_DIR/ai-store-api"      "ai-store.log" npm run start:debug ;;
    sl)   run_with_prefix "sl"       "$YELLOW"  "$ROOT_DIR/storehub-servless" "sl.log"       npm run debug ;;
    uni)  run_with_prefix "uniapp"   "$CYAN"    "$ROOT_DIR/storehub-uniapp"   "uniapp.log"   yarn dev:h5:dev ;;
    web)  run_with_prefix "web"      "$GREEN"   "$ROOT_DIR/storehub-web"      "web.log"      yarn dev ;;
    java) run_with_prefix "java"     "$BLUE"    "$ROOT_DIR/store-app-center"  "java.log"     ./mvnw -s ./settings.xml spring-boot:run ;;
  esac
}

for key in "${selected[@]}"; do
  start_service "$key"
done

if [ ${#selected[@]} -eq ${#ALL_KEYS[@]} ]; then
  echo "⏳ 等待各服务 ready（最多 120s；Java 首次启动要编译，会慢一些）..."
else
  echo "⏳ 等待所选服务 ready（最多 120s）..."
fi

for pid in "${pids[@]}"; do
  wait "$pid"
done
