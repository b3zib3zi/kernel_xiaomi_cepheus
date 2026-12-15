# reVeniR kernel for the Xiaomi Mi 9 (cepheus)

<img src="revenir-logo.png" alt="reVeniR logo" width="95" align="right">

reVeniR is a custom kernel for the Xiaomi Mi 9 (codename **cepheus**), built on
OpenELA LTS **4.14.357** with **KernelSU-Next** built in and optional **SUSFS**.
It comes in builds for Android 14/15 and Android 16 ROMs.

reVeniR is made for **crDroid**. It is developed and tested on crDroid 10,
11 and 12, and its device tree fixes are checked against the dtbo that
crDroid ships, which the zips leave untouched.

The name is a blend of the two kernels this work grew out of:
**REV**UELTO by balgxmr and Infini**R** by raystef66. Up to version 1.0 it
was released as REVENIR.

**[Download the latest release](https://github.com/b3zib3zi/kernel_xiaomi_cepheus/releases)**

> This branch holds **reVeniR 1.2**, the current release. As with any
> kernel, keep a backup of your current boot image before you flash.

---

## What's new in 1.2

reVeniR 1.2 is 1.1 plus these changes:

- **CPU limits per app group (uclamp) now work.** Android sorts every task
  into a group: the app on screen (`top-app`), other visible apps and
  services (`foreground`), apps in the background (`background`) and
  background system services (`system-background`). The kernel can give
  each group a floor and a ceiling for the CPU performance its tasks ask
  for. In 1.1 the floor and the ceiling never reached the scheduler. They
  now work in both places where crDroid keeps these groups: the cpu groups
  (`/dev/cpuctl`) on crDroid 12, and the schedtune groups (`/dev/stune`)
  on crDroid 11, which this kernel only provided as placeholders. The
  kernel sets defaults tuned for the Mi 9.
- **Idle CPU cores sleep deeper while the phone is awake.** When a core
  has nothing to do, the idle governor (TEO) can use the deep idle state
  (rail-pc) again, and the shared system cache (LLCC) can then be powered
  down as well. In 1.1 the kernel read the "no latency limit" value of the cores
  as a limit of 0 µs, so every core stayed in the lightest state (WFI)
  whenever the phone was awake. Deep sleep with the phone suspended was
  not affected. TEO now also chooses the idle state from the time until
  the next timer at that moment, not from the previous idle period.
  Touch, GPU, display, storage, USB and the ROM's power HAL still keep the
  cores in the light state when they need fast wake-ups. This should help
  battery life with the screen on and while the phone stays awake with the
  screen off, for example for music or navigation.
- **The interrupt balancer (SBalance) works as intended.** A missing line,
  fixed upstream by its author Sultan Alsawaf, put every movable interrupt
  on the list of the last CPU, so the balancer moved little or nothing.
  Busy interrupts are now spread over the cores again.
- **App launches get the memory boost of the ROM again.** The ROM's power
  HAL raises the minimum speed of the memory bus (DDR) when an app starts
  and while you touch the screen. In 1.1 the kernel's own boost for the
  same bus dropped those requests; now the higher of the two applies.
- **Fewer apps are closed in the background without need.** When memory
  runs short and reclaiming it does not keep up, the kernel's low memory
  killer (Simple LMK) closes a background app. The kernel's memory manager
  (MGLRU) can end a reclaim pass without checking a single page, because it
  sorts the pages by age only in a later pass. Simple LMK read such a pass
  as "nothing left to free" and closed an app, even with plenty of room left
  in the compressed swap (zram). These passes no longer count. If reclaiming
  really gets stuck, Simple LMK still steps in as before.
- **Apps you see are protected when memory runs out.** When one app keeps
  using more memory, for example a large game, Simple LMK worked its way
  down to the apps in use: the keyboard, the launcher, the Play services and
  in the end the app on screen. Processes that restart right away, like the
  launcher, were closed again and again; a tester's log shows 15 closed
  apps within 8 seconds. Apps you can see or hear (the app in use, what is
  on screen, the launcher and keyboard, music playback and the services the
  app on screen is bound to; Android's importance 0 to 250) are now only
  closed when nothing else could be closed for 2 seconds, and then at most
  one round every 2 seconds. Background apps are closed as before.
  Reported by a reVeniR tester.
- **Fixes for the memory manager (MGLRU) from newer kernels.** Ten fixes
  and two small improvements from upstream Linux, adapted to this kernel.
  Reclaim no longer stalls when a driver needs memory from the low 1.5 GB
  of RAM and the oldest pages sit above it. Reclaim without disk access
  (for example while the system checks its own files) frees cached files
  first instead of app memory, which could not go to zram there. When
  only dirty files are left to free, the kernel starts writing them back.
  And when there is no old memory left to free, reclaim sorts the pages
  by age right away instead of skipping a round.
- **The memory manager (MGLRU) chooses better what to free.** Eight more
  changes from newer upstream kernels, adapted to this kernel. Files that
  apps read again soon after they were dropped are protected better, app
  code that has run once stays in memory longer, and memory that an app
  touched only once no longer counts as in active use right away. Reclaim
  also sorts and frees pages with less overhead. In app switching tests
  with 22 apps in three rounds, Simple LMK closed 0 to 2 background apps
  instead of 26 to 33, and about 80 apps stayed cached instead of about 50,
  with the same amount of memory swapped to zram and the same launch times.
- **Scheduled power-on through the RTC alarm.**
  `/sys/class/rtc/rtc0/wakealarm` now exists, so a root script can set the
  alarm of the phone's real-time clock, which can also switch the phone on
  again after it was powered off. The alarm itself already worked; the
  driver just marked the clock as a wake-up source too late, after the
  kernel had decided not to create the file. Suggested by a reVeniR tester.
- **Less noise in the kernel log with mobile data.** The power controller
  mailbox (RPMH) logged `TCS Busy, retrying RPMH message send` every time a
  request had to wait for a free slot and was sent again, often hundreds of
  thousands of times within a few hours. This is now a debug message; real
  send errors are still logged.
- **Less noise in the kernel log when the screen turns on or off.** The
  touch driver, the speaker amplifier and the ultrasound proximity sensor
  logged dozens of routine lines every time, for example
  `fts_mode_handler: Sense ON`, `crus_afe_port_start` and
  `Opened device elliptic0`. In one tester's log they made up almost half
  of the kernel log. These are now debug messages, and the two port
  messages of the speaker amplifier are gone; errors are still logged.
  See [Cleaner kernel log](#cleaner-kernel-log).
- **Per-app battery statistics get the CPU times they need.** To work out
  how much battery each app used, Android reads how long every app ran on
  the CPU at each clock speed (`/proc/uid_time_in_state` and three related
  files). This kernel did not provide them, so Android had no per-speed
  CPU times for the apps and estimated their share less precisely. They
  are now available, as in the LineageOS and crDroid kernels.
- **The touch controller is reset only once when the screen turns on.**
  The display reports "screen on" twice in a row. If the second report
  came in while the touch driver was still resetting the touch controller
  for the first one, the driver reset it a second time. Touch is now ready
  about 25 ms sooner after the screen turns on.
- **The kernel names the wake-up source that stops sleep correctly.** When
  a wake-up source keeps the phone from going to sleep, the kernel records
  its name as the reason (`Abort: …` in the kernel log and in
  `/sys/kernel/wakeup_reasons/last_resume_reason`). It used the name as a
  format string, so a name containing `%` came out wrong: the mobile data
  driver's `rmnet_ipa%d` appeared as `rmnet_ipa1`. The name is now
  recorded as it is.
- **A neutral kernel version.** `uname -r` now reads
  `4.14.357-openela-perf`, built by `build-user@build-host`, as with other
  kernels for this phone. Some banking apps treat a custom kernel name as a
  sign of a modified phone. The build is still named once in the kernel log
  at boot (`reVeniR 1.2-<commit>`), which apps cannot read, so logs stay
  traceable. The zips keep their reVeniR names.
- **The optional anti-flicker mode is fixed.** It stays off by default; see
  [Anti-flicker](#anti-flicker-optional-off-by-default) for what it does
  and how to turn it on.

Everything else stays as in 1.1.

This README also has a new section on the optional
[dtbo add-ons and KernelSU modules](#add-ons-and-modules-optional) that fix
a few things on the crDroid side.

To see whether the cores use the deep idle state, look at the usage
counters; `rail-pc` should grow while the phone is awake:

```sh
su -c 'for c in 0 4 7; do d=/sys/devices/system/cpu/cpu$c/cpuidle; echo "cpu$c $(cat $d/state0/desc)=$(cat $d/state0/usage) $(cat $d/state1/desc)=$(cat $d/state1/usage)"; done'
```

1.2 comes in four builds:

| Android | Root only | With SUSFS 2.4.0 |
|---|---|---|
| 14 / 15 | `revenir-1.2-a15` | `revenir-1.2-a15-susfs-2.4.0` |
| 16 | `revenir-1.2-a16` | `revenir-1.2-a16-susfs-2.4.0` |

### Scheduler (uclamp)

| Group | What runs there | Min | Max |
|---|---|---|---|
| `top-app` | the app on screen | 10% | max |
| `foreground` | other visible apps, foreground services, SurfaceFlinger, audio | 0% | max |
| `background` | apps in the background | 0% | 23% |
| `system-background` | system services in the background | 0% | 35% |
| `camera-daemon` | camera services | 0% | max |

The values are shares of the fastest core. A little core of the Mi 9
reaches about 30% of it, and a task only fits on a little core below about
24%.

- **top-app** stays boosted and latency sensitive, as in 1.1, so the
  scheduler puts the app on screen on the big cores first. The 10% floor
  only matters when one of its tasks runs on a little core; on the big
  cores it is below their lowest clock.
- **foreground** has neither a floor nor a cap. Without a floor, music or
  navigation with the screen off does not keep the clock up.
- **background** is capped at 23%, the highest value that still fits on a
  little core. A little core can still run at about 96% of its top clock
  for it, but background work no longer pulls up the big cores.
- **system-background** holds system services. Its cap of 35% lets them use
  the big cores, at a reduced clock.
- **camera-daemon** is not capped.

A value only applies if the ROM creates that group and puts tasks into
it. crDroid 11 has no `system-background` group in `/dev/stune`, so system
services stay unlimited there. crDroid 12 has it in `/dev/cpuctl`, but it
was empty when we checked.

The kernel sets these values once, when Android creates the groups at
boot. Which groups your ROM uses decides where you read and change them:

| ROM | Groups | Files |
|---|---|---|
| crDroid 12 | cpu groups | `/dev/cpuctl/<group>/cpu.uclamp.min`, `cpu.uclamp.max` |
| crDroid 11 | schedtune groups | `/dev/stune/<group>/schedtune.uclamp.min`, `schedtune.uclamp.max` |

To check on your phone:

```sh
su -c 'cat /proc/$(pidof com.android.systemui)/cgroup'
```

A line like `cpu:/foreground` means the cpu groups are in use. A line like
`schedtune:/foreground` next to `cpu:/` means the schedtune groups are in
use. A task in a cpu group takes the values of that group, a task in no
cpu group those of its schedtune group.

Read and change the floor of `top-app`, for example on crDroid 12:

```sh
su -c 'cat /dev/cpuctl/top-app/cpu.uclamp.min /dev/cpuctl/top-app/cpu.uclamp.max'
su -c 'echo 15 > /dev/cpuctl/top-app/cpu.uclamp.min'
```

On crDroid 11 the same works with
`/dev/stune/top-app/schedtune.uclamp.min`. A change lasts until the next
reboot, and `max` means no ceiling.

If battery life, smoothness or how long apps stay open in the background
change for you compared with 1.1, please report it (see
[Reporting a problem](#reporting-a-problem)).

## What's new in 1.1

reVeniR 1.1 is 1.0 plus:

- **35 security and stability fixes** for the Qualcomm drivers, USB and the
  kernel core. Most of them close holes listed in Qualcomm's security
  bulletins and are taken from the LineageOS sm8150 kernel, where they are
  already in use. Among them is the fix for **CVE-2024-43047** in the DSP
  driver (FastRPC), a hole that has been used in targeted attacks. 1.0 does
  not have it.
- **Five more hardening fixes in the NPU driver.**
- **A fix for a file reference leak in KernelSU-Next**, taken from its
  legacy branch.
- **A much cleaner kernel log:** false or needless messages, most of them
  about hardware the Mi 9 does not have, are gone, and the charger, battery,
  touch, USB, audio and bus drivers and KernelSU-Next no longer log their
  routine events.
- **A fix for apps that hung while saving to the internal storage**, for
  example the MIUI camera when it saves a video.
- **A fix for waking the phone by touch:** waking it from deep sleep with
  the fingerprint sensor or a double tap no longer sets off a burst of touch
  interrupts.
- **The stock defaults of the video encoder** again.
- **The kernel version now says reVeniR** instead of REVENIR.
- **build.sh checks the KernelSU-Next checkout** before it builds.

Everything else stays as in 1.0: same KernelSU-Next, same SUSFS, same
display options.

### Security and stability fixes

- **GPU (kgsl):** use-after-free when an ION buffer is released; wrong buffer
  alignment caused by sign extension of the alignment value; error handling
  when switching draw contexts, and a correction of that fix: a failed
  switch no longer counts as successful once the old pagetable is restored,
  so the commands of a context can no longer run with the pagetable of the
  previous one
- **DSP / FastRPC (adsprpc):** use-after-free in the global map list; DMA
  handle maps left behind after an error; buffer allocated one byte short of
  the terminating NULL; attribute and flag checks when a map is created;
  DMA handle maps are only freed when the DSP really holds them, so a
  process can no longer free a map that is still in use (CVE-2024-43047).
  Two corrections of the global map fix: the cleanup after a DSP restart
  can no longer wait forever on a lock it already holds, and a request for
  DSP heap memory can no longer put an existing map on a second list
- **NPU:** two use-after-free fixes; a size check of the execute response the
  firmware sends back; checks of the message queues shared with the
  firmware and of the size of every message read from them
- **NPU, our own additions:** the reply to a property request can no longer
  be larger than the buffer it is copied into, and a property request can
  no longer return values left over from an older reply; a message from the
  firmware can no longer be longer than what the firmware has written into
  the queue; the older execute call is now covered by the protection
  against unloading a network while it runs, as the newer one already was;
  and every reply is checked for its full size before its fields are read,
  which also keeps the reads from the shared queue aligned
- **Video (vidc):** use-after-free when buffers are unregistered, and the
  follow-up fix that releases the buffer lock again when an unknown buffer
  is unregistered; buffer entries are allocated as in the Qualcomm kernel
  again, because the shared cache for them could be destroyed while another
  video session still used it
- **Secure channel (smcinvoke):** the reference count of server objects is
  dropped under the mutex
- **WLAN:** out-of-bounds read when the RNR element of a beacon is parsed
- **Audio:**
  - length check in the voice host PCM copy (buffer overflow), which also
    releases its lock and the buffer again when it rejects a packet
  - size checks of DSP replies in the AFE driver, now also for the
    parameter header that is read first
  - the module count the DSP reports to the ADM driver is treated as
    unsigned, so a negative value no longer slips past the size check
  - the PCM capture copy checks that the frame the DSP reports lies inside
    its buffer, and copies it in full
  - Cirrus speaker amplifier driver: an ioctl header can no longer overwrite
    driver data, a reply that comes after a timeout no longer lands in freed
    memory, and a request no longer waits forever for the DSP
- **USB and LED drivers:** three values that could be used uninitialised: in
  the USB gadget log, in USB-PD voltage selection while the charger is being
  verified, and in the LED pattern helpers; the LED pattern helpers are now
  declared with their real types, so their errors reach the caller; and a
  LED pattern can no longer be written past the end of the pattern memory
- **Kernel:**
  - rt-mutex: two fixes in the error path of priority-inheritance locking
    (PI futexes) that could corrupt the waiter list and crash the kernel
  - timers: when battery protection (BCL) or thermal throttling parks a CPU
    under load, the kernel moves that CPU's timers to another one. This step
    re-enabled softirqs while interrupts were disabled, which is not
    allowed: it printed a kernel warning and could run pending softirqs
    with interrupts on where they must stay off. The fix is Qualcomm's own,
    from its 4.19 kernel. 1.0 has the same bug

### KernelSU-Next

- **File reference leak:** for a su session from a terminal, ksud wraps the
  terminal's file descriptors. Each time such a descriptor was opened again,
  for example through `/dev/stdout`, the kernel kept one reference to the
  original file that was never released. The fix comes from the
  KernelSU-Next legacy branch. The SUSFS 2.4.0 builds already had it. The
  version numbers the kernel reports stay the same.
- **Fewer log messages:** routine messages on every app start and the
  allowlist printout at boot are left out, as upstream KernelSU and the
  KernelSU-Next dev branch already do. Beyond upstream, the kernel log no
  longer names installed apps, apps with root or the manager (see
  [Cleaner kernel log](#cleaner-kernel-log)).

### Cleaner kernel log

- **USB thermal zone:** after every wake-up the log showed
  `failed to read out thermal zone (-61)`. The "usb" thermal zone asks for
  the temperature of a USB port thermistor that the Mi 9 does not have. The
  power supply core now passes the missing value to the thermal core in a
  way it skips silently. The charger driver reports it as before.
- **Audio codec driver (wcd9xxx):** every boot logged
  `failed to get slimbus pahu-slim-pgd logical address: -6`. The kernel
  looked for a second codec type, the WCD9360 ("Pahu"), which the Mi 9 does
  not have and whose driver is not built. It now only looks for it when that
  driver is enabled. The Mi 9's WCD934x ("Tavil") codec works as before.
- **Speaker amplifier (tas2557):** every boot logged
  `tas2557: probe of 0-004c failed with error -107`. The device tree also
  listed a TI TAS2557 amplifier, which only the Mi Mix 3 5G has. The Mi 9
  uses the Cirrus CS35L41, and its sound card never used the TAS2557. The
  kernel's own device tree now marks that amplifier as not present, so this
  works with the ROM's dtbo. Reported by a reVeniR tester.
- **Unused audio interfaces:** every boot logged
  `invalid device ID 24578`, `invalid DT intf name senary` and two
  `probe of soc:qcom,msm-dai-tdm-sen-rx failed with error -22` lines (rx and
  tx). The device tree describes an HDMI multi-stream interface and a
  "senary" TDM/AUXPCM set that the audio driver of this kernel does not
  support and no sound card uses. They are now disabled in the kernel's
  device tree.
- **Second ADSP loader:** every boot logged
  `Error: Driver 'adsp-loader' is already registered, aborting...`. Two
  copies of the loader were built. Only the one that actually loads the
  audio DSP is kept.
- **diag over PCIe:** every boot logged three
  `diag: ... pcie ...` errors. The Mi 9 has no PCIe modem, so diag no longer
  tries that path and uses USB as before.
- **Trusty:** every boot logged messages such as
  `trusty soc:trusty: failed to get version: -1`. Trusty is Google's trusted
  OS, but the Snapdragon 855 runs Qualcomm's own. Its driver is turned off.
- **External display:** the log showed up to 28 lines of
  `Display not found (EXT_DISPLAY_TYPE_DP)` and
  `get_audio_edid_blk() or get_intf_id is NULL`. The Mi 9 has no video
  output over USB-C, so these are now debug messages.
- **AI key:** every press of the AI key on the left side left a
  `storm state` line in the log. This is now a debug message.
- **Charger watchdog:** while charging, the log showed
  `wdog_bark_irq_handler: IRQ: wdog-bark` every 16 seconds, about 225 lines
  per hour. The charger resets its watchdog as before; the message now uses
  the charger's interrupt debug level, which is off by default, as in
  LineageOS.
- **Charger thermal level:** `smblib_set_prop_system_temp_level: thermal level:…`
  is now only logged when the level changes, and the two current limit lines
  that came with every write (`thermal_icl_ua: …` and `icl_ua value is: …`)
  are now debug messages, as in LineageOS. Some setups set the same level
  every second; one tester's log had over 550 of each line in under ten
  minutes.
- **Battery (fuel gauge):** its status work, ESR calibration and delta-SOC
  interrupts are no longer logged by default, as in LineageOS. The two lines
  every ten seconds (`soc:…, raw_soc:…` and `soc:…, last_soc:…`) and the two
  `read batt isense` lines on every wake-up from deep sleep are now debug
  messages. Battery reporting is unchanged, and the `debug_mask` parameter
  still turns the status messages back on. Suggested by a reVeniR tester.
- **Touch and fingerprint (fts_521):** the touch driver logged every touch
  report in the fingerprint area (`FOD Press`, `FOD Release`), every gesture
  with the screen off (`gesture event data`, `fod report`), every screen on
  and off (`fts_drm_state_chg_callback: val:…`, `fts_secure_stop …`) and
  every time it turned its interrupt off or on. A 15-minute test log had 766
  such lines. These are now debug messages. Errors still appear; the
  messages on every screen on and off followed in 1.2 (see below).
  Suggested by a reVeniR tester.
- **USB (dwc3-msm, dwc3 gadget, configfs):** Xiaomi had turned all debug
  messages of the USB controller and gadget drivers into normal messages.
  On every wake-up from deep sleep the controller driver logged about ten
  lines (`dwc3-msm PM suspend`, `dwc3-msm PM resume`, `XCVR: …`,
  `Cable disconnected` and others); in an overnight test log that was 2430
  of 5973 lines. The gadget driver added a `Clr_TRB ring of …` line for
  every endpoint at boot, about 80 lines. They are debug messages again.
  USB itself is unchanged.
- **Speaker amplifier DSP (cs35l41):** every boot printed each coefficient,
  memory region and sample rate of the speaker protection firmware
  (`Coefficient type: …`, `ALSA control len: …`, `Set rate … to …` and
  more), about 380 lines. The Cirrus driver printed its debug messages as
  normal messages; they are debug messages again. The firmware version, the
  speaker calibration value (`cal_z`) and errors still appear. Suggested by
  a reVeniR tester.
- **Ultrasound proximity sensor (Elliptic):** the audio service reads the
  sensor's mixer settings at boot, and every read was logged as an error
  (`elliptic_system_configuration_param_get: reg: …` and
  `[ELUS] … get ELLIPTIC_SYSTEM_CONFIGURATION_CUSTOM_SETTING_…`), about 190
  lines. These are now debug messages. Suggested by a reVeniR tester.
- **Bus driver (msm_bus):** in the first second of boot, every successful
  bus registration was logged as an error
  (`register_client_adhoc:find path.src … dest …` and `Client handle …`),
  about 150 lines. These are now debug messages; failed registrations are
  still errors. Suggested by a reVeniR tester.
- **Power controller mailbox (RPMH), since 1.2:** with mobile data the log
  filled with `TCS Busy, retrying RPMH message send` and
  `chan_tcs_write: … callbacks suppressed`; two testers' logs counted
  hundreds of thousands within a few hours of awake time. The message only
  meant that a request waited for a free slot and was sent again right
  away. It is now a debug message; real send errors
  (`Error sending RPMH message`) are still logged.
- **Charging with Quick Charge 3, since 1.2:** while a QC3 charger was
  plugged in, the charger fine-tuned the voltage in small steps, and every
  step logged several lines: the voltage pulses, `APSD_STATUS`,
  `apsd-done rising; HVDCP3 detected`, `TYPE_C_MODE_CFG_REG`, the charge
  pump's `capacity: … batt_temp: …` and `current vote is now …`. One
  tester's log counted more than 13,000 of these lines in about half an
  hour of charging. They are now debug messages; the charger's error
  messages are unchanged, and its own lines can be turned back on through
  `/sys/module/qpnp_smb5/parameters/debug_mask`.
- **Screen on and off, since 1.2:** every time the screen turned on or off,
  the touch driver logged its mode changes (`fts_mode_handler: Screen ON...`,
  `Sense ON`, `Sense OFF by FOD`, `fts_fod_status_store`,
  `FB_BLANK_UNBLANK`, `finger down in the fod area`,
  `System resetting...`, `MS invalid Mutual Strength soft Force cal`), the
  speaker amplifier its port and clock settings
  (`[CSPL] crus_afe_port_start`, `cs35l41_codec_set_sysclk`), the audio DSP
  driver the missing calibration of two audio ports
  (`afe_get_cal_topology_id: cal_type … not initialized for this port …`,
  `send_afe_cal_type cal_block not found!!`) and the ultrasound proximity
  sensor its device and port messages (`[ELUS] … Opened device elliptic0`,
  `ultrasound_rx_port: enable=0 ret=0`, `process_diagnostics_msg()`). In a
  tester's log covering 76 minutes of awake time, that was 3453 of 7383
  lines. They are now debug messages, and the two port messages of the
  speaker amplifier are gone (its driver prints even its debug messages);
  errors are still logged.
- **Plugging and unplugging USB, since 1.2:** every USB connection logged
  the setup values of the USB PHY (`write 0x84 to 0x70`,
  `write 0x2c to 0x74`), and every unplug the charger's
  `fast charge current: -22 is out of range [0, 8000000]` and two
  `…:client CC_MODE_VOTER,enabled:0,val:0` lines. The error came from an
  empty charge current vote that was passed on as a value; the kernel now
  ignores it. The other lines are now debug messages.
- **Watchdog at boot, since 1.2:** every boot logged eight
  `msm_watchdog 17c10000.qcom,wdt: Dump setup failed, id = …` lines (ids
  304 to 311, one per CPU). The watchdog registers a memory area per CPU
  for a crash dump after a hardware watchdog reset, which only Qualcomm's
  debugging tools use, and on the Mi 9 this registration fails. The
  watchdog itself works as before. This is now a debug message.
- **Suspend cycles, since 1.2:** Android suspends the phone several times
  a minute when nothing keeps it awake, and every cycle logged nine lines:
  `PM: Syncing filesystems ... done.`, `Suspending console(s)` and
  `CPU1 is up` to `CPU7 is up`. In a 13-minute log that was almost half of
  all lines. These are now debug messages; aborted suspends and the wakeup
  sources that kept the phone awake are still logged.
- **Screen on and wireless charging, since 1.2:** every screen wake logged
  the display mode in two lines (`mdp_transfer_time_us=…`,
  `hactive= 1080, vactive= 2340, fps=60`), and the wireless charging
  receiver logged `vout regulator get vol: 0` twelve times at boot. These
  are now debug messages. The display mode itself is unchanged; to see the
  refresh rate, use `dumpsys SurfaceFlinger | grep -i refresh` or the
  developer option that shows the refresh rate.
- **Charging with USB PD, since 1.2:** with a USB PD charger a tester's log
  grew by about 10,000 lines in 7 hours. A charging service of the ROM sets
  the charge pump every 9 seconds (`SMB1390: enable_store: enable smb1390:
  0`) and asks for a power profile every 6 to 7 seconds (`request pdo: 3,
  uv: 0, ua: 0`), and every PD message and voltage step logged
  `pd->tx_msgid[sop]:…`, `request pdo: 7, …` and
  `set USBIN_ALLOW_OVERRIDE: 8`. These are now debug messages; charging is
  unchanged and errors are still logged. Reported by a reVeniR tester.
- **su calls, since 1.2:** KernelSU-Next logged two or three lines for every
  su call (`faccessat su->sh!`, `newfstatat su->sh!`,
  `do_execveat_common su found`) and `Already root, don't escape!` when the
  caller was root already. A root app that runs su every 30 seconds added
  more than 3,000 lines in 7 hours. These are now debug messages.
  Reported by a reVeniR tester.
- **Audio latency control:** at boot the log showed about 30 lines of
  `msm_pcm_path_latency_ctl_get substream runtime not found`. That is the
  normal answer while nothing plays, so it is now a debug message.
  Suggested by a reVeniR tester.
- **KernelSU-Next:** every app and service start logged
  `KernelSU: handle_setresuid from … to …`, over 200 lines per boot alone,
  and the allowlist was printed entry by entry at boot (`uid :…, allow: …`).
  These lines are left out, as upstream KernelSU and the KernelSU-Next dev
  branch already do; errors still appear. The SUSFS 2.4.0 builds did not
  log the first one before either. Suggested by a reVeniR tester.
- **App names in the KernelSU-Next log:** at boot, KernelSU-Next looks for
  its manager app and logged the path of every app it checked on the way
  (`Found manager base.apk at path: …`, 11 to 33 lines in the testers'
  logs), then the manager's package name and uid. The allowlist also
  logged the package name of every app profile (`load_allow_uid, name: …`,
  `set app profile, key: …`, `set root profile, key: …`). A kernel log you
  share therefore showed part of your installed apps, which apps have
  root, and the package name of the manager. These are now debug messages.
  Upstream still logs them. `Searching manager...`,
  `Search manager finished` and errors still appear.

Two messages still appear on crDroid, see
[Known limitations](#known-limitations).

### Saving to the internal storage

- **FUSE:** when an app overwrote part of an existing file on the internal
  storage (`/sdcard`), the kernel kept a lock on that file. The next write to
  it waited forever. The MIUI camera port on crDroid ran into this every
  time it saved a video: the recording itself was complete, but the video
  stayed a hidden `.pending` file, the camera could not be closed and only
  started again after a reboot. The cause was a backport for parallel writes
  that never released its lock. The code is back to the version LineageOS
  and InfiniR use. 1.0 has the same bug.
- Videos from earlier attempts may still be in `DCIM/Camera` as hidden
  `.pending-…mp4` files.

### Waking by touch

- **Touch interrupt (fts_521):** when a touch woke the phone from deep
  sleep, for example with the fingerprint sensor or a double tap, the touch
  driver had to wait until the phone was fully awake before it could read
  the touch controller. Until then the interrupt line stayed active, so the
  interrupt fired again at once, sometimes thousands of times: one tester's
  log had 6877 of them within 167 ms at a single wake-up, each with a log
  line. The driver now turns the touch interrupt off while it waits and back
  on once it has read the touch, so a wake-up costs one interrupt. Unlocking
  from deep sleep works as before. 1.0 has the same bug.

### Video encoder

- **Video encoder (vidc):** the default values of the hardware encoder are
  back to those of the Qualcomm and LineageOS kernel. REVUELTO had raised
  them, for example to constant quality at the maximum, a 300 Mbit/s
  bitrate and the low-latency real-time mode. Camera apps and Android's
  media framework normally set these values themselves, so in most cases
  nothing changes. Where they do not, the encoder now starts from the stock
  values.

### Kernel name

- The kernel version (`uname -r`) now contains `reVeniR` instead of
  `REVENIR`, and the zips are called `reVeniR-1.1-…`.

### README

- Display overclocking (66 to 90 Hz) is now marked as not recommended: it
  runs the panel outside its specification and can damage it.
- New sections on [supported ROMs](#supported-roms) and on
  [GApps](#gapps-on-crdroid).

## Which build do I need?

| Your ROM | Root only | Root + SUSFS 2.4.0 |
|---|---|---|
| **Android 14 / 15** (e.g. crDroid 10, 11) | `revenir-1.2-a15` | `revenir-1.2-a15-susfs-2.4.0` |
| **Android 16** (e.g. crDroid 12) | `revenir-1.2-a16` | `revenir-1.2-a16-susfs-2.4.0` |

Each name is the source branch of that build. The sources of 1.1 stay in
the `revenir-1.1-*` branches, those of 1.0 in the branches without a
version number (`revenir-a16`, `revenir-a15-susfs-2.4.0` and so on).

- **Android version matters.** The A16 builds carry the extra syscalls and BPF
  support that Android 16 needs. Use the A15 builds on Android 14 and 15.
- **Not sure? Take the root-only build.** It has the smallest changes on top
  of the base. The SUSFS code in the kernel does nothing on its own: it only
  hides root once a SUSFS module sets it up. Most banking apps work without
  SUSFS.
- **SUSFS 2.1.0** is no longer built from 1.2 on. SUSFS 2.4.0 has been
  tested at length and has the full feature set.

## Supported ROMs

- **crDroid (the target ROM):** reVeniR is developed and tested on crDroid 10
  and 11 with the A15 builds and on crDroid 12 with the A16 builds. The
  crDroid 12.14 builds from 14 December 2026 on (the date in the ROM zip
  name) contain the ROM-side fixes from
  [Add-ons and modules](#add-ons-and-modules-optional) themselves.
- **Other AOSP ROMs** for the Mi 9 on Android 14 to 16 may work, most likely
  LineageOS and ROMs based on it, as crDroid is. They are not tested. If you
  try one, check the in-display fingerprint, double tap to wake, the refresh
  rate, charging, the camera, calls, Wi-Fi, Bluetooth and NFC, and please
  [report back](#reporting-a-problem).
- **MIUI is not supported.** Its display, fingerprint and thermal services
  rely on Xiaomi kernel interfaces that this kernel does not have.
- **Android 13 and older** are not tested.

## GApps on crDroid

Many problems that look like kernel bugs come from the GApps package:
Pixel-only parts that clash with crDroid, or Google services that have no
use on this phone. If your GApps package lets you choose its parts
(NikGapps does, through its config file), leave these out:

- **PixelLauncher:** takes over recents and gestures and gets in the way of
  the crDroid launcher. **GoogleWallpaper** is of no use without it.
- **PixelThemes, EmojiWallpaper and PixelWeather:** made for the Pixel
  launcher and UI. crDroid has its own theming.
- **CoreGo and the Go apps** (GoogleGo, AssistantGo, MapsGo, NavigationGo,
  GalleryGo, GmailGo): made for low-RAM Android Go phones. In NikGapps,
  `CoreGo=0` alone does not skip them; set each one to 0.
- **AICore:** Gemini Nano does not run on the Snapdragon 855. It only takes
  up space.
- **GooglePersonalSafety:** car crash detection only works on Pixel phones.

Keep **DeviceHealthServices**: adaptive brightness depends on it.

In NikGapps, also keep `GmsOptimization=0` (the default): with 1,
notifications can arrive late. Never set `ExtraFiles=0`: these are files
the install needs, not the Google Files app.

**Clean install order:** firmware if needed, crDroid, GApps before the
first boot, format data, reboot. Flash reVeniR after the first successful
boot.

## Installation

1. Install **KernelSU-Next manager v3.4.2**. This is the manager for all
   reVeniR builds.
2. Flash the zip in your recovery (OrangeFox, TWRP) or sideload it.
3. Reboot.
4. SUSFS builds only: install a susfs4ksu module that matches the SUSFS version
   of your build (for 2.4.0 the module must support v2.4.0).

The zips contain **no dtbo**, your current dtbo stays untouched.

Older managers will not work correctly: the SUSFS builds report KernelSU UAPI 5,
which manager v3.4.0 does not support.

## Add-ons and modules (optional)

A few problems on crDroid come from the ROM itself, from its dtbo or its
SELinux policy, so a kernel cannot fix them. These optional add-ons and
modules fix them on the ROM side. They are separate downloads on the
[releases page](https://github.com/b3zib3zi/kernel_xiaomi_cepheus/releases)
and work with any kernel, not only with reVeniR.

- **crDroid 12:** the crDroid 12.14 builds from 14 December 2026 on (the
  date in the ROM zip name) contain all of these fixes. With such a build
  you only need the 4000 mAh add-on if your phone has a 4000 mAh battery.
  If the crDroid fixes module is installed, remove it there. On older
  crDroid 12 builds, update the ROM instead.
- **crDroid 11** does not get these fixes in the ROM. The add-ons and
  modules below are made for it.

### dtbo add-ons

A dtbo add-on replaces the ROM's dtbo (the device tree overlay). Flash it in
your recovery or sideload it, like a kernel zip. A ROM update writes its own
dtbo again, so flash the add-on again after every ROM update. The add-ons
are made for the dtbo of **crDroid 11 and 12**, not for crDroid 10.

| Add-on | crDroid | What it does |
|---|---|---|
| **4000 mAh battery** (add-on 1.2) | 11, 12 | Tells the battery fuel gauge that the phone has a 4000 mAh replacement battery instead of the stock 3300 mAh (`qcom,nom-batt-capacity-mah`). Nothing else in the dtbo changes, so the thermal fix of the crDroid 12.14 builds from 14 December 2026 stays in place. It recognises the crDroid 11 dtbo, the dtbo of older crDroid 12 builds and the new one with the thermal fix, and writes the matching 4000 mAh version. |
| **Thermal fix** (add-on 1.1, 3300 or 4000 mAh) | 11 | Removes the two adc-tm errors at every boot (see [Known limitations](#known-limitations)): it adds the missing `wp_therm` channel, which then reports its temperature, and switches off the pm8150l temperature monitor, whose three inputs have no sensor on the Mi 9. One zip keeps the stock 3300 mAh battery setting, the other also sets 4000 mAh. |
| **Restore stock** (add-on 1.1) | 11 | Writes the original crDroid 11 dtbo back (3300 mAh). |

- Use a 4000 mAh zip only with a replacement battery of about 4000 mAh.
  With the original battery the percentage would be wrong.
- The installers only replace a dtbo they know, read it back after
  writing, and change nothing on any other dtbo. Add-on 1.1 knows the
  crDroid 11 stock dtbo, add-on 1.0 and its own dtbos. On crDroid 12, flash
  the ROM again to go back to its stock dtbo.

### KernelSU modules

The modules fix two things in the configuration of **crDroid 11**. Each one
is available on its own, and both come as one package. Install a module in
the KernelSU-Next manager (Modules, then Install) and reboot. Its
description in the manager then shows whether it is active. Removing a
module undoes its change after the next reboot.

| Module | What it fixes |
|---|---|
| **Light sensor** | The sensor service (`sscrpcd`) could not read the screen brightness, which the light sensor under the display uses (`apps_std_fopen_with_env failed with 0x2 for /sys/class/backlight/panel0-backlight/brightness`). crDroid's SELinux policy blocks the way to the file. The module adds one SELinux rule for the same access LineageOS allows. |
| **Kernel wakelocks** | Android's suspend service could not read eight kernel wakeup sources (NFC, touch, wireless charging, charge pump, Qnovo, audio codec). Their wakelocks were missing from the battery statistics, and logcat showed `Permission denied` for them, about 1200 lines a day in one log. The module gives them the `sysfs_wakeup` label at every boot, as LineageOS does. |
| **crDroid fixes** (package) | Both in one module. It replaces the single modules, which are removed at the next reboot. Its crDroid 12 parts step back by themselves on the builds from 14 December 2026, but remove the package there anyway: one of them changes how video thumbnails are made. |

crDroid 10 shows the same light sensor and wakelock errors and has the same
SELinux policy for them; the modules are not tested there yet.

## Display refresh rate (optional, not recommended)

> ⛔ **Not recommended.** Every rate above 60 Hz overclocks the display panel
> and runs it outside its specification. This can damage the panel. reVeniR
> stays at the stock 60 Hz unless you turn this on, and we recommend leaving
> it there. If you use it anyway, you do so at your own risk.

reVeniR runs the display at the stock **60 Hz** by default. If you still want
a higher rate, you can set it when you flash the kernel. Nothing is changed in
the dtbo, and going back to 60 Hz only takes another flash.

| Refresh rate | Display link clock |
|---|---|
| 60 Hz (default) | 1.103 GHz |
| 66 Hz | 1.21 GHz |
| 69 Hz | 1.265 GHz |
| 72 Hz | 1.32 GHz |
| 75 Hz | 1.375 GHz |
| 81 Hz | 1.485 GHz |
| 84 Hz | 1.54 GHz |
| 90 Hz | 1.65 GHz |

**Option 1: rename the zip.** Add the rate to the file name before flashing,
for example:

```
reVeniR-1.2-cepheus-A16-KSUN-3.4.2-20261214-69hz.zip
```

Allowed: `66hz`, `69hz`, `72hz`, `75hz`, `81hz`, `84hz`, `90hz` (or `69fps`
and so on). Use a lowercase `hz`: `69Hz` is not recognised.

**Option 2: a file on your phone.** Create `/sdcard/framerate_override`
containing only the number, e.g. `69`, then flash the zip with its normal
name. The setting is picked up again on every future kernel update.

The recovery log confirms the setting, e.g. `Setting 69 Hz refresh rate`.

**Check what is active:**

```sh
cat /sys/module/msm_drm/parameters/framerate_override
```

`0` means 60 Hz, `1` to `7` are the steps from 66 to 90 Hz. crDroid can also
show the current rate (Developer options → Show refresh rate).

**Back to 60 Hz:** flash the zip without a rate in its name and delete
`/sdcard/framerate_override` if you created it.

> ⚠️ If you use it anyway: the higher the rate, the further the panel runs
> beyond its specification. Stay at the lowest step you need. If the screen
> flickers, shows lines or stays black, reflash the zip without a rate in its
> name at once. A clean result in the
> [frame skipping test](https://www.testufo.com/frameskipping) (photo with about
> 1/10 s exposure, the boxes must be lit without gaps) only
> shows that no frames are lost. It does not show that the rate is safe for
> the panel. Higher rates also use a bit more battery.

## Anti-flicker (optional, off by default)

At low brightness the AMOLED panel of the Mi 9 dims by switching its pixels
on and off quickly (PWM). Some people notice this as flicker or eye strain.
reVeniR includes an anti-flicker mode (exposure adjustment) that works like
DC dimming: in the lower half of the brightness range the panel keeps the
brightness of the middle step, and the picture is darkened through the
display's colour correction instead.

It is **off by default**, and crDroid has no switch for it. To turn it on
until the next reboot:

```sh
su -c 'echo 1 > /sys/devices/platform/soc/soc:qcom,dsi-display-primary/msm_fb_ea_enable'
```

`echo 0` turns it off again, and `cat` on the same file shows whether it is
on (`1`) or off (`0`). Keep in mind:

- It uses the same colour correction as Night Light and colour modes, so
  these may not apply at low brightness while it is on.
- Dark greys and colours look less accurate at low brightness.
- While the fingerprint area lights up, the mode pauses and comes back
  afterwards.

In 1.2 the mode only touches the brightness while it is on, switching it
no longer races with brightness changes, and a jump from low to high
brightness no longer leaves the picture darkened.

## Features

### Base
- OpenELA LTS **4.14.357** merged into REVUELTO
- Built with **clang 19** and ThinLTO
- **GPU**: frequency/voltage table based on InfiniR, up to **765 MHz**
- **Scheduler**: CPU limits per app group (uclamp) with defaults tuned for
  the Mi 9, since 1.2 (see [Scheduler (uclamp)](#scheduler-uclamp))
- **Display**: optional refresh rate from 66 to 90 Hz, not recommended
  because it can damage the panel
  (see [Display refresh rate](#display-refresh-rate-optional-not-recommended))
- **Display**: optional anti-flicker mode at low brightness, off by default
  (see [Anti-flicker](#anti-flicker-optional-off-by-default))

### Root
- **KernelSU-Next legacy**, built into the kernel
- Manual hooks for non-GKI kernels, including the `sys_reboot` hook that ksud
  needs to talk to the driver

| Build | Kernel reports |
|---|---|
| root only | 33314 / `v3.4.0-legacy` |
| SUSFS 2.4.0 | 33322 / `v3.4.2-legacy-susfs`, UAPI 5 |

The tag `v3.4.0-legacy` comes from the legacy branch of KernelSU-Next.
The later fixes on that branch that matter for this kernel are included, and
manager v3.4.2 is the right one for all builds.

### SUSFS 2.4.0
A port of simonpunk's susfs4ksu v2.4.0 to this 4.14 tree, with every hook
adapted to the 4.14 code.

- sus_path, sus_mount, sus_kstat, sus_map, open_redirect
- uname and `/proc/cmdline` spoofing, priority UID filter, AVC log spoofing
- Unmounting is done by KernelSU-Next itself; try_umount is deprecated in
  SUSFS v2.4.0
- SUSFS kernel logging is off by default and can be switched on by the module

### Android 16 additions (A16 builds)
- `epoll_pwait2()`: Android 16's graphics stack needs it. Without it, apps
  spin in a retry loop and logcat fills with
  `epoll_wait error while waiting for buffer release. errno=38`
- `close_range()` (flags `0` and `CLOSE_RANGE_CLOEXEC`)
- A slim BPF backport (LPM-trie `MAP_GET_NEXT_KEY` and its fixes), the same
  approach as InfiniR A16

### Fixes and hardening
- Display (anti-flicker): fixed a memory leak on every brightness change
- Touch driver (fts_521): fixed a stack buffer overflow and an unbounded stack
  allocation in two debug interfaces
- WLAN: fixed a crash on firmware hang events
- Thermal driver: fewer lookups per poll, same throttling behaviour
- SLAB freelist randomization and hardening, SYN cookies, restricted perf events
- No debugfs, no tracing, no loadable modules, kallsyms off
- Since 1.1: 35 security and stability fixes for the Qualcomm drivers, USB
  and the kernel core, including CVE-2024-43047 in the DSP driver, plus
  five hardening fixes in the NPU driver and a leak fix in KernelSU-Next
  (see [What's new in 1.1](#whats-new-in-11))
- Since 1.1: writes into existing files on the internal storage no longer
  hang (FUSE)
- Since 1.1: a much cleaner kernel log
- Since 1.1: waking the phone by touch no longer sets off a burst of touch
  interrupts (fts_521)
- Since 1.2: the uclamp settings of the app groups reach the scheduler
  (see [What's new in 1.2](#whats-new-in-12))
- Since 1.2: idle CPU cores use the deep idle state again while the phone
  is awake
- Since 1.2: the interrupt balancer (SBalance) spreads busy interrupts over
  the cores again
- Since 1.2: the memory bus floors that the ROM's power HAL sets apply again
- Since 1.2: reclaim passes of the memory manager (MGLRU) that check no pages
  no longer make Simple LMK close apps
- Since 1.2: Simple LMK closes apps you can see or hear only after memory
  has been short for 2 seconds, and at most once every 2 seconds
- Since 1.2: ten MGLRU fixes and two small improvements from newer kernels
- Since 1.2: eight more MGLRU changes from newer kernels, which protect
  reused files and app code better and keep more apps cached
- Since 1.2: `/sys/class/rtc/rtc0/wakealarm` is available for a scheduled
  power-on
- Since 1.2: the RPMH mailbox no longer logs every busy retry as an error
- Since 1.2: charging with Quick Charge 3 or USB PD no longer floods the
  kernel log
- Since 1.2: the per-app CPU time files that Android's battery statistics
  read (`/proc/uid_time_in_state` and others) are available
- Since 1.2: the touch, speaker amplifier and ultrasound drivers no longer
  log routine lines on every screen on and off
- Since 1.2: the touch controller is reset only once when the screen turns on
- Since 1.2: the name of a wake-up source that stops sleep is recorded
  correctly, also when it contains `%`
- Since 1.2: the anti-flicker mode no longer changes the brightness while it
  is off, and no longer leaves the picture darkened after a jump to high
  brightness

## Known limitations

- **GPU undervolting is chip-dependent.** The GPU table runs most steps at
  lower voltages than stock. It was tested on a Mi 9 with speed bin 0, and
  how far a chip can be undervolted differs from phone to phone. If you see
  graphics glitches, freezes that recover after a few seconds, or reboots
  under GPU load, please report it with a log (see below).
- **Two adc-tm messages on crDroid 11 come from the ROM's dtbo.** Every
  boot logs
  `qcom,adc-tm: probe of c440000.qcom,spmi:qcom,pm8150b@2:adc_tm@3500 failed with error -22`
  and the same line for `pm8150l@4`. The ROM's dtbo points the two
  temperature monitors at ADC channels the Mi 9 does not define, so four
  sensors (wp_therm, cam_therm0, cam_therm1, pa_therm1) have no value.
  Nothing on the phone uses them and nothing is throttled because of it.
  The kernel zips do not ship a dtbo, so the optional thermal fix add-on
  for crDroid 11 fixes both messages instead (see
  [Add-ons and modules](#add-ons-and-modules-optional)). The pm8150l
  monitor stays off there: its three inputs have no sensor on the Mi 9
  (set up as in Xiaomi's own kernel, they read -40 °C). The crDroid 12.14
  builds from 14 December 2026 on fix the dtbo themselves.
- **Some crDroid 11 issues are on the ROM side.** The light sensor cannot
  read the screen brightness, and eight kernel wakelocks are missing from
  the battery statistics. Optional KernelSU modules fix them (see
  [Add-ons and modules](#add-ons-and-modules-optional)). crDroid 12 fixes
  these in its builds from 14 December 2026 on.
- **SUSFS 2.4.0 is the newer port.** Not included: the experimental SELinux
  hiding of SUSFS (KernelSU-Next's own selinux_hide is used instead) and the
  kallsyms filter (kallsyms is off anyway). open_redirect does not work on
  FUSE paths such as `/sdcard`.
- **Display overclocking is not recommended.** Rates above 60 Hz run the
  panel outside its specification and can damage it. They may also skip
  frames or flicker on some phones. 60 Hz stays the default.
- **No debugfs.** Apps that read kernel wakelocks from debugfs (e.g.
  BetterBatteryStats) cannot show them. App wakelocks are still visible.
- **Spectre branch-predictor hardening is off** in favour of performance.

## Reporting a problem

Please include:

1. The exact zip name you flashed (the kernel log names it too:
   `dmesg | grep reVeniR`)
2. Your ROM and its version
3. Your modules (SUSFS module, Zygisk, others)
4. What happened and how often
5. Logs taken right after the problem, before you reboot. Please send the
   full files, not only lines filtered for "error" or "fail": a GPU hang, for
   example, contains neither word.

```sh
su -c 'dmesg > /sdcard/Download/dmesg.txt'
su -c 'logcat -d > /sdcard/Download/logcat.txt'
```

Keep the quotes as shown. Without them only `dmesg` runs as root and your
terminal app writes the file itself, which often fails on `/sdcard`.
`logcat` without `su` only shows the logs of the terminal app.

After an unexpected reboot, run this first, before you turn the phone off or
reboot again. It holds the log of the previous boot (it is empty if the phone
was switched off before):

```sh
su -c 'cat /proc/last_kmsg > /sdcard/Download/last_kmsg.txt'
```

## Building from source

Each branch has a self-contained `build.sh`.

Requirements (Ubuntu 24.04 example):

```sh
sudo apt install clang-19 lld-19 llvm-19 flex bison bc libssl-dev zip \
    binutils-aarch64-linux-gnu gcc-arm-linux-gnueabi
```

Build:

```sh
git clone -b revenir-1.2-a16 https://github.com/b3zib3zi/kernel_xiaomi_cepheus
cd kernel_xiaomi_cepheus
./build.sh
```

- The script fetches the matching KernelSU-Next commit and applies the
  patches of the branch: `KernelSU-Next-susfs-<version>-uapi5.patch` on the
  SUSFS branches, `KernelSU-Next-file-wrapper-leak.patch` on the root-only
  branches, and `KernelSU-Next-quiet-logs.patch` on all
  branches. It applies each patch only once. If a
  `KernelSU-Next/` folder already exists at another commit, with a different
  patch, or with any other local change, the script stops and asks you to
  remove it. It never resets or deletes the folder itself.
- The script builds SELinux and KernelSU-Next before the rest of the kernel.
  KernelSU-Next edits a few kernel files when it is built; this way the
  whole kernel is compiled against the edited files, as in the release
  builds.
- Set `ANYKERNEL_DIR` to an AnyKernel3 template to get a flashable zip;
  without it you get `out/arch/arm64/boot/Image.gz-dtb`.
- `/proc/config.gz` on the phone contains a fixed stock-style configuration,
  not the one the kernel was built with. The real configuration is
  `arch/arm64/configs/cepheus_defconfig`.

## Credits

reVeniR only exists because of the work of others. Thank you to:

- **balgxmr** for REVUELTO, the base of this tree
- **raystef66** for InfiniR: the GPU frequency/voltage table and the SUSFS
  2.1.0 port for cepheus
- **Niviann** for the cepheus bringup and **kondors1995** for SOVIET-STAR,
  which REVUELTO builds on
- **simonpunk** for SUSFS (susfs4ksu)
- **sidex15** for the SUSFS backports to older kernels and the KernelSU-Next
  legacy SUSFS glue
- **rifsxd** and the KernelSU-Next team, **tiann** for the original KernelSU
- **backslashxx** for the manual hooks and backports for non-GKI kernels,
  **ShevT** for the devpts fix
- the **OpenELA** project for keeping the 4.14 LTS kernel alive
- the **LineageOS** sm8150 maintainers (xiaomi-sm8150-devs), whose kernel the
  1.1 security fixes are taken from, and the Qualcomm engineers who wrote them
- the upstream Linux developers whose patches are backported here
- **osm0sis** for AnyKernel3
- everyone who tested the builds and reported back

## License

The Linux kernel is licensed under the GNU General Public License v2.0.
See [COPYING](COPYING).

The original kernel README is still in place; see
[Documentation/admin-guide/README.rst](Documentation/admin-guide/README.rst).
