FROM debian:bookworm-slim

# A container made from the image carries it. A node loads the image from an archive, by its
# id, so this is what tells a gateway from an app there (Spark does).
LABEL kinesis.network/image=gateway-container

# wireguard-tools, not wireguard: that one needs a package with the kernel module, and apt
# takes a whole kernel for it. The module is the node's own.
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
      wireguard-tools kmod procps haproxy openssh-server \
      iproute2 iptables tcpdump iputils-ping curl \
  && apt-get clean && rm -rf /var/lib/apt/lists/* \
  && mv /etc/haproxy/haproxy.cfg /etc/haproxy/haproxy.cfg.backup \
  && mkdir /run/sshd

ENV IFACE_NAME=wg0

# "*" is no password at all. Without it useradd locks the account ("!"), and
# sshd refuses a locked account even with the right key.
RUN useradd -m -s /usr/sbin/nologin -p '*' ssh-agent

COPY sshd_config /etc/ssh/sshd_config
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

CMD ["/entrypoint.sh"]
