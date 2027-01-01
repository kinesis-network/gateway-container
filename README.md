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
  kinesisorg/gateway-container:latest

# To use this network, point 192.168.10.2 as the default gateway.
```

## SSH

sshd runs on port 22 and takes remote port forwards only, for the user `ssh-agent`.
Pass the public key to let in as an environment variable:

```
-e SSH_AUTHORIZED_KEY="$(cat id_ed25519.pub)"
```

Without it nobody can log in. This needs version 0.1.2 or later: give the version
in the image name, as `:latest` does not follow the releases.

## How to build an image

```
docker rmi kinesisorg/gateway-container:latest; \
  docker build -t kinesisorg/gateway-container:latest .

docker run -d \
  --name home-gateway \
  --cap-add=NET_ADMIN \
  --device /dev/net/tun \
  --sysctl net.ipv4.ip_forward=1 \
  -v ${PWD}/haproxy.cfg:/etc/haproxy/haproxy.cfg:ro \
  -v ${PWD}/wg0.conf:/etc/wireguard/wg0.conf:ro \
  kinesisorg/gateway-container:latest
```

## How to release a version

Push a tag `vX.Y.Z`. The workflow builds the image for amd64 and arm64, pushes it to
Docker Hub as `kinesisorg/gateway-container:X.Y.Z` and copies it to
`public.ecr.aws/f3h7a1o7/gateway-container:X.Y.Z`. Nodes use the copy when Docker Hub
refuses them, so point them at a version only when both are there. If only the copy
failed, run "Copy a version to ECR Public" by hand with that version.
