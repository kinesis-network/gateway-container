# Kinesis Node Gatway Container Image Sources

## How to launch a gateway container

Copy `wg0.conf.example` to `wg0.conf` and fill in the keys and peer endpoint. `wg0.conf`
holds a private key, so it is git-ignored; never commit it.

```
# Create a new docker bridge
docker network create \
  --driver=bridge \
  --subnet=192.168.10.0/24 \
  --gateway=192.168.10.1 \
  br-wg0

# Take the image of a release (amd64 or arm64) and give it a name
curl -L https://github.com/kinesis-network/gateway-container/releases/download/vX.Y.Z/gateway-container-amd64.tar.gz \
  | docker load   # prints "Loaded image ID: sha256:..."
docker tag sha256:... gateway-container

# Launch a gateway container on 192.168.10.2
docker run -d \
  --name gateway-wg0 \
  --cap-add=NET_ADMIN \
  --device /dev/net/tun \
  --sysctl net.ipv4.ip_forward=1 \
  --network=br-wg0 \
  -e IFACE_NAME=wg0 \
  -v ${PWD}/wg0.conf:/etc/wireguard/wg0.conf:ro \
  -p 51820:51820/udp \
  --ip 192.168.10.2 \
  gateway-container

# To use this network, point 192.168.10.2 as the default gateway.
```

## SSH

sshd runs on port 22 and takes remote port forwards only, for the user `ssh-agent`.
Pass the public key to let in as an environment variable:

```
-e SSH_AUTHORIZED_KEY="$(cat id_ed25519.pub)"
```

Without it nobody can log in. This needs version 0.1.2 or later.

## How to build an image

```
docker build -t gateway-container .

docker run -d \
  --name home-gateway \
  --cap-add=NET_ADMIN \
  --device /dev/net/tun \
  --sysctl net.ipv4.ip_forward=1 \
  -v ${PWD}/haproxy.cfg:/etc/haproxy/haproxy.cfg:ro \
  -v ${PWD}/wg0.conf:/etc/wireguard/wg0.conf:ro \
  gateway-container
```

## Releases

The GitHub release is the only place the image is published. Push a tag `vX.Y.Z`: the
workflow builds the image for each CPU type, checks it and makes the release with

- `gateway-container-amd64.tar.gz` and `gateway-container-arm64.tar.gz`, what `docker load`
  reads;
- each archive's `.checksum`, which a node reads to verify the download and to skip it when
  it still has the image.

runtime-manager's parameter `GatewayContainerSource` says which version the nodes run, with
`{arch}` where the CPU type goes:

```
https://github.com/kinesis-network/gateway-container/releases/download/vX.Y.Z/gateway-container-{arch}.tar.gz
```

A new value restarts every gateway once. Versions up to 0.1.2 have no release; they are on
Docker Hub as `kinesisorg/gateway-container`.
