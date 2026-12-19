<!-- SPDX-License-Identifier: GPL-2.0-or-later -->

# Fan control for the Dell OptiPlex Micro 7010 on Linux

On this OptiPlex the BIOS keeps control of the fan, so fan curves in CoolerControl
(or any other tool) are "applied" but change nothing. This folder holds a patched
`dell-smm-hwmon` driver that takes the fan over from the BIOS and adds smooth
speed control, so CoolerControl's curves work across the whole range.

Tested on: OptiPlex Micro 7010, BIOS 1.30, Ubuntu 26.04, kernel 7.0.0-48-generic,
Secure Boot on, CoolerControl 5.2.0.

## What the patch changes

The patch is against Linux v7.0's `drivers/hwmon/dell-smm-hwmon.c`
(see `dell-smm-hwmon.patch`).

1. **Hands the fan over.** The stock driver only sends Dell's "manual fan
   control" command to models on a built-in list, and the OptiPlex Micro 7010
   isn't on it. The patch adds it, using the same commands (`0x34a3`/`0x35a3`)
   as the OptiPlex 7000. The `fan_ctrl_cmd` parameter can force either command
   pair on other models: 1 = `0x30a3`/`0x31a3`, 2 = `0x34a3`/`0x35a3`.
2. **Smooth speed.** The BIOS only offers 3 fan steps, measured here as about
   1,265, 1,350 and 3,965 RPM. With smooth speed on, `pwm1` accepts any value
   from 0 to 255 and the driver holds the matching RPM by switching between
   low and high. It predicts where the fan is heading and switches just before
   it reaches the target, so the speed doesn't overshoot.
   - 0 and 255 set the lowest and highest step directly.
   - Values in between aim for `smooth_min_rpm + (smooth_max_rpm - smooth_min_rpm) × pwm / 255`.
3. **Takes over automatically.** Setting a speed through `pwm1` sends the
   handover command first, so tools like CoolerControl that never write
   `pwm1_enable` still get control. `pwm1_enable` reports the mode the driver
   last set, because Dell has no command to read it.
4. **Safety.** When the driver is unloaded, it hands the fan back to the BIOS.
   Writing `2` to `pwm1_enable` also returns the fan to the BIOS and stops
   smooth speed.

Measured with `tools/test-smooth.sh`, settled over 18 s:

| Setting | Target RPM | Mean | Range | Std dev |
|---|---|---|---|---|
| 25% (pwm 64) | 1,965 | 1,976 | 1,924–2,033 | 26 |
| 50% (pwm 128) | 2,630 | 2,622 | 2,572–2,657 | 22 |

Switching faster than about every 0.25 s doesn't work on this BIOS. The fan
controller restarts its speed ramp on every command, so rapid commands leave
the fan slower than either step.

## Install

```bash
sudo ./setup-signing.sh   # once, only if Secure Boot is on; then reboot and enrol the key
sudo ./install.sh         # builds, signs and installs with DKMS, then reloads the driver
```

`setup-signing.sh` creates a signing key in `/var/lib/shim-signed/mok/`, the
place Ubuntu's DKMS already signs with, and queues it for enrolment. At the next
boot a blue MOK Manager screen appears: choose **Enroll MOK** → **Continue** →
**Yes**, type the one-time password you chose, then **Reboot**. The key never
leaves the machine and is not part of this repo.

DKMS rebuilds and re-signs the driver whenever a new kernel is installed. If a
rebuild ever fails, the stock driver loads instead and the BIOS simply keeps the fan.

To go back to the stock driver:

```bash
sudo ./uninstall.sh
```

## Check it works

```bash
sudo tools/test-steps.sh    # the fan should climb to ~3,900 RPM, then fall back
sudo tools/test-smooth.sh   # holds 25/50/75% and reports how steady the fan is
```

Both scripts pause CoolerControl while they run and start it again afterwards.

## Tuning

These module parameters can be changed live under `/sys/module/dell_smm_hwmon/parameters/`:

| Parameter | Default | Meaning |
|---|---|---|
| `smooth` | `Y` | Turn smooth speed on or off |
| `smooth_min_rpm` | 1300 | RPM that a pwm value just above 0 aims for |
| `smooth_max_rpm` | 3950 | RPM that a pwm value just below 255 aims for |
| `smooth_interval_ms` | 250 | How often the driver checks the fan (minimum 100) |
| `smooth_lead_ms` | 900 | How far ahead it switches to avoid overshoot |

## Known limits

- Dell has no command to read the current fan mode, so `pwm1_enable` reports the mode this driver last set.
- Behaviour after suspend and resume hasn't been tested yet.
- Only one model and BIOS version has been tested.
