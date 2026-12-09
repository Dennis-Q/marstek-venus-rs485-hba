# HBA vs HBC — Differences

This document covers how Home Battery Assistant (HBA) differs from the original
[Home Battery Control (HBC)](https://github.com/gitcodebob/marstek-venus-rs485-node-red)
project. It is aimed at HBC users who want to understand what changed, and at anyone
curious about the design trade-offs made in the HA-native port.

For HBC users installing HBA alongside HBC, see also the
[For existing HBC users](README.md#for-existing-hbc-users) section in the README.

---

## The fundamental difference: no Node-RED

HBC runs its control logic in Node-RED flows. HBA replaces those flows entirely with
native HA automations and scripts. From the battery's perspective, the commands are
identical — the same Modbus writes, the same strategy logic, the same PID algorithm.
What changes is where that logic lives.

Practical consequences:

- **No Node-RED installation required.** The only runtime is Home Assistant itself.
- **State survives restarts.** Node-RED stores PID state (I-term, timestamps, etc.) in
  flow context, which is lost when Node-RED restarts. HBA stores everything in
  `input_number` and `input_datetime` helpers, which HA restores from `.storage/` on
  every restart. The I-term in particular — losing it means the battery starts from zero
  integration and overshoots until it builds up again. HBA never loses it.
- **No rate limiter.** HBC has an "operational thresholds" gate that skips the PID cycle
  when P1 changes less than 20 W and less than 2% from the previous reading. HBA has
  no equivalent — it runs on every P1 update (subject only to the 15 W deadband). This
  is the most significant behavioural difference; see [PID behaviour](#pid-behaviour) below.

---

## PID behaviour

The PID algorithm is a direct port of HBC's implementation. The parameters (Kp, Ki, Kd,
error dampening, output dampening, hysteresis) are identical in meaning and work the same
way. However, one structural difference affects how the controller feels in practice.

### HBA runs the integrator more often

HBC skips the entire PID cycle — including the integrator — when P1 is stable (< 20 W
and < 2% change from the previous reading). HBA has no such gate; it runs on every P1
update. With a 1 s DSMR meter, this means HBA can accumulate I-term up to 20× more
frequently during a stable period than HBC does.

**Effect:** the same Ki value is more aggressive in HBA than in HBC, particularly
during stable, low-error periods where the integrator has time to wind up.

**If you are migrating PID values from HBC:** start with a lower Ki and tune from there.
The [docs.homebatterycontrol.com/04-setup-self-consumption](https://docs.homebatterycontrol.com/04-setup-self-consumption)
page covers tuning in general. The HBA-specific starting point is to halve your HBC Ki
and observe.

### P1 update rate matters

HBA runs at whatever rate the P1 sensor updates. DSMR 5.0 meters update every 1 s;
older meters may update every 3–10 s. At slower update rates the integrator accumulates
more slowly and HBA behaves more conservatively — closer to HBC's behaviour. The Ki
warning above is most relevant for 1 s meters.

### Built-in presets

**PID values from the Node-RED HBC project are not transferable to HBA.** HBC gates its
PID behind a rate limiter (it runs only when grid power moved **>20 W *and* >2 %**, with a
cooldown after a slow cycle); HBA runs the PID on **every** P1 update, subject only to a
15 W deadband. The integrator accumulates far more often here, so the same Ki is
dramatically more aggressive in HBA. The former "Regular (original HBC)" preset has been
removed for this reason.

HBA ships **Very safe / Safe / Regular / Responsive**, differing only in Ki (0.15 / 0.22 /
0.30 / 0.40) at a fixed Kp 0.35, plus **Low peak (grid limit)** — Safe with output damping
removed, for installs bounded by an instantaneous fuse or connection limit. A fresh install
starts on Very safe; Regular is the validated preset to switch to. Full rationale and the measured numbers are in [DEFAULTS.md](DEFAULTS.md).

### Other PID differences

| Aspect | HBC | HBA |
|---|---|---|
| Derivative term | On measurement: `Kd × -(P1 − P1_last)` | On error: `Kd × (err − prev_err)` — mathematically equivalent for a constant setpoint |
| Direction-flip guard when triggered | Locks to previous direction at full PID magnitude | Same: mirrors magnitude into previous direction (`\|output\| × prev_sign`) |

---

## Feature additions

These are features HBA has that are not in HBC:

| Feature | Notes |
|---|---|
| **Battery connectivity validation** | Onboarding wizard verifies Modbus communication for each battery before going live |
| **Availability gates** | Template `select` entities on m2–m6 gate Modbus polling behind `hba_battery_count` — prevents log flooding when fewer than 6 batteries are configured |
| **Conflict detection** | Fires automatically if HBA and HBC both end up in Full control simultaneously; disables HBA and creates a persistent HA notification |
| **HBC coexistence panel** | Dashboard buttons to hand control between HBA and HBC (Take control / Yield to HBC) |
| **Configurable Frank Energie entity ID** | Set in Advanced Settings — see [Dynamic pricing](#dynamic-pricing) below |
| **Configurable slow-charge thresholds** | HBC hard-codes the near-full slowdown at ≥ 95% → 1500 W and ≥ 99% → 1000 W. HBA exposes both SoC thresholds *and* both power limits as individual helpers in Advanced Settings — defaults match HBC, but you can change either pair or disable a step by setting its power limit to 0 |
| **Reset to defaults button** | `script.hba_apply_defaults` is surfaced as a one-click button in onboarding Step 1 and again in Advanced Settings. Resets every user-configurable helper to a sensible starting value without touching internal PID state. HBC has no equivalent factory reset |
| **Version mismatch banner** | The dashboard compares `sensor.hba_version` against a hard-coded version string baked into the YAML and warns when they diverge — i.e. when only one half of the install was updated. Prevents silent drift between dashboard and backend |
| **Battery offline banner** | `binary_sensor.hba_any_battery_offline` drives a banner on the overview that lists which M-slots dropped off Modbus. HBC has no offline detection at the dashboard level |
| **P1 meter lost** | `binary_sensor.hba_p1_meter_lost`: no reading from `sensor.p1_meter_power` for a minute → every battery is stopped, with a banner and a notification; control continues at the first reading. Without it the batteries keep their last command while nobody steers. A P1 value that is not a number never starts a control cycle |
| **Alerts after a restart** | Problems that already exist when HA starts or the automations are reloaded (battery offline, control stalled, P1 meter lost, RS485 mismatch, limits not restored, charge goal conflict, EV link) are reported 5 minutes later; a state trigger alone never sees them |
| **Onboarding Step 6** | HBA's onboarding ends with an explicit "Set Master Battery Control to Full control" step plus a button to hide the wizard once the user is up and running. HBC's onboarding ends at Step 5 |
| **Insights view** | See [Insights view](#insights-view) below for what it actually contains — it's substantially richer than a single flow-trace card |
| **Peak shaving — all strategies** | HBC applies peak shaving only in the partials flow (Charge PV, Zero import, Standby). HBA integrates it into `self_consumption`, so Timed and Dynamic also inherit it automatically |
| **"Disabled" master mode** | HBA adds a fourth option to the Master Battery Mode dropdown alongside the three HBC carries (Manual / Marstek / Full): **Disabled**. Picking it turns off `automation.hba_control_loop_p1_meter_triggered` entirely — no more P1-triggered control loop firing (no ~1 Hz trigger overhead, no dispatch attempts). It also sends a one-shot stop to every reachable battery first (zero force-power + select `stop`, while RS485 is still enabled) so nothing keeps charging/discharging at the last commanded level. Deliberately does NOT change `user_work_mode` or `rs485_control_mode` — it's a pure soft kill-switch; whatever state the previous mode left the batteries in stays. Re-selecting any other mode flips the control loop automation back on. Useful for staging instances, troubleshooting, or any time you want HBA "off" without renaming Modbus YAML files |
| **Maintenance mode** | An option (default off) for a battery support is looking into: with RS485 switched off on it, HBA leaves that battery alone — no RS485 re-enable, no commands, no limit writes, its own limits kept reserved in a power group — while it keeps running the others. |
| **Battery Assisted EV Charging** | Forcibly discharges batteries during a configured time window to direct that capacity to an EV charger — useful when you have excess battery reserves and want to maximize EV charge before the car is needed. Controlled via `input_boolean.hba_battery_assist_enabled`, a start/end time window, and a minimum SoC floor. `binary_sensor.hba_battery_assist_active` is the live gate used by the strategy dispatcher and can be used in an external automation to start/stop EV charging. An overflow guard (`binary_sensor.hba_grid_exporting_sustained`) detects sustained high export (>1 kW for 2+ min with batteries discharging) and temporarily falls back to self-consumption to prevent unnecessary grid feed-in. HBC has no equivalent feature. |
| **Charge goal reached: "Charge PV — use battery if the sun refills it"** | Extra option for *When done charging, switch to*. With the *solar forecast* goal it only holds the battery (Charge PV) when grid energy was needed; when the solar surplus covers the whole usable capacity (charge target 0 kWh) it continues with Self-consumption, so a cheap night hour on a sunny day does not leave the battery idle while the house buys from the grid. HBC has no equivalent. |
| **Battery distribution order** | HBC fills/empties the priority battery first and then the others in number order (1, 2, 3 …), so the lowest-numbered battery always takes the overflow and SoC levels drift apart. HBA continues in order *from* the priority battery (priority 3 → 3, 4, 1, 2), so with the priority rotation every battery is second in line equally often. |
| **Auto balance (SoC)** | Extra *Priority battery change interval* option. HBC's "Auto balance" rotates the priority every 30 min regardless of SoC, so batteries with different power limits drift apart (e.g. an 800 W battery next to 2500 W ones). This option decides the order from SoC every 30 min instead — fullest battery discharges first, emptiest charges first, overflow to the next in line — and freezes it until the next half hour so a running charge or discharge is never reshuffled. A battery only moves up when it differs by more than 3 SoC points. Order shown in Advanced Settings; `sensor.hba_battery_order`. HBA's default (HBC's default is "Auto balance"). |
| **Silent-battery guard** | A battery whose Modbus link hangs (no battery-power report for 30 s) is skipped and its share goes to the others, so one hung connection cannot stall the control loop for every battery. HBC has no equivalent. |
| **Charging follows the BMS limit** | The battery caps every charge setpoint at voltage × its BMS charge-current limit anyway (near full, when cold). HBA's distribution caps each battery at that too, so the shortfall of a tapering battery goes to the next battery instead of being lost. Slow charge defaults to off for an all-Venus-E-3.0 setup, whose BMS allows ≥ 2500 W up to full. HBC asks every battery for its full share. |
| **Battery restart: limits restored** | After a Marstek restart its max charge / discharge registers read 0 until written (firmware quirk) while the battery keeps its limits. HBA recognises that, uses the last known limits in its distribution, writes them back and notifies; a banner if that fails. HBC treats the 0 as the battery's maximum and gives it no power. |
| **Discharge cutoff 13 % on a Venus E 3.0** | An E 3.0 stops discharging itself just below 13.0 % (whole-percent reserve check), so *Apply defaults* sets 13 % for batteries reporting `VNSE3` (12 % otherwise); with 12 % the distribution kept handing power to a battery that delivered nothing. |
| **Charge alongside EV** | Extra *Strategy during EV charge* option: the normal strategy keeps deciding whether the batteries charge while the car charges (never discharging into it); below a battery-priority energy (kWh) they charge at full power and the charger's own load balancing slows the car, above it they only use the room under a per-phase current limit computed from the P1 per-phase power. HBC replaces the strategy while the EV charges. |
| **Power groups (combined power limit)** | Batteries that must stay within one limit together (shared breaker, one phase, plug-in 800 W guideline) go in a group with a max power. Software limit — use at own risk, have an electrician check the installation. HBA writes their max charge / max discharge registers so a group never exceeds it — the limits live in the batteries, so the breaker is protected even when HA is down. *Follow battery order* (default), *Equal* or *One at a time* spread; a full (charging) or empty (discharging) battery hands its share on; lower-first, raise only into read-back room. Optionally (experimental) a battery whose BMS allows less than its own limit counts at the BMS power, so the group's rest goes to the others. Also restores the limit registers after a battery restart (they read 0 until written) and notifies. HBC has no equivalent. |
| **Solar-aware strategy** | New strategy (`hba_strategy_solar_aware`) that decides each control cycle whether to export solar to the grid (Zero import) or absorb it locally (Self-consumption). Decision is driven by `sensor.hba_solar_charge_outlook`, which computes net solar energy expected during today's remaining cheap slots (Solcast `detailedForecast` × slot overlap, minus configurable house load). Six-step decision tree: (1) no cheap slots remain → Self-consumption; (2) Solcast unavailable → Zero import (fallback); (3) total solar forecast below threshold → Self-consumption (not a solar day); (4) solar covers the full charge need → Zero import; (5) current time before `self_consume_deadline` (the latest point to switch to avoid under-charging) → Zero import; (6) else → Self-consumption. Designed as the Dynamic default sub-strategy for households that charge during cheap/negative hours and want to maximize export revenue during the pre-cheap solar window. HBC has no equivalent. |
| **Planned strategy** | New strategy (`hba_strategy_planned.yaml`, preview): dynamic programming over all known price slots × stored energy, in time order — charges before it sells, handles several cycles per day, holds energy for a later peak. Simulates batteries (measured efficiency, power limits), house use per hour of the day (`sensor.hba_house_load_profile`, from recorder statistics) and Solcast. Charge/Sell run to the planned end-of-slot energy, also partial targets (configurable energy step); Sell spreads over the hour, covers the whole house and never runs below the minimum start power. Separate buy/sell price sources for after net metering. HBC has no equivalent (its Dynamic pairs hours by price rank). |
| **Planned decision log** | One HA Logbook line per Planned decision (on `sensor.hba_decision_log`, Decisions card in Insights): re-plan reason with what changed (forecast, prices, car, drift), the running and next hour before and after, and each change of what runs. HBC has no Planned strategy and no decision log. |
| **BMS limit log** | A Logbook line when a battery's BMS starts or stops limiting its charge / discharge power and when the batteries run at the main fuse / car first / Balance / BMS limit (same log). HBC has no such log. |
| **Savings** | `sensor.hba_savings`: running total in EUR of what the batteries saved compared with no batteries, measured every 15 s from P1, battery power and the price of the moment; stored energy counted at what it cost. `sensor.hba_savings_vs_self_consumption`: the same against a simulated Self-consumption battery; `sensor.hba_savings_self_consumption`: that battery's own result. Long-term statistics, own Savings view. HBC has no equivalent. |
| **Labs: presence per floor** | Off by default. Hourly occupancy per HA floor as long-term statistics, from room trackers (e.g. Bermuda), binary sensors and optionally motion sensors, to predict heating and house use later. Only collects data. HBC has no equivalent. |
| **Charge goal conflict warning** | `binary_sensor.hba_charge_goal_conflict`: Charge goal *solar forecast* followed by Full stop / Sell / Zero import / Standby exports the PV and buys it back; banner + notification. |

---

## Dynamic pricing

Dynamic (Extreme-Pair Matching) is a direct port of HBC's algorithm — logic, marks format,
and sub-strategy dispatch are identical. HBC's former contiguous-window v1 was removed in
HBC v4.11.0 and in HBA r22. The differences are in implementation and a small number of
HBA-specific additions.

### Price sources: Frank Energie only (for now)

HBC fetches prices for every provider through the HACS Cheapest Energy Hours macro. HBA
computes the marks natively in `sensor.hba_energy_prices_data` and currently reads only the
Frank Energie `prices` attribute — no HACS dependency. Other providers are on the to-do.

### Configurable Frank Energie entity ID

HBC hardcodes the Frank Energie sensor entity ID in the Node-RED flow. HBA makes it
configurable in Advanced Settings (default matches HBC:
`sensor.frank_energie_prijzen_gemiddelde_elektriciteitsprijs_alle_uren_all_in`).

If your integration uses English entity names or you prefer market price over all-in,
update the entity ID there — for example:
- `sensor.frank_energie_prices_average_electricity_price_all_hours_all_in` (English, all-in)
- `sensor.frank_energie_prices_current_electricity_market_price` (English, market price ex taxes)

### PT15M resolution (Frank Energie)

The Frank Energie integration supports a configurable price resolution
(`select.frank_energie_settings_resolution`). When set to `pt15m`, the `prices` attribute
contains 96 entries per day instead of 24, with genuine imbalance-market prices per
15-minute slot.

HBA's `sensor.hba_energy_prices_data` detects the resolution dynamically from the interval
between the first two raw entries and sets `datapoints_per_hour` accordingly. All
downstream calculations — slot expiry checks, cheap/expensive caps, mark timestamps —
scale automatically. HBC does not support sub-hourly resolution.

---

## Dashboard differences

HBA ships two dashboards (2026-12-09): `lovelace/battery_assistant.yaml`, the HBA dashboard with all HBA
views, and the optional `lovelace/battery_assistant_hbc.yaml`, close to HBC's layout for users switching over
(no Planned, Car / EV planning, Savings, decision log or Labs). The sections below compare with HBC.

### Insights view

HBC's Insights view shows a live Node-RED flow trace via `sensor.home_battery_control_trace`
and a log table via `sensor.home_battery_control_log` — both Node-RED-only sensors.

HBA replaces this with a custom HA-native view that is substantially more detailed than
HBC's. The cards on it:

- **Flows used** — indented tree rendered from `input_text.hba_strategy_active_flow`
  (e.g. `Control loop → Dynamic → Charge PV`)
- **Controller state** — grid power vs setpoint, current error, deadband indicator,
  P1 sensor age, peak-shaving clamp status per side (🟢/🔴), EV-stop entity state,
  and the current PID phase from `input_text.hba_control_cycle_state` (Deadband,
  Direction guard, Active, Idle hold, Idle stop)
- **System state** — `binary_sensor.hba_is_charging`, `binary_sensor.hba_charge_goal_reached`,
  current priority battery
- **Battery connectivity** — per-battery 🟢/🔴 with `inverter_state`
- **Battery aggregates** — measured total power alongside `sensor.hba_total_commanded_power`
  (the last value HBA wrote to the batteries), plus max charge/discharge and time remaining
- **Power history** — 1-hour graph of P1 vs total battery power
- **PID controller breakdown** *(debug mode)* — P/I/D term values with gains and the I-term
  anti-windup cap, plus a per-battery load-distribution dump showing SoC, cutoffs, mode,
  current command, slow-charge cap warnings, and per-battery idle timer state
- **Dynamic pricing now** *(debug mode)* — `mark_now`, cheap/expensive threshold-met flags,
  the dispatched sub-strategy, and the active time windows

All of the above update at P1 frequency. Debug-only cards are gated behind
`input_boolean.hba_control_is_debug_mode` to avoid history bloat at ~1 Hz.

### Dynamic price marks table — vertical layout

HBC's price marks table uses a horizontal layout (one column per hour). HBA uses a
vertical layout — one row per hour, today and tomorrow side by side:

![Dynamic price marks table](docs/screenshots/dynamic_v2_price_marks_table.png)

This scales better for 24+ rows and avoids horizontal scrolling. The data shown is
identical; the layout is intentionally different.

### Separate Timed and Dynamic views

HBC (up to v4.15.1) shows Timed and Dynamic in one combined "Timed/Dynamic" view. HBA splits
it into a **Timed** view and a **Dynamic** view — with the price marks table, the 48-hour
chart and five timed periods the combined view became very long. The cards themselves are
the same as HBC's: Dynamic settings, price marks table and the 48-hour ApexCharts bar chart in
Dynamic (the separate Lab features view is gone, as in HBC v4.11.0); default strategy,
periods A–E and the "Current period" row in Timed.

### Timed periods past midnight

HBC's time-range switch lets a period run past midnight (stop earlier than start, e.g.
22:00 → 06:00). HBA's Timed used a plain "start ≤ now ≤ stop" check, so such a period never
matched; it now wraps the same way. A period runs from its start up to (not including) its
stop, so back-to-back periods (A until 06:00, B from 06:00) don't overlap.

---

## Known gaps vs HBC

These are HBC behaviours that are not yet implemented in HBA:

| Gap | HBC behaviour | HBA current behaviour |
|---|---|---|
| **Reverse-discharge priority** | When the priority cycle interval is not "Auto balance", HBC reverses the battery array during discharge — so the last-in-priority battery discharges first, spreading wear across batteries | HBA always processes batteries in priority-first order for both charge and discharge |

