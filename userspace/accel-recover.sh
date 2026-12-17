#!/bin/bash
# Recover a stalled ISH accelerometer (Yoga Book 9i) after s2idle resume.
# Escalates: rewrite report interval -> rebind sensor driver -> reset ISH.
set -u
PLAT=HID-SENSOR-200073.12.auto
DRV=/sys/bus/platform/drivers/hid_sensor_accel_3d

iio() { ls -d /sys/bus/platform/devices/$PLAT/iio:device* 2>/dev/null | head -1; }

live() {  # true if >=3 distinct readings in 3s
    local d; d=$(iio) || return 1
    local n
    n=$(for i in $(seq 1 15); do cat $d/in_accel_{x,y,z}_raw | tr '\n' ' '; echo; sleep 0.2; done | sort -u | wc -l)
    echo "  $(basename $d): $n distinct samples in 3s"
    [ "$n" -ge 3 ]
}

echo "[0] current state"; live && { echo "already live"; exit 0; }

echo "[1] rewrite sampling_frequency/hysteresis"
d=$(iio); echo 10 > $d/in_accel_sampling_frequency; echo 0 > $d/in_accel_hysteresis 2>/dev/null
sleep 1; live && exit 0

echo "[2] rebind $PLAT"
echo $PLAT > $DRV/unbind; sleep 1; echo $PLAT > $DRV/bind; sleep 2
live && exit 0

echo "[3] reset ISH (all ISH sensors re-enumerate)"
echo 0000:00:12.0 > /sys/bus/pci/drivers/intel_ish_ipc/unbind; sleep 2
echo 0000:00:12.0 > /sys/bus/pci/drivers/intel_ish_ipc/bind; sleep 6
live && exit 0
echo "still stalled"; exit 1
