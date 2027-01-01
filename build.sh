#!/bin/sh
# Builds the image for each CPU type, saves it as an archive that `docker load` reads,
# writes the archive's checksum next to it, and checks the image the archive gives.
#
# The archive names no tag: a load gives the image's id, and a node knows the image by
# that and by the checksum.
#
# A node reads the checksum from the archive's address with ".checksum" at its end. With
# it the node verifies the download, and does not download an image it still has. Without
# it every start of a gateway downloads the archive again.
#
# The workflow runs this. So can a person, with Docker, buildx with a builder of the
# docker-container kind (`docker buildx create --use`), and QEMU for a CPU type that is
# not the machine's own.
#
# Usage: ./build.sh [arch ...]    arch: amd64, arm64. Default: both.
set -eu
[ $# -gt 0 ] || set -- amd64 arm64
for arch in "$@"; do
	name="gateway-container-$arch"
	docker buildx build --platform "linux/$arch" \
		--output "type=docker,dest=$name.tar" .
	# gzip: every Docker loads it as it is.
	gzip -9 -n -f "$name.tar"
	sha256sum "$name.tar.gz" > "$name.tar.gz.checksum"

	image="$(docker load -i "$name.tar.gz" |
		sed -n 's/^Loaded image\( ID\)\{0,1\}: //p' | head -n 1)"
	[ -n "$image" ] || { echo "the load named no image" >&2; exit 1; }
	# What the entrypoint and dynamo run in it, and sshd's own check of its config.
	docker run --rm --platform "linux/$arch" --entrypoint sh "$image" -ec '
		uname -m
		for tool in wg wg-quick ip iptables haproxy curl; do command -v "$tool"; done
		test -x /entrypoint.sh
		/usr/sbin/sshd -t'
done
ls -l gateway-container-*.tar.gz*
