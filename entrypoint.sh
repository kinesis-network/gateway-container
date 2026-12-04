#!/bin/bash
set -e

if [ -f /etc/haproxy/haproxy.cfg ]; then
  echo "[*] Starting HAProxy"
  haproxy -f /etc/haproxy/haproxy.cfg &
fi

if [ -f /etc/wireguard/${IFACE_NAME}.conf ]; then
  if lsmod | grep -q iptable_nat; then
    echo "[*] Enabling iptables-legacy as default"
    update-alternatives --set iptables /usr/sbin/iptables-legacy
  fi
  # dynamo starts the container, then swaps its network and runs
  # `wg-quick down; wg-quick up` itself. While the network is swapped there
  # is no default route, and a PostUp that reads it fails, so `wg-quick up`
  # here can fail through no fault of the config. That must not stop the
  # container (set -e), which would also kill dynamo's own restart: wait for
  # a default route, retry, and stop once the interface exists, whoever
  # brought it up.
  echo "[*] Starting WireGuard (${IFACE_NAME})"
  tries=0
  until ip link show "${IFACE_NAME}" > /dev/null 2>&1; do
    if [ -n "$(ip route show default)" ] &&
      wg-quick up /etc/wireguard/${IFACE_NAME}.conf; then
      break
    fi
    tries=$((tries + 1))
    if [ "$tries" -ge 30 ]; then
      echo "[!] WireGuard (${IFACE_NAME}) is not up after ${tries} tries; going on"
      break
    fi
    sleep 1
  done
fi

# A per-gateway password, when the deployer passes one; the image's default otherwise.
# A bad value keeps the default rather than stopping the gateway (set -e).
if [ -n "${SSH_PASSWORD:-}" ]; then
  case "$SSH_PASSWORD" in
    *$'\n'*) echo "[!] SSH_PASSWORD holds a newline; keeping the default" ;;
    *) printf 'ssh-agent:%s\n' "$SSH_PASSWORD" | chpasswd || echo "[!] chpasswd failed; keeping the default" ;;
  esac
fi

/usr/sbin/sshd -D
