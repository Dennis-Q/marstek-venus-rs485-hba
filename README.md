# Home Battery Assistant (HBA) — v4.10.1-r28

A native Home Assistant replacement for the Node-RED battery control flows in
[gitcodebob/marstek-venus-rs485-node-red](https://github.com/gitcodebob/marstek-venus-rs485-node-red).
Same strategies, same logic, same dashboard — no Node-RED required.

> **Use at your own risk.** This project controls hardware that charges and discharges
> batteries. Misconfiguration can cause unexpected behaviour. Always verify your setup
> and monitor the first few cycles. No warranty is provided.

---

## Credits and donations

**All credit for the battery control strategies goes to [gitcodebob](https://github.com/gitcodebob)**
for designing and building the original
[marstek-venus-rs485-node-red](https://github.com/gitcodebob/marstek-venus-rs485-node-red)
project — the strategies, PID algorithm, dashboard design, and overall approach all originate
there. This project would not exist without it.

**Credit for the Marstek Modbus integration goes to [fonske](https://github.com/fonske)**
for the [MarstekVenusV3-modbus-TCP-IP](https://github.com/fonske/MarstekVenusV3-modbus-TCP-IP)
project. The `marstek_m*.yaml` files in this repository are based directly on his work.

If you find this useful, please **donate to the original projects**, not here.
Donation links are on their respective repository pages.

HBA was developed with support of [Claude](https://claude.ai) by Anthropic.

---

## What this is

HBA's primary goal is to make Marstek battery control accessible without Node-RED — just Home
Assistant, no extra runtime required. It replaces the Node-RED flows from the original project
with native HA automations and scripts, keeping the same strategies, logic, and feature set.

Most documentation written for the original project also applies here — the strategies,
settings, and PID parameters work the same way. The original documentation lives at
**[docs.homebatterycontrol.com](https://docs.homebatterycontrol.com)** and is the primary
reference for strategies, PID tuning, and advanced features.

📃 **[HBA Release Notes](RELEASE_NOTES.md)** — what changed between HBA releases.

HBA aims to stay reasonably aligned with the original project as it evolves, but this is a
best-effort goal — it started as an experiment, and maintenance depends on available time.

---

## How it differs from HBC

The most significant difference is the Node-RED dependency — HBA replaces Node-RED flows
with native HA automations and scripts. The strategies, PID algorithm, and overall logic
are direct ports of HBC. State that HBC stores in Node-RED context (and loses on restart)
is stored in HA helpers and survives restarts. HBA also adds features that made sense in
the HA context and were not possible in Node-RED.

For a full breakdown — including PID behaviour differences, feature additions, dashboard
changes, and known gaps — see **[DIFFERENCES.md](DIFFERENCES.md)**.

---

## For existing HBC users

HBA is designed to be installed **alongside HBC** on the same HA instance — you do not
have to choose one or commit to switching. Try HBA while HBC remains installed; switch
back at any point with one button.

### Your existing config is compatible

**Marstek battery files** — HBA uses the same fonske-based entity IDs as HBC
(`select.marstek_m1_forcible_charge_discharge`, `number.marstek_m1_forcible_charge_power`,
etc.). If your Marstek files are already working with HBC, they work with HBA without
any changes to those files.

**P1 meter sensor** — HBC's `house_battery_control_config.yaml` already defines
`sensor.p1_meter_power`. HBA reads that same entity — no changes to `hba_config.yaml`
needed while HBC is installed. `hba_config.yaml` only becomes relevant if you later
decide to remove HBC, at which point you would migrate your sensor definition there.

**Helper entities** — all HBA helpers use the `hba_` prefix; they do not collide with
HBC's `hbc_` entities. Both sets can exist in HA simultaneously.

### PID values from HBC do not transfer directly

HBA's PID controller runs on every P1 update with no additional cycle skipping (beyond
the 15 W deadband). HBC has an "operational thresholds" gate that skips the PID cycle
when P1 changes less than 20 W and less than 2% from the previous reading — so HBC
runs the integrator less frequently during stable periods.

With the same Ki, HBA accumulates I-term faster than HBC. If you migrate your HBC PID
values directly you may find the system feels more aggressive, particularly the
I-term. **Start with a lower Ki than you used in HBC** and tune from there.

**P1 update rate matters:** DSMR 5.0 meters update every 1 s; older meters may update
every 3–10 s. HBA runs at whatever rate the P1 sensor updates — with a slower meter
the I-term accumulates proportionally slower, so the system is more conservative: the presets
stay stable but settle more slowly (on a 5–10 s meter, start with `Responsive`; see DEFAULTS.md).
The Ki warning above is most relevant for 1 s meters; at slower rates HBA and HBC
behave more similarly.

> ⚠️ **PID values from the Node-RED HBC project are not transferable to HBA.** HBC gates its
> PID behind a rate limiter (it runs only when grid power moved **>20 W *and* >2 %**, with a
> cooldown after a slow cycle); HBA runs the PID on **every** P1 update, subject only to a
> 15 W deadband. The integrator accumulates far more often here, so the same Ki is
> dramatically more aggressive in HBA. The former "Regular (original HBC)" preset has been
> removed for this reason.

The everyday presets are **Very safe / Safe / Regular / Responsive**. They share Kp 0.35,
Kd 0.1 and the damping settings, and differ **only in Ki**, because Kp 0.35 is a *measured*
optimum — swept on production and bracketed on both sides, it is the cheapest per disturbance,
so there is nothing to gain by varying it. A fresh install starts on **Very safe**; **Regular**
(Ki 0.30) is the validated preset to switch to once the batteries respond
(measured on production: 137 W residual 8 s after a 2.25 kW step, against 410 W at Ki 0.22).
**Responsive** (Ki 0.40) is faster and a little cheaper per load step, but overshoots on large
steps and jitters around solar balance — see the trade-off in DEFAULTS.md.

A fifth preset, **Low peak (grid limit)**, is Safe (Ki 0.22) with output damping removed: ~−10 % on the
instantaneous peak at no extra cost, for installs with a hard fuse or connection limit. It does
*not* help with a capacity tariff billed on 15-minute averages — use `power_limit_import`.

See [DEFAULTS.md](DEFAULTS.md) for the full table, the measurements and the loop-period caveat.

### Switching between HBA and HBC

The HBA dashboard has a coexistence panel (in Advanced Settings) with two buttons:

- **Take control** — stops the Node-RED addon, disables HBC's automations, enables HBA
- **Yield to HBC** — disables HBA, starts Node-RED, re-enables HBC's automations

A conflict guard fires automatically if both systems end up in Full control at the same
time, disabling HBA and creating a persistent notification.

> ⚠️ The Take control / Yield to HBC buttons start and stop the Node-RED **addon**. If
> you have Node-RED flows unrelated to battery control, they are also affected. Check
> before using.

For full details see [Running HBA alongside HBC](#running-hba-alongside-hbc) below.

---

## Requirements

**Required**

- Home Assistant 2025.1 or newer (tested on 2026.5.1)
- Marstek Venus E battery with Modbus TCP (direct Ethernet, port 502)
  — tested on V3; V1 and V2 are expected to work but have not been verified

**Optional**

- **Solar forecast integration** — for the solar forecast charge goal, the Planned strategy and
  Solar-aware. The charge goal only needs sensors with the estimated energy for today and
  tomorrow (in kWh), so any forecast integration with such sensors works there. **Planned and
  Solar-aware need [Solcast PV Forecast](https://github.com/BJReplay/ha-solcast-solar)**: they
  read its half-hourly `detailedForecast` attribute, which other integrations (Forecast.Solar,
  Open-Meteo Solar Forecast) do not provide in that form. An integration that only feeds the
  Energy dashboard is not enough: templates cannot read that forecast. Entity IDs are
  configurable in Advanced Settings. When not configured, forecast is treated as 0 kWh and the
  charge goal charges the full battery capacity from the grid.
- **Energy price integration** — for the Dynamic pricing strategy. Currently
  **[Frank Energie](https://github.com/HiDiHo01/home-assistant-frank_energie) only**;
  other providers are planned. No HACS Cheapest Energy Hours needed. See
  **[docs.homebatterycontrol.com/05-setup-dynamic](https://docs.homebatterycontrol.com/05-setup-dynamic)**
  for how the strategy works.

---

## Installation

### Step 1 — Prerequisites: HA running, batteries visible via Modbus

The goal of this step is to have Home Assistant running with your Marstek batteries
accessible as entities. The
**[HBC Getting Started guide](https://docs.homebatterycontrol.com/01-getting-started)**
covers hardware connection, Modbus setup, and the HA integration in full. Follow it
up to — but not including — the Node-RED installation step.

### Step 2 — Install packages and dashboard

**Option A — Install script** (recommended)

From your HA config directory (`/config`), run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Dennis-Q/marstek-venus-rs485-hba/main/install.sh)
```

The script downloads all HBA files, skips files you have already configured (P1 sensor, battery IPs), asks whether to include the HBC coexistence file, and warns if `configuration.yaml` needs updating. Run it again at any time to update to the latest version.

> **Tip:** The [SSH & Web Terminal add-on](https://github.com/hassio-addons/addon-ssh) gives you a terminal on your HA instance. Run the command above from `/config`.

To install a specific version: `HBA_VERSION=v4.10.1-r28 bash <(curl -fsSL ...)`

**Option B — Manual**

Copy the `packages/hba/` directory (keep it as `packages/hba/` under your HA config root) and `lovelace/battery_assistant.yaml`, then add to `configuration.yaml`:

```yaml
homeassistant:
  packages: !include_dir_named packages
```

> **Which files to edit:** only `packages/hba/hba_config.yaml` (Step 3) and the
> `packages/hba/marstek_m*.yaml` battery files (Step 4). All other `hba_*.yaml` files
> work without modification. `hba_hbc_coexistence.yaml` can be skipped on
> a clean install with no HBC — it polls the Supervisor API every 10 s for
> the Node-RED addon, which is unnecessary overhead if Node-RED is not
> installed. Include it if you have or previously had HBC
> (see [Running alongside HBC](#running-hba-alongside-hbc)).
> The installer handles this: it installs the file when it finds HBC (its package files in `packages/`, or its
> flows in Node-RED's `flows.json`), asks otherwise, and remembers a "no" in `packages/hba/.no_hbc`.

### Step 3 — Configure your grid power sensor

Edit `packages/hba/hba_config.yaml` to define `sensor.p1_meter_power` for your setup.
Your copy is never overwritten on updates; the installer keeps the latest examples next to it
in `hba_config.yaml.example` to copy from.
The file ships with commented examples. The sensor must be **positive when importing**
from the grid and negative when exporting. Keep the `availability:` line of the example: it makes
the sensor unavailable when the meter is, where it would otherwise read 0 W. When the meter gives
no reading for a minute HBA stops the batteries and notifies (*P1 meter lost*), and continues by
itself at the first reading. Entity names depend on your DSMR reader —
check **Developer Tools → States** to find the correct ones.

Optional: for **Charge alongside EV** with the car first, also define the per-phase grid power
`sensor.p1_meter_power_l1/_l2/_l3` (and optionally `sensor.p1_meter_voltage_l1/_l2/_l3`) —
EXAMPLE 3 in the same file. Only the phases your batteries are on are needed.

### Step 4 — Set battery IPs

Edit each `packages/hba/marstek_m*.yaml` for the batteries you have and replace the
placeholder IP with the actual IP of that battery. Only configure the files for
batteries you physically have; unused files can be left as-is or deleted.

### Step 5 — Restart Home Assistant

Restart HA (or **Developer Tools → YAML → Reload All YAML**) to load the packages.

### Step 6 — Load the dashboard

The dashboard YAML is at `lovelace/battery_assistant.yaml`.

**Option A — YAML dashboard** (requires file access to the HA config)

Add to `configuration.yaml`:

```yaml
lovelace:
  dashboards:
    home-battery-assistant:
      mode: yaml
      title: Home Battery Assistant
      icon: mdi:home-battery
      filename: lovelace/battery_assistant.yaml
```

**Option B — Copy-paste** (no file system access required)

In HA, create a new dashboard and set its URL to **`home-battery-assistant`**
(Settings → Dashboards → Add dashboard → URL field). Then open the raw YAML editor
and paste the contents of `lovelace/battery_assistant.yaml`.

> The slug must be `home-battery-assistant` — the dashboard contains hard-coded
> navigation links to `/home-battery-assistant/...` that break if a different slug
> is used.

### Step 7 — Run onboarding

Open the Home Battery Assistant dashboard. The built-in onboarding wizard walks you
through battery count, verifies Modbus connectivity for each battery, and runs
`script.hba_apply_defaults` to set all helpers to sensible starting values —
no manual helper editing required.

---

## HBA-specific topics

### Package file reference

| File(s) | Purpose | Edit? |
|---|---|---|
| `hba_config.yaml` | Grid power sensor (`sensor.p1_meter_power`) | **Yes** — required |
| `hba_config.yaml.example` | Latest version of the template with all examples (incl. the ADVANCED ones) — refreshed on every install / update, never loaded by HA | No — copy from it |
| `marstek_m1–6_modbus_tcp.yaml` | Modbus hub + all sensors per battery | IPs only |
| `hba_helpers.yaml` | All input helpers and aggregate sensors | No |
| `hba_strategies_core.yaml` | Control loop, PID controller, strategy dispatch | No |
| `hba_strategy_*.yaml` (7 files) | Individual strategy scripts (incl. `hba_strategy_planned.yaml`: the Planned strategy and the house-load profile) | No |
| `hba_notifications.yaml` | All notifications (each with a dashboard banner and a "resolved" message) | No |
| `hba_savings.yaml` | Savings sensors (what the batteries saved, in EUR) | No |
| `hba_presence.yaml` | Labs: presence per floor (off by default) | No |
| `hba_hbc_coexistence.yaml` | HBC coexistence controls | No — skip on clean install without HBC |

All default values for helpers are documented in [DEFAULTS.md](DEFAULTS.md).

### Marstek battery files

The `marstek_m*.yaml` files are built from
[fonske's MarstekVenusV3-modbus-TCP-IP](https://github.com/fonske/MarstekVenusV3-modbus-TCP-IP)
originals. All entity IDs are unchanged and the files are compatible with HBC.
**You can use fonske's files directly** if you prefer — HBA works fine with them.

The files differ from fonske's in a few small ways:
- `service:` → `action:` throughout (required for HA 2026.x)
- Bug fix: corrected a missing entity prefix in the `charge_to_soc` state template
- An `availability:` condition on the template `select` entities: m2–m6 on all of them
  (battery count), m1 only on RS485 control mode (register readable)
- Hub `timeout: 5` (was 20): a battery that stops answering holds up the others four times shorter
- 24 slow registers (cell voltages, Wi-Fi / cloud state, monthly counters, total energy) are read
  every 5 minutes instead of every 30 seconds, so commands wait less behind the reads
- The three BMS limit registers (charge voltage, charge and discharge current) are read every
  60 seconds instead of 90, so HBA follows the BMS sooner when it cuts the charge near full
- The BMS discharge current limit (35112) reads with scale 0.1 like the charge current limit (it
  showed a tenth of the real value)

The installer never overwrites a battery file (it holds your battery's IP address), so it checks
them at every install and warns: HBA's own files are compared with the release (a differing one
gets the new version next to it as `…yaml.new`, to copy the IP address into), other Marstek Modbus
files anywhere under `packages/` are checked for the last two points, and two files with the same
name under `packages/` are reported (Home Assistant loads only one of them).

The battery-count condition prevents HA from polling batteries that are not configured.
Without it, setting `hba_battery_count` to 1 still causes the Modbus hub to poll
batteries 2–6 on every scan interval, fail, and fill your logs with connection errors.

`marstek_m4–m6_modbus_tcp.yaml` are generated from fonske's m2 structure (fonske does
not publish m4–m6) with the battery number substituted throughout.

**Tested hardware:** Venus E V3 via TCP Modbus. V1 and V2 are expected to work but
have not been verified.

### Running HBA alongside HBC

HBA is designed to coexist with HBC on the same HA instance. The package
`hba_hbc_coexistence.yaml` handles detection and handoff:

- **"Take control" button** — disables HBC's HA automations, stops the Node-RED addon,
  then activates HBA in Full control mode.
- **"Yield to HBC" button** — disables HBA, starts Node-RED, then re-enables HBC's
  HA automations.

> ⚠️ **Warning:** These scripts start and stop the Node-RED addon via the Supervisor API.
> If you have other Node-RED flows unrelated to battery control, **they will also be
> affected**. Check your Node-RED flows before using these buttons.

A conflict guard fires automatically if both systems are detected running in Full control
at the same time — it disables HBA and creates a persistent HA notification so you can
recover cleanly.

The handoff uses the Node-RED addon slug `a0d7b954_nodered` (the standard HAOS slug) while
`input_text.hba_hbc_nodered_addon_slug` is empty. If your Node-RED addon uses a different slug,
enter it there in Advanced Settings.

### Battery Assisted EV Charging

Battery assist discharges batteries during a configured time window to direct that capacity
to an EV charger — useful when you have excess battery reserves and want to maximize EV
charge before the car is needed.

Configure it in **Advanced Settings → Battery Assisted EV Charging**:

- Enable the toggle and set a start/end time window
- Set a minimum SoC floor — assist stops automatically when average battery SoC drops below it
- `binary_sensor.hba_battery_assist_active` is the live gate: create an automation triggered
  by it turning **on** (start charging) and **off** (stop charging). With the EV project,
  `binary_sensor.hba_ev_assist` does this: set **Follow assisted** on there

The overflow guard (`binary_sensor.hba_grid_exporting_sustained`) watches for sustained
export >1 kW with batteries discharging. If triggered, assist temporarily falls back to
self-consumption to prevent unnecessary grid feed-in.

### Charge alongside EV

An option of **Strategy during EV charge** (EV Charge view). While the car charges, your normal
strategy keeps deciding whether the batteries charge (e.g. a cheap hour) instead of being
replaced, but they never discharge into the car. Below **Batteries first below** (kWh of usable
energy, e.g. your night reserve) the batteries charge at full power and the charger's own load
balancing slows the car; above it the car keeps its speed and the batteries only use the room
under a per-phase current limit. Needs an EV charger whose load balancing measures the whole
connection, the phase of each battery (Advanced settings) and the per-phase grid power sensors
(see Step 3).

Set the phase as your **P1 meter** numbers it — that can differ from the labels in the meter
cupboard. To check: let one battery charge or discharge at a steady power with the others idle;
only that phase's `sensor.p1_meter_power_lX` should move by about that amount.

Optionally define the charger's power (`sensor.ev_charger_power`, or per grid phase — EXAMPLE 4/5
in `hba_config.yaml`): HBA then keeps the room the car needs to reach its max current free, so a
car that the charger's load balancing throttled goes straight back to full speed.

With an EV controller that charges the car from solar surplus, point it at
`binary_sensor.hba_batteries_before_ev` (on while the batteries come first, also before the car
starts). [ha-smart-ev-charging](https://github.com/Dennis-Q/ha-smart-ev-charging) uses it as
*Home battery priority entity*: the surplus the batteries take then stays with the batteries
instead of being counted as available for the car.

### Power groups

Batteries whose combined power must stay within one limit — a shared breaker, a limit per phase,
or plug-in batteries that together keep to the 800 W guideline — go in group A, B or C
(Advanced settings, per battery). HBA then writes their max charge / max discharge registers so
a group never adds up to more than its max power; each battery keeps its own limits on top.
*Follow battery order* (default: the battery HBA uses first gets as much as it can; it hands
over once another is 5 % further along), *Equal* or
*One at a time*; a full battery hands its charge share to the others, an empty one its
discharge share. A **main fuse limit per phase** (same section) keeps each phase below a
current in every strategy, for charging and discharging (needs the per-phase P1 sensors).
**Share BMS shortfall** (experimental, default off): when a battery's BMS allows less than its own
limit — cold cells (e.g. 30 A, about 1.6 kW, between 5 and 10 °C) or nearly full / empty — it
counts at what the BMS allows, so the rest of the group's power goes to the other batteries.
**Use at your own risk:** it is a software limit, not electrical protection —
always have an electrician check your installation.

### Battery maintenance

**Maintenance mode** (Advanced settings, *Battery maintenance*, default off): for a battery that support
is looking into. Switch RS485 off on that battery in the Marstek app; HBA then leaves it alone — it does
not switch RS485 back on, sends it no commands and no limit writes, and in a power group keeps its own
limits reserved for it. A banner shows while the mode is on. Switch it off when the maintenance is done:
HBA switches RS485 back on at once.

### HBC-based dashboard

`lovelace/battery_assistant.yaml` is the HBA dashboard, with all of HBA's views (Planned, Car / EV,
Savings, Insights with the decision log, Labs). Until 2026-12-09 it was the preview dashboard
(`/hba-preview/`). The dashboard that used to be the main one, kept close to Home Battery Control's
layout for users switching over, is still downloaded as `lovelace/battery_assistant_hbc.yaml`. It lacks
most HBA features, and says so at the top. It only appears once registered:

```yaml
lovelace:
  dashboards:
    hba-hbc:
      mode: yaml
      title: HBA (HBC based)
      icon: mdi:battery-charging
      show_in_sidebar: true
      filename: lovelace/battery_assistant_hbc.yaml
```

(Add the `hba-hbc:` entry under your existing `lovelace: dashboards:`; restart Home Assistant. The URL must
be `hba-hbc`: its links point there.)

**Had the preview registered?** `lovelace/battery_assistant_preview.yaml` is no longer updated (the installer
reminds you). Remove its `hba-preview:` entry and delete the file.

### HBA dev dashboard

`lovelace/hba_dev.yaml` is a preview of the next HBA dashboard: the same views, plus a *Level* badge (Basic /
Advanced / Pro / Debug: which cards show), a *Help* badge for the long explanations, and a *Most used* view. The
installer adds it (with its two settings, `packages/hba/hba_dev_dashboard.yaml`) when you install the `dev` branch;
a release only updates it when it is already there. It only appears once registered under your existing `lovelace: dashboards:` (then restart; the URL must be `hba-dev`):

```yaml
    hba-dev:
      mode: yaml
      title: HBA dev
      icon: mdi:home-battery-outline
      show_in_sidebar: true
      filename: lovelace/hba_dev.yaml
```

### Why is charging limited?

`sensor.hba_charge_limit_source` and `sensor.hba_discharge_limit_source` name what limits the
batteries right now — a power group, an own limit, the BMS, slow charge, the main fuse or the
car on a phase, or batteries that are full, empty or offline (*Not limited* when nothing does).
The Insights view shows the most each battery could charge and discharge now and why
(`sensor.hba_limits_now`). When the batteries actually run at the main fuse limit, the car's
room or the BMS limit, the Overview says so in an info line.

### Dynamic pricing

One algorithm — Extreme-Pair Matching, a faithful port of HBC's Dynamic strategy (HBC
removed its contiguous-window v1 in v4.11.0, and so has HBA). Price source: Frank Energie
only for now. See
**[docs.homebatterycontrol.com/05-setup-dynamic](https://docs.homebatterycontrol.com/05-setup-dynamic)**
for a full description of how they work and how to configure them.

**HBA-specific:** the Frank Energie sensor entity ID is configurable in the dashboard
under Advanced Settings (default matches HBC:
`sensor.frank_energie_prijzen_gemiddelde_elektriciteitsprijs_alle_uren_all_in`).
If your integration uses English entity names or you prefer a different price basis,
update the entity ID there — for example:
- `sensor.frank_energie_prices_average_electricity_price_all_hours_all_in` (English, all-in)
- `sensor.frank_energie_prices_current_electricity_market_price` (English, market price ex taxes)

**When the price source drops out** (Frank Energie unavailable, no prices), HBA keeps the prices it
already knew for today and tomorrow, so Dynamic and Planned run on until those hours end. A banner
shows while prices are missing, and after an hour a notification (resolved when they are back).

### Planned strategy

**HBA-only, preview.** *Planned* plans per price slot over all known prices (today, and
tomorrow once published) in time order: charge in cheap hours for a later, dearer hour, sell at the
peaks, and in between Self-consumption, Charge PV, Zero import or Full stop — whichever costs least.
Unlike Dynamic it knows a battery must be charged before it can sell, so it can plan "sell tonight →
charge at night → sell tomorrow morning".

- It simulates the batteries (stored energy, max power incl. power groups, the measured round-trip
  efficiency), the house (use per hour of the day, see below) and the sun (Solcast per half hour).
- Charge and Sell can be partial: the plan may charge up to or sell down to any energy level in between
  (e.g. keep enough for the hour after the peak when buying then costs more than selling now earns).
  The levels are the **energy step** setting (0 = auto: usable energy ÷ 20; finest usable ÷ 40, which
  doubles the calculation time to about 1 s).
- With the EV project connected (*Car plan input*), the plan picks the car's cheapest hours before departure
  below its max price, and leaves room for tomorrow's sun on days the car is home.
- **BMS limits (Venus E 3.0):** the plan uses the battery's own BMS tables (charge and discharge current by
  temperature of the warmest cell and SoC, read from BMS firmware 115). Example: at 10-15 °C a battery
  charges at 70 A up to 70 % SoC and at 30 A above; below 5 °C at 10 A, below 0 °C at 5 A. Each energy
  level of the plan gets the power the BMS allows there, so a charge slows down where the battery will;
  later hours keep today's temperature, unless the experimental prediction below is on. The running hour uses
  what the batteries can do now.
- **Cold batteries, predicted cell temperature (experimental, off by default):** for batteries in a cold room
  (garage, shed). Set *Battery room temperature sensor* (Planned view, Cold batteries) and the plan follows each
  battery's warmest cell per hour and per stored energy: cooling toward the room (time constant ~5.4 h) and
  about +3.8 °C per kWh it charged since the lowest point of the plan (measured on one install, four Venus E
  3.0 in a garage). Each hour gets the BMS limit it expects at each energy level, so on a cold night the plan
  knows charging speeds up once the batteries have taken some energy, and only counts warmth from charging it
  plans itself. Empty = off, no extra calculation. Insights → *Cold batteries per hour*: per hour the expected
  warmest cell, the max charge power and what charging before the cheapest Charge hour costs extra.
- **Car hours next to charging batteries** (*Car hours with charging batteries*, EV Charge view): up to the
  car's Minimum the car always goes first (full power, the batteries take the phase room it leaves).
  Above Minimum, **Auto** (default) decides per hour: in the car hours where the batteries charge from the
  grid next to the car, it also works out **Balance** (the batteries leave the car its 6 A minimum, a 1-phase
  car 1.4 kW, so the charger slows the car instead of pausing it) and uses it when the whole plan gets
  at least 5 cents cheaper; once chosen, Balance stays until Car first is 5 cents cheaper, so a near-tie
  does not switch the car's charging rate at every new plan. **Car first** = the car first in every hour. A large house load on a
  battery phase can still pause the car for a moment in a Balance hour. In the first 2 minutes of a car
  hour, until the car charges, the batteries already leave it its room, so the charger can start it. With
  Car first, the Balance plan
  and the *No car* comparison are only worked out while Insights mode is on (each is one more full
  calculation).
- **Charge the car from the batteries** (switch, default off, preview): a plan action *Car* (🔋→🚗) gives
  the car battery energy when a kWh is worth more there than sold, used in the house or kept — worth the
  price of the grid car hour it replaces, or, above those hours up to *Leftover*, the max price for a car
  whose charging is compensated (EV project, per car) and else the cheapest known price. It runs through
  the Timed EV charge push at the house's expected use + the car's charge power and stops when the
  charger's energy meter says the car has that hour's kWh. Settings: *ends before departure* (hours) and
  *latest plug-in time* (an expected car).
- **Ask before Normal** (switch, default off): a phone question with buttons (charge Normal tonight or not,
  is the car leaving) right after the car is plugged in, at any time of day — as soon as the plan has the car, a second or two —
  and at the EV project's reminder time (default 20:00) when it did not ask yet that day. No answer = it
  charges.
- Charge and Sell run to the energy the plan expects at the end of the hour. Charge uses the power the
  hour needs, rounded up to whole batteries, so a small target runs on one battery. Sell is spread over the
  hour when full power is not needed, never below the minimum start power (200 W), and always covers the
  whole house (an oven on during a spread-out Sell is not imported). Once Sell reached its target early,
  the battery keeps covering the house for the rest of the hour unless the energy left is worth more
  where the plan uses it next.
- What the stored energy cost is tracked in a ledger from what actually went in (grid charging at the buy
  price, sun at the sell price), so the profit per kWh reflects what you really paid.
- Re-plans every hour, on new prices or a new forecast, on a setting change, when the stored
  energy drifts from the plan, when the car is plugged in or out (at once), and when the car reaches its
  Minimum, Normal or Leftover (within 5 minutes; the batteries then get the car's room).
- **Decision log:** every decision of Planned is one line in HA's Logbook (*HBA Planned*, on the entity
  `sensor.hba_decision_log`; also the **Decisions** card at the top of Insights in the preview dashboard): why it re-planned and what changed (new solar forecast with the
  old and new kWh, new prices, the car, the latest plug-in time for battery to car passing without the car, the stored energy off the plan, Charge / Sell done), the running
  and the next hour as now planned with what they were before, and each change of what runs ("Runs
  Planned → Charge done → Full stop"). A re-plan is written when the running or next hour changes, or always
  for a settings change, Charge / Sell done and a car choice (plugged in / out, next departure, Normal from
  the grid, departure time; then ending in "no change" when the running and next hour stay the same); a
  settings change names the setting with its old and new value, e.g.
  "settings changed (Planned: efficiency: 85 → 80)"; car SoC steps only when they change those hours. Also: each answer to the car
  question ("Car question answered: Not leaving (Next departure)") and a car choice going back to Auto
  after its departure. With the cold battery prediction on, a Charge that starts with cold cells while a
  cheaper Charge hour with more charge power follows adds what charging now costs extra ("... Costs +€0.03
  (€0.017/kWh) vs charging at 05:00."). Only while Planned is the strategy; kept as long as the recorder keeps
  its history.
- **BMS limit log** (any strategy): a Logbook line *HBA BMS* (on `sensor.hba_decision_log`) when a
  battery's BMS starts or stops limiting its charge or discharge power, after the level has held 2 minutes,
  e.g. "M3 discharge limited by the BMS: 40 A, about 2.1 kW (own limit 2.5 kW) (was 100 A). Warmest cell
  5.2 °C, SoC 25 %." Levels above the battery's own limit write nothing.
- **Power limit log** (any strategy): a line *HBA Limits* when the batteries start or stop running at the
  main fuse, car first, Balance or BMS limit (the Overview's "limited" line), with what they can do and,
  with Planned in a Charge / Sell / Car hour, the power the plan counted on.
- Settings: wear cost per kWh (default 0; counts on Sell / Charge cycles, not against covering the house), a reserve for unexpected loads, a separate sell-price
  sensor + deduction, a minimum advantage of selling (only sell from the battery when it beats keeping
  the energy by at least this much per kWh), and switches to leave out grid charging, Sell, Self-consumption or
  Zero import (the last two both on = the battery is not used for the house, and a Sell must pay for itself).
- **Predict the next night's price** (off by default, October to March): the plan only knows prices up to
  midnight, so after a cheap night it can use energy that is worth more the next day. With this on, it
  expects the next night to cost 0.92 × the last known 23:00 price (measured on one install's all-in prices,
  average error 1.4 ct) and the day after to cost per hour what the last known day costs. The first kWh left at the
  end is then worth that day's dearest hour, the next ones the hours after it, never more than charging again that
  night. So it keeps only part of the energy on flat days. A dearer hour today still uses or sells the energy, and
  the plan is redone when the real prices arrive. A small gain: about €1.30–3 a winter in a simulation, about double
  without net metering. Not used while Never Self-consumption and Never Zero import are both on.
- **Prices:** buy = your supplier's all-in price (market + purchase fee + energy tax + VAT). Under net
  metering (until 31-12-2026, while you import more than you export over the year) leave the sell sensor
  empty and set the deduction to the supplier's two fees (Frank Energie: about €0.018 + €0.013 = €0.031).
  From 2027: sell sensor = the market price sensor, deduction = the selling fee (Frank: about €0.013).
- **House use per hour** (`sensor.hba_house_load_profile`): calculated every night from the recorder's
  hourly statistics — grid (P1) + batteries + solar − EV charger — over the last 1–4 weeks, skipping
  absent days. Set your solar power sensor(s) and the EV charger's own power sensor (it must have
  long-term statistics) in the Planned view.
- The plan is always calculated; it controls the batteries only when *Choose strategy* is **Planned**.
  The preview dashboard shows it in the **Planned** view (per hour: buy price, cost of a kWh from the
  battery, strategy with a short "for 07:00 / keep for 17:00" hint, profit per kWh when energy leaves
  the battery, stored energy, house use) and in
  **Insights** (runner-up and margin per hour, assumptions, expected gain vs Self-consumption only, the
  house profile).

### Savings

`sensor.hba_savings` is a running total in EUR of what the batteries saved compared with no
batteries: every 15 s the grid cost without the batteries (P1 + battery power) minus the real grid
cost, at the price of the moment (the buy price sensor of Dynamic / Planned; the sell price sensor and
deduction of Planned). Energy still in the batteries counts at what it cost, so a charging day is not
a loss and the round-trip loss ends up in the result; the energy below the discharge cutoffs is never
used and carries no cost. Efficiency = the same as Planned: its efficiency setting, or at 0
`sensor.hba_round_trip_efficiency` (the batteries' measured round trip, 83 % until measured); wear is
not subtracted.
`sensor.hba_savings_vs_self_consumption` compares with a simulated Self-consumption battery of the
same size: what your strategy added on top (buying cheap, selling at the peaks, keeping sun for later).
`sensor.hba_savings_self_consumption` is that simulated battery's own result, so Saved = Self-consumption
alone + vs Self-consumption. All three work with every strategy and keep long-term statistics; the preview dashboard's **Savings** view
shows today, the last 7 days, this month, this year, since the start and bars per day and month.

### Labs: presence per floor

Off by default (*Collect presence per floor* in the preview dashboard's **Labs** view). Records how
much of every hour each HA floor is occupied, as long-term statistics, to predict heating and house use
later. Sources: room trackers whose state is an area name (e.g. Bermuda `sensor.*_ble_area`), binary
sensors, and optionally every motion / occupancy / presence sensor on the floor. A room tracker counts
on a floor after 2 min there; a floor stays occupied 10 min after the last source left (both settable).
An optional arrival delay makes a floor count only once someone is still there that long after
arriving, so short visits do not count (e.g. for heating per floor). It only
collects data: nothing controls the batteries yet. Each floor's *Present* sensor lists the motion sensors
that count for it (attribute `motion_sensors`) and the sources that see someone now (`by`).

### Known limitation: Spook repairs for batteries you don't have

HBA supports up to six batteries. Several automations, the script `hba_apply_defaults`, a few template
sensors and both dashboards name the entities of every battery (M1–M6) directly, because a trigger list or
a dashboard card cannot build entity names from the battery count. With fewer batteries those entities do
not exist. HBA does not mind: a trigger on a missing entity never fires and the cards of a battery you do
not have are hidden. But [Spook](https://spook.boo) reports every one of them as *Unknown entities used in …*
(about 16 code repairs and one per dashboard, the same with 2 or 4 batteries; only the list in each grows).

What to do: open each of these repairs and press **Ignore**. Spook (checked in 5.11.1) saves the ignore per
automation or dashboard together with its list of entities, so it survives restarts, reloads and HBA
updates. A repair only comes back when it names an entity that was not in the list you ignored, for
example after you add a battery and then remove it again, or when an HBA update names a new M3–M6 entity.
Check a repair before you ignore it: one that names an entity of a battery you **do** have (or a non-
`marstek_m*` entity) is a real problem, such as a battery file that is missing or did not load.

---

## Feedback and maintenance

Feedback is welcome via [GitHub issues](../../issues).

That said: **I am not certain I will maintain this long-term.** This started as an
experiment. I will look at issues that are raised, but I cannot promise a timeline or
guaranteed fixes. If the original project incorporates any of this work, I consider
that the best possible outcome.
