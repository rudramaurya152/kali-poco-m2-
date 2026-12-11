# AnyKernel3 Ramdisk Mod Script for POCO M2 (shiva / lava / lancelot)
# osm0sis @ xda-developers
# NetHunter adaptations

## AnyKernel setup
# begin properties
properties() { '
kernel.string=NetHunter Kernel for POCO M2 (shiva)
do.devicecheck=1
do.modules=1
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=shiva
device.name2=lancelot
device.name3=lava
device.name4=POCO M2
device.name5=Redmi 9
supported.versions=12 - 12.1
supported.patchlevels=
'; } # end properties

# shell variables
block=/dev/block/platform/bootdevice/by-name/boot;
is_slot_device=0;
ramdisk_compression=auto;

## AnyKernel methods (DO NOT CHANGE)
. tools/ak3-core.sh;

## AnyKernel file attributes
chmod -R 750 $ramdisk/*;
chown -R root:root $ramdisk/*;

## AnyKernel install
dump_boot;

# Flash DTBO if included in the AnyKernel zip
if [ -f "$home/dtbo.img" ]; then
  ui_print "Flashing dtbo.img...";
  flash_dtbo;
fi;

write_boot;
## end install
