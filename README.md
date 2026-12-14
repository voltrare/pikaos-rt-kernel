# PikaOS 7.3 `PREEMPT_RT` Kernel Builder

Builds `linux-image-*-pikaos-rt` and `linux-headers-*-pikaos-rt` `.deb` packages on GitHub Actions using:
- PikaOS's official `pika-builder` toolchain bootstrap (`ppa.pika-os.com`)
- Official `git.pika-os.com/kernel-packages/linux-pikaos-7.3` source & patches
- CachyOS `7.3/misc/0001-rt-i915.patch` (keeps Intel `i915` enabled under `CONFIG_PREEMPT_RT=y`)

## Trigger a Build
```bash
gh workflow run build-pikaos-rt.yml -R voltrare/pikaos-rt-kernel -f profile=host-slim
```

## Download & Co-Install Alongside Stock PikaOS Kernel
```bash
gh release download -R voltrare/pikaos-rt-kernel -p '*.deb' -D ~/Downloads
pikman install ~/Downloads/linux-image-*pikaos-rt*.deb ~/Downloads/linux-headers-*pikaos-rt*.deb
```
*(Installs side-by-side with `kernel-pika` without replacing `7.3.8-pikaos`.)*
