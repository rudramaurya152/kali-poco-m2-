# Kali NetHunter Kernel Builder for POCO M2 (`shiva` / `mt6768`)

Configured for **ArrowOS 12.1** (Android 12.1) on **POCO M2 (`shiva`)** using [`Redmi-MT6768/android_kernel_xiaomi_mt6768`](https://github.com/Redmi-MT6768/android_kernel_xiaomi_mt6768) (branch `twelve`, Linux `4.14.294`) and [`kali-nethunter-kernel-builder`](https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder).

## What's Included

- `.github/workflows/build-nethunter.yml` — GitHub Actions workflow (`ubuntu-22.04`) that compiles the kernel and uploads flashable zips as artifacts.
- `scripts/ci-build.sh` — Non-interactive build script that downloads the NetHunter toolchains, clones the kernel source and `kali-nethunter-kernel-builder`, applies the 4.14 NetHunter patches, merges `shiva_defconfig` with `configs/nethunter_shiva.fragment`, compiles `Image.gz` + `dtbo.img` + modules, and packages `AnyKernel3-NetHunter-shiva.zip` and `nethunter-kernel-NetHunter-shiva.zip`.
- `configs/nethunter_shiva.fragment` — Enables `CONFIG_SYSVIPC`, `CONFIG_MODULES`, `CONFIG_MAC80211`, `CONFIG_CFG80211_WEXT`, `CONFIG_USB_G_HID`, `CONFIG_USB_CONFIGFS_F_HID`, `CONFIG_TUN`, netfilter/iptables, and external USB Wi-Fi/Bluetooth/Serial drivers (`ATH9K_HTC`, `RTL8187`, `RT2800USB`, `RTL8XXXU`, `BT_HCIBTUSB`, etc.).
- `anykernel3/anykernel.sh` — AnyKernel3 script configured for `shiva` / `lancelot` / `lava` (`/dev/block/platform/bootdevice/by-name/boot`, A-only `is_slot_device=0`).
- `local.config` — `kali-nethunter-kernel-builder` overrides if you also run `./build.sh` interactively on Linux.

## How to Build on GitHub Actions

1. Create a new GitHub repository and push this folder (`d:\cac\poco-m2-nethunter`) to it:
   ```powershell
   cd d:\cac\poco-m2-nethunter
   git init
   git add .
   git commit -m "Initial NetHunter kernel builder for POCO M2 (shiva)"
   git branch -M main
   git remote add origin https://github.com/<your-username>/<your-repo>.git
   git push -u origin main
   ```
2. On GitHub, open the **Actions** tab → **Build NetHunter Kernel (POCO M2 / shiva)** → **Run workflow**.
3. Wait for the build to finish and download the **NetHunter-Kernel-shiva** artifact containing:
   - `AnyKernel3-NetHunter-shiva.zip` (flash in TWRP / OrangeFox recovery)
   - `nethunter-kernel-NetHunter-shiva.zip` (for `kali-nethunter-installer`)

## Flashing Notes

- **Always back up `boot` and `dtbo` in TWRP/OrangeFox before flashing.**
- If you use Magisk, re-flash Magisk (or patch `boot.img`) after flashing `AnyKernel3-NetHunter-shiva.zip` if root is lost.
- Note on Wi-Fi injection: POCO M2's built-in MediaTek Wi-Fi uses proprietary drivers; native monitor mode/injection is intended for external USB Wi-Fi adapters (e.g., `ath9k_htc`, `rt2800usb`, `rtl8187`, `rtl8xxxu`) via OTG.
