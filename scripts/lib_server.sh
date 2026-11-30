#!/usr/bin/env bash
# Source in a wrapper that owns one foreground server launcher.
server_start() {
  local log_file=$1
  shift
  setsid "$@" > "$log_file" 2>&1 < /dev/null &
  server_top=$!
  trap server_stop EXIT
  trap 'exit 143' TERM
  trap 'exit 130' INT
  trap 'exit 129' HUP
}

server_descendants() {
  local child
  for child in $(pgrep -P "$1"); do
    printf '%s\n' "$child"
    server_descendants "$child"
  done
}

server_pids() {
  local pid
  for pid in "$server_top" $(server_descendants "$server_top"); do
    if [[ -z ${server_comm:-} || $(cat "/proc/$pid/comm" 2>/dev/null) == "$server_comm" ]]; then
      printf '%s\n' "$pid"
    fi
  done
}

server_listening() {
  local port_hex pid fd target listeners
  printf -v port_hex '%04X' "$1"
  listeners=$(awk -v port="$port_hex" '
    $4 == "0A" && ($2 == "0100007F:" port || $2 == "00000000:" port) {
      print "socket:[" $10 "]"
    }' /proc/net/tcp) || return 1
  [[ -n $listeners ]] || return 1
  for pid in $(server_pids); do
    for fd in /proc/"$pid"/fd/*; do
      target=$(readlink "$fd" 2>/dev/null) || continue
      [[ $target == socket:* && $'\n'$listeners$'\n' == *$'\n'"$target"$'\n'* ]] && return 0
    done
  done
  return 1
}

server_healthy() {
  local port=$1 endpoint=${2:-/health}
  server_listening "$port" &&
    curl -sf --max-time 5 "http://127.0.0.1:$port$endpoint" > /dev/null
}

server_wait() {
  local timeout=$1 interval=$2 deadline
  shift 2
  deadline=$((SECONDS + timeout))
  while kill -0 "$server_top" 2>/dev/null; do
    "$@" && return 0
    (( SECONDS < deadline )) || break
    sleep "$interval"
  done
  return 1
}

server_tree_alive() {
  local pid state
  for pid in "$@"; do
    state=$(ps -o stat= -p "$pid" 2>/dev/null) || continue
    [[ $state != Z* ]] && return 0
  done
  return 1
}

server_stop() {
  local -a tree servers
  local pid deadline
  trap - EXIT
  mapfile -t tree < <(printf '%s\n' "$server_top"; server_descendants "$server_top")
  mapfile -t servers < <(server_pids)
  if [[ -n ${server_comm:-} && ${#servers[@]} -gt 0 ]]; then
    kill -INT "${servers[@]}" 2>/dev/null || true
    deadline=$((SECONDS + 60))
    while server_tree_alive "${tree[@]}" && (( SECONDS < deadline )); do sleep 1; done
  fi
  if server_tree_alive "${tree[@]}" || kill -0 -- "-$server_top" 2>/dev/null; then
    # Signal the isolated launcher group as well as descendants in their own groups.
    mapfile -t tree < <(printf '%s\n' "${tree[@]}"; server_descendants "$server_top")
    kill -TERM -- "-$server_top" 2>/dev/null || true
    for pid in "${tree[@]}"; do kill -TERM "$pid" 2>/dev/null || true; done
    deadline=$((SECONDS + 30))
    while server_tree_alive "${tree[@]}" && (( SECONDS < deadline )); do sleep 1; done
    if server_tree_alive "${tree[@]}"; then
      echo "server launcher tree still running after TERM (pid $server_top)" >&2
      kill -KILL -- "-$server_top" 2>/dev/null || true
      for pid in "${tree[@]}"; do kill -KILL "$pid" 2>/dev/null || true; done
    fi
  fi
  wait "$server_top" 2>/dev/null || true
}
