#!/bin/bash
# 在魔搭 Notebook 实例的网页 Terminal 里运行，一键开 SSH + cloudflared 隧道。
# 作用：装 openssh-server、把 Muse 的公钥写入 authorized_keys、启动 sshd、
# 再用 cloudflared 把 22 端口暴露成一个 trycloudflare.com 临时地址。
# 注意：实例单次最多 10 小时、闲置 1 小时自动关；密钥和 cloudflared 放在
# /mnt/workspace/（唯一持久目录），重启后重跑本脚本即可恢复。
set -e

echo "[1/4] 安装 openssh-server..."
apt-get update -qq && apt-get install -y -qq openssh-server >/dev/null 2>&1

echo "[2/4] 写入 Muse 的 SSH 公钥并启动 sshd..."
mkdir -p /root/.ssh /mnt/workspace/ssh /run/sshd
PUBKEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIwwcLPBbjBYr1xnym+1iCft+Nn/TAzeRqn9hGtCDFbv hatch"
echo "$PUBKEY" > /mnt/workspace/ssh/authorized_keys
cp /mnt/workspace/ssh/authorized_keys /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys
/usr/sbin/sshd || true

echo "[3/4] 准备 cloudflared..."
mkdir -p /mnt/workspace/bin
if [ ! -x /mnt/workspace/bin/cloudflared ]; then
  wget -q https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 -O /mnt/workspace/bin/cloudflared
  chmod +x /mnt/workspace/bin/cloudflared
fi

echo "[4/4] 启动隧道..."
pkill -f "cloudflared tunnel" || true
nohup /mnt/workspace/bin/cloudflared tunnel --url tcp://localhost:22 > /mnt/workspace/cloudflared.log 2>&1 &
sleep 10
HOST=$(grep -o "https://[a-z0-9.-]*\.trycloudflare\.com" /mnt/workspace/cloudflared.log | head -1 || true)
if [ -n "$HOST" ]; then
  echo "=== 成功！把下面这一行发给 Muse ==="
  echo "$HOST"
else
  echo "隧道还在启动，稍等 10 秒再跑：grep -o 'https://[a-z0-9.-]*\.trycloudflare\.com' /mnt/workspace/cloudflared.log | head -1"
fi
