#!/bin/zsh
# “两台机器”近似测试：本机开两个独立 Godot 进程（房主 + 加入），真实时间、真实 UDP / ENet，
# 对战 N 秒（默认 20）后比对双方最终帧的状态校验值。用法：DNF-Fight/tests/netplay_duo.sh [秒数] [端口]
set -e
cd "${0:A:h}/.."
SECS=${1:-20}
PORT=${2:-47991}
H=$(mktemp); G=$(mktemp)
godot --headless --path . -s res://tests/netplay_duo.gd -- host $PORT $SECS > "$H" 2>&1 &
HP=$!
sleep 1
godot --headless --path . -s res://tests/netplay_duo.gd -- join 127.0.0.1 $PORT $SECS > "$G" 2>&1 &
GP=$!
wait $HP $GP || true
grep -h "DUO" "$H" "$G"
HH=$(grep -o "frame=[0-9]* hash=[0-9]*" "$H" || true)
GH=$(grep -o "frame=[0-9]* hash=[0-9]*" "$G" || true)
rm -f "$H" "$G"
if [[ -n "$HH" && "$HH" == "$GH" ]]; then
  echo "NETPLAY DUO OK（$HH）"
else
  echo "NETPLAY DUO FAIL（房主 $HH / 加入方 $GH）"
  exit 1
fi
