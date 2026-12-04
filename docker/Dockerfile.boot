# libxnu boot-test image: QEMU + tools to assemble a FAT32 boot disk without mounting (no loop/HFS+ support needed).
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends qemu-system-x86 mtools dosfstools fdisk python3 ca-certificates \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /work
