# HBA Factory Defaults — v4.10.1-r29

All values set by `script.hba_apply_defaults`. Run once after fresh install via
Developer Tools → Services → `script.turn_on` → `script.hba_apply_defaults`.
**Re-running resets all user-configurable values to the defaults listed here** — including
PID tuning, strategy settings, and SoC cutoffs. It never touches internal state
(i_term, timestamps, etc.), so the controller continues from where it left off.

## Master / Strategy

| Helper | Default |
|---|---|
| `input_select.hba_marstek_master_battery_mode` | `Full control` |
| `input_select.hba_strategy` | `Self-consumption` |
| `input_number.hba_battery_count` | `1` |
| `input_number.hba_control_prioritize_battery` | `1` |
| `input_select.hba_control_priority_change_interval` | `Auto balance (SoC)` — HBA-only; HBC defaults to `Auto balance` (plain 30-min rotation) |

## PID Parameters

apply_defaults sets the preset selector AND the individual values. The individual values
are always consistent with "Very safe" so the preset selector is not misleading.

| Helper | Default | Notes |
|---|---|---|
| `input_select.hba_control_pid_presets` | `Very safe` | Deliberately conservative for an unverified install. **Switch to `Regular` once the batteries are confirmed responding** — it is the validated operating point (residual 137 W vs ~410 W at Ki 0.22, 8 s after a 2.25 kW step). |
| `input_number.hba_target_grid_consumption` | `0` W | Keep grid import at 0 W |
| `input_number.hba_control_kp` | `0.35` | Matches Very safe preset |
| `input_number.hba_control_ki` | `0.15` | Matches Very safe preset |
| `input_number.hba_control_kd` | `0.1` | Matches Very safe preset |
| `input_number.hba_control_pid_output_dampening` | `10` % | Matches Very safe preset |
| `input_number.hba_control_error_signal_dampening` | `20` % | Matches Very safe preset |
| `input_number.hba_control_hysteresis` | `20` W | Direction-flip guard threshold |
| `input_number.hba_control_idle_time` | `5` min | Per-battery idle hold before relay disconnect |
| `input_number.hba_control_min_start_power` | `200` W | An extra battery only starts at this share or more (the first always may); 0 = off. Below ~200 W a Marstek mostly covers its own ~20–25 W |
| `input_number.hba_control_write_refresh_secs` | `30` s | Re-send an unchanged battery command at least this often. Identical commands in between skip their three Modbus writes (~150 ms each), which roughly halves the control-loop period under load. `0` disables de-duplication and writes every cycle. |

### PID Presets

> ⚠️ **Do not copy PID values from the Node-RED HBC project.** They will not behave the same
> here, and the difference is large.
>
> HBC gates its PID behind a rate limiter — it only runs the pipeline when grid power has
> moved **more than 20 W *and* more than 2 %**, and it blocks the next cycle entirely after a
> slow one. HBA runs the PID on **every** `sensor.p1_meter_power` update, subject only to a
> 15 W deadband. The integrator therefore accumulates far more often here, so the same Ki is
> dramatically more aggressive in HBA than in HBC. HBC's published gains (e.g. Ki 0.4,
> Kd 0.8) are not transferable, and the former "Regular (original HBC)" preset has been
> removed for that reason.
>
> The same applies in reverse: do not report HBA gains as HBC settings.

The four everyday presets share **Kp 0.35 / Kd 0.1 / error damping 20 % / output damping
10 %** and differ **only in Ki**, because **Kp 0.35 and the 20 %/10 % damping are both measured
optima** — bracketed on both sides on production against a real 2250 W load, Ki held at 0.22:

| | Kp 0.20 | **Kp 0.35** | Kp 0.55 |
|---|---|---|---|
| peak (+3 s) | 1602 W | 1420 W | 1304 W |
| tail (+10 s) | 54 W | 156 W | 349 W |
| **cost per disturbance** | 0.74 ct | **0.61 ct** | 0.71 ct |

Lower Kp gives a higher peak but a faster tail; higher Kp the reverse. Both cost more overall,
so the presets leave Kp alone and vary only Ki.

If transient **peaks** matter to you more than energy, **Kp is the wrong lever** — the exchange
rate there is a poor one, roughly 8 % lower peak for 16 % higher cost per disturbance (Kp 0.55).
Use the `Low peak (grid limit)` preset instead; it removes output damping, which buys a bigger
peak reduction (~10 %) for nothing. See below.

**The damping values were tested the same way** and are not arbitrary. Running 0 %/0 % for a
night against the same 2250 W load left cost per disturbance unchanged (0.63 vs 0.65 ct,
p = 0.57) and write volume unchanged (1.47 vs 1.42 Modbus writes per cycle), but tripled the
residual error 8 s after the step — **136 W → 441 W, p = 0.008**, with every pulse in the
undamped arm worse than the damped median. Two later nights removed the **output** damping
alone and the tail did *not* suffer, which pins that result on the **error** damping: it is a
low-pass on a grid signal carrying ~140 W of noise, and without it the integrator accumulates
that noise. **Leave error damping at 20 %.** Output damping is the one value with a documented
reason to change — see `Low peak (grid limit)` below.

| Preset | Ki | Character | Measured on an 863 W step |
|---|---|---|---|
| Very safe | 0.15 | Calmest, least battery activity | 4.4 Wh |
| Safe | 0.22 | The `Regular` of r21 and earlier | 3.7 Wh. Against a real 2.25 kW step (four batteries): residual 410 W at +8 s, zero setpoint crossings |
| **Regular** *(default)* | **0.30** | **Validated on production** | 3.2 Wh. Against a real 2.25 kW step (four batteries, 2026-10-05): residual **137 W at +8 s**, worst brief undershoot −188 W, cost per pulse 0.72 ct (Ki 0.22: 0.77 ct) |
| Responsive | 0.40 | Fastest, but overshoots and jitters — see the trade-off below | Against a real 2.25 kW step (four batteries, 2026-10-06): residual **−138 W at +8 s** (it overshoots into export), 9 of 23 steps below −200 W, worst −795 W; cost per pulse 0.64 ct |

The ladder was shifted up one step in r22: Ki 0.10 (6.1 Wh, ~38 s to settle on an 863 W step)
was too slow to be useful even as a first-install setting, and Ki 0.30 beat 0.22 on production
with no overshoot beyond the −200 W pass limit. Every preset value has now been measured on
production.

**Responsive — the trade-off.** Measured for a night and a day on production (four batteries,
1 s P1 meter), against Regular the day and night before:

| | Regular (0.30) | Responsive (0.40) |
|---|---|---|
| residual 8 s after a 2.25 kW step (median) | 137 W | −138 W (overshoot) |
| steps that overshoot below −200 W at +8/+10 s | 0 of 13 | 9 of 23 (worst −795 W) |
| cost per step @ 30/10 ct | 0.72 ct | **0.64 ct** |
| grid-power wobble by day (std. dev. per minute, same output band) | ~100 W | ~145–165 W |
| charge↔discharge switches per hour near solar balance | ≤ 16 | **434–525** |

It reaches zero faster and the overshoot goes into export, so a step costs a little less. The
price is a loop on the edge of oscillating: near solar balance it settled into a steady
~4.5 s swing of roughly ±500 W, switching between charge and discharge several times a minute
(this does not wear a relay — HBA's earlier measurements found no mechanical switching on a
direction change — but it is a visibly restless grid reading). Choose Responsive only if
night-time load steps dominate and you do not mind that; otherwise stay on Regular.

#### `Low peak (grid limit)` — the one preset that is not a Ki step

`Kp 0.35 / Ki 0.22 / Kd 0.1 / error damping 20 % / **output damping 0 %**` — Safe's gains
(the `Regular` of r21 and earlier) with output damping removed. It keeps Ki 0.22 because that
is the combination that was measured; Ki 0.30 without output damping has not been tested.

Measured on production over **two nights** (2026-08-06 and 08-07) against Ki 0.22 + 10 % output damping (then `Regular`) on the same
2250 W load, with the two arms **interleaved pulse by pulse** so SoC, weather and household
drift hit both equally, and with the arm order reversed on the second night so a
first-vs-second-in-cycle artefact would have shown up as a sign flip. It did not:

| | Regular (10 %) | Low peak (0 %) | |
|---|---|---|---|
| **peak, +3 s**, night 1 (n = 6/7) | 1630 W | 1320 W | −19 % |
| **peak, +3 s**, night 2 (n = 8/8) | 1410 W | 1320 W | −7 % |
| **peak, +3 s**, both nights (29 pulses) | | | **−10 %, p = 0.0008** (stratified by night) |
| tail, +8 s | 260 W | 236 W | n.s. — unharmed |
| cost per disturbance | 0.71 ct | 0.64 ct | n.s. — **no penalty** |

Expect roughly **10 % off the instantaneous peak**, not the 19 % the first night suggested. The
difference between the two nights is entirely on the *Regular* side — Low peak measured 1320 W
both nights, which looks like a floor set by sensing dead time and the inverter's ramp rate,
while Regular varies with conditions. So the gain is largest exactly when the loop is otherwise
sluggish.

Output damping smooths the commanded power, so removing it lets the batteries swing at the
disturbance sooner. The cost that theory predicts — a slower, dirtier convergence — did not
show up: the tail was, if anything, slightly better, and setpoint crossings stayed at 0 in
both arms.

> **Read "peak" as *instantaneous*.** This preset shaves a few seconds of excursion. It does
> **nothing** for the Dutch *capaciteitstarief* or any tariff billed on the monthly maximum of
> **15-minute averages** — 300 W lasting 3 s moves a 15-minute average by under 1 W. Use
> `power_limit_import` for that. `Low peak` is for a **hard instantaneous limit**: a fuse or a
> contracted connection cap, where a 1600 W transient is roughly 7 A on a phase.

> Regular remains the default: `Low peak` buys a few seconds of lower excursion and nothing
> else, so it is only worth selecting if an instantaneous limit actually binds.

> **These Ki values assume a ~1.1 s control loop**: a P1 meter that updates every second
> (DSMR 5) and Modbus write de-duplication enabled
> (`input_number.hba_control_write_refresh_secs` > 0, v4.10.1-r15+). HBA runs one PID cycle per
> P1 update and adds `Ki × error` to the integrator **per cycle**, not per second. So the
> control loop runs at the slower of the two: the P1 update interval or ~1.1 s (~2.2 s with
> de-duplication off).
>
> **With a slower loop the presets stay safe but get slower.** How far the integrator moves per
> cycle is unchanged; there are just fewer cycles per second.
>
> | loop period | what to expect |
> |---|---|
> | ~1 s (DSMR 5, de-duplication on) | as measured above |
> | ~2 s (de-duplication off, or a 2 s P1 reader) | every preset about one step slower. Measured at 2.24 s: Ki 0.30 left 321 W at +8 s (167 W at 1.1 s), Ki 0.45 overshot. Responsive is then a reasonable choice |
> | 5–10 s (DSMR 4 / older meters, throttled readers) | **not measured.** The batteries finish reacting within one meter update, so overshoot becomes unlikely at these Ki values; but a large step takes roughly 1–2 minutes to settle on Regular. Responsive is the better starting point. Higher Ki than 0.40 is probably fine here, but HBA has no measurement to back a number, so tune it in `Custom` and watch for the grid reading swinging back and forth |


## Peak Shaving

| Helper | Default |
|---|---|
| `input_boolean.hba_control_has_power_limit_import` | `off` |
| `input_boolean.hba_control_has_power_limit_export` | `off` |
| `input_number.hba_control_power_limit_import` | `5000` W |
| `input_number.hba_control_power_limit_export` | `5000` W |

## Slow Charge Limits

Reduces max charge power near full SoC to protect battery cells. Set a limit to `0` to disable that threshold. The battery's own BMS limit always applies on top (HBA follows it); an E 3.0's BMS allows ≥ 2500 W up to full, a Venus E 1/2 tapers to ~1270 W from 90 % and ~500 W from 95 % by itself.

| Helper | Default |
|---|---|
| `input_number.hba_control_slow_charge_soc_threshold_1` | `95` % |
| `input_number.hba_control_slow_charge_power_limit_1` | `1500` W, `0` (off) when every battery is a Venus E 3.0 |
| `input_number.hba_control_slow_charge_soc_threshold_2` | `99` % |
| `input_number.hba_control_slow_charge_power_limit_2` | `1000` W, `0` (off) when every battery is a Venus E 3.0 |

## Charge alongside EV

| Helper | Default | Notes |
|---|---|---|
| `input_number.hba_ev_battery_priority_energy` | `0` kWh | Batteries first below this usable energy; 0 = the car always first |
| `input_number.hba_ev_phase_current_limit` | `22` A | Car first: batteries keep each phase below this (Peblar throttles at ~22.5 A) |
| `input_number.hba_ev_max_current` | `16` A | Car first: room kept free for the car per phase (needs `sensor.ev_charger_power` or `_l1/_l2/_l3`); 0 = off |
| `input_select.hba_marstek_m{1-6}_phase` | `Not set` | L1 / L2 / L3; Not set counts against every phase |

## Power Groups

A combined power limit for several batteries (shared breaker, a limit per phase, plug-in
batteries under the 800 W guideline). Every battery starts in its own group, so HBA leaves the
limit registers alone until you choose a group. **Use at your own risk** — a software limit, not
electrical protection; have an electrician check the installation.

| Helper | Default | Notes |
|---|---|---|
| `input_select.hba_marstek_m{1-6}_power_group` | `Own` | Own / A / B / C |
| `input_number.hba_marstek_m{1-6}_max_charge_power` / `…_max_discharge_power` | `0` W | The battery's own limits while in a group (in Own they are its registers). 0 = not set. Prefilled from the registers when it joins a group |
| `input_number.hba_power_group_{a,b,c}_max_power` | `3500` W | 16 A breaker ≈ 3680 W |
| `input_select.hba_power_group_{a,b,c}_policy` | `Follow battery order` | Follow battery order / Equal / One at a time |
| `input_boolean.hba_power_group_bms_share` | `off` | Experimental: a battery whose BMS allows less than its own limit counts at the BMS power, the rest of the group goes to the others |
| `input_number.hba_phase_current_limit` | `0` A (off) | Main fuse limit per phase, every strategy (charge = import, discharge = export); e.g. 24 A for a 25 A fuse; needs per-phase P1 sensors |

## Charge Strategy

| Helper | Default | Notes |
|---|---|---|
| `input_select.hba_strategy_charge_goal` | `batteries are full` | |
| `input_select.hba_strategy_charge_goal_reached` | `Charge PV — use battery if the sun refills it` | With the *solar forecast* goal: Self-consumption when solar fills the battery (target 0 kWh), else Charge PV. Other goals: Charge PV. |
| `input_number.hba_strategy_charge_target_soc` | `90` % | Used when goal = state of charge |
| `input_number.hba_strategy_charge_target_energy` | `5` kWh | Used when goal = energy reserve |
| `input_number.hba_solar_reserved_for_house` | `0` kWh | Expected house consumption during daylight hours; solar surplus beyond this charges the battery |

## Sell Strategy

| Helper | Default |
|---|---|
| `input_select.hba_strategy_sell_goal` | `batteries are empty` |
| `input_select.hba_strategy_sell_goal_reached` | `Full stop` |
| `input_number.hba_strategy_sell_target_soc` | `20` % |
| `input_number.hba_strategy_sell_target_energy` | `2` kWh |

## Timed Strategy

| Helper | Default |
|---|---|
| `input_boolean.hba_strategy_timed_has_period_b` | `off` |
| `input_boolean.hba_strategy_timed_has_period_c` | `off` |
| `input_boolean.hba_strategy_timed_has_period_d` | `off` |
| `input_boolean.hba_strategy_timed_has_period_e` | `off` |
| `input_select.hba_strategy_timed_strat_0` | `Self-consumption` (default / no period match) |
| `input_select.hba_strategy_timed_strat_a` | `Charge` |
| `input_select.hba_strategy_timed_strat_b` | `Sell` |
| `input_select.hba_strategy_timed_strat_c` | `Self-consumption` |
| `input_select.hba_strategy_timed_strat_d` | `Self-consumption` |
| `input_select.hba_strategy_timed_strat_e` | `Self-consumption` |

Period times (`input_datetime.hba_strategy_timed_period_a1` etc.) are not set by apply_defaults — configure them manually.

## Dynamic Pricing (Extreme-Pair Matching)

| Helper | Default |
|---|---|
| `input_select.hba_strategy_dynamic_data_source` | `Frank Energie` (only option for now) |
| `input_select.hba_strategy_dynamic_default` | `Self-consumption` |
| `input_select.hba_strategy_dynamic_cheapest` | `Charge` |
| `input_select.hba_strategy_dynamic_expensive` | `Self-consumption` |
| `input_number.hba_strategy_dynamic_threshold_delta` | `5` ct/kWh |
| `input_number.hba_strategy_dynamic_max_cheap_hours_per_day` | `0` h/day (no cap) |
| `input_number.hba_strategy_dynamic_max_expensive_hours_per_day` | `0` h/day (no cap) |

Until r22 the max-hours helpers were `input_number.hba_strategy_dynamic_v2_max_*`; values
did not carry over when they were renamed.

## Planned Strategy

Every minimum is also the default, so a new install plans sensibly before *Apply defaults*.

| Helper | Default |
|---|---|
| `input_number.hba_strategy_planned_efficiency` | `0` % = `sensor.hba_round_trip_efficiency`, the batteries' measured lifetime round-trip efficiency, values outside 60–90 % skipped (83 % until measured); Savings uses the same value |
| `input_number.hba_strategy_planned_wear_cost` | `0` EUR/kWh cycled |
| `input_number.hba_strategy_planned_reserve` | `0` kWh |
| `input_number.hba_strategy_planned_sell_deduction` | `0` EUR/kWh |
| `input_number.hba_strategy_planned_min_sell_profit` ("minimum advantage of selling") | `0` EUR/kWh (purely financial; e.g. 0.03 turns close calls into Self-consumption / Zero import; compared with Insights "Better by per kWh") |
| `input_number.hba_strategy_planned_replan_drift` | `1` kWh (minimum 0.5) |
| `input_number.hba_strategy_planned_energy_step` | `0` kWh = auto (usable energy / 20) |
| `input_number.hba_strategy_planned_house_margin` | `15` % via *Apply defaults* (`0` until set): the plan counts on house use × (1 + margin) |
| `input_boolean.hba_strategy_planned_car` / `_car_grid` | `off` (no car in the plan / the grid only fills the car up to Minimum) |
| `input_boolean.hba_strategy_planned_car_preview` | `off` (on = the car is planned and shown, nothing is applied) |
| `input_number.hba_strategy_planned_car_minimum` / `_car_normal` / `_car_leftover` | `0` / `80` / `100` % |
| `input_text.hba_strategy_planned_car_home_days` | `Sat,Sun` (filled at HA start; empty = Sat,Sun, `none` = never; commas, English day names, any case) |
| `input_select.hba_strategy_planned_car_next_departure` | Auto (Not leaving / Leaving: back to Auto once that departure has passed) |
| `input_boolean.hba_strategy_planned_car_ask_normal` | `off` (on = evening question whether Normal may charge) |
| `input_select.hba_strategy_planned_car_normal_skip` | Auto (Minimum only ends once the next departure has passed, Min. until home day once a departure on a day the car was home has passed) |
| `input_select.hba_strategy_planned_car_priority` | Auto (Car first up to the car's Minimum; above it Balance per hour where the plan gets cheaper). Options: Auto, Car first |
| `input_boolean.hba_strategy_planned_car_battery` | off (charge the car from the batteries) |
| `input_number.hba_strategy_planned_car_battery_end` | 1 h (battery to car ends before the departure) |
| `input_datetime.hba_strategy_planned_car_latest_plugin` | 18:00 (unset counts as 18:00) |
| `input_text.hba_strategy_planned_sell_price_entity_id` | empty = sell at the buy price (net metering) |
| `input_text.hba_strategy_planned_battery_room_temp_entity_id` | empty = off (experimental: predicted cell temperature) |
| `input_boolean.hba_strategy_planned_skip_charge` / `_skip_sell` / `_skip_self_consumption` / `_skip_zero_import` | `off` (all strategies allowed) |
| `input_boolean.hba_strategy_planned_predict_night` | `off` (on = keep energy for the day after the known prices as far as its dearest hours are expected to pay more, October–March) |
| `input_boolean.hba_strategy_planned_car_solar_export` | `off` (the car only gets sun the plan would export when selling pays less than a kWh in the car is worth) |
| `input_boolean.hba_strategy_planned_debug` | `off` (on = a recorded copy of each plan in `sensor.hba_planned_strategy_debug`) |
| `input_text.hba_ev_charger_energy_entity_id` | empty (EV charger energy meter in kWh; lets a car hour stop at its planned kWh) |

| `input_select.hba_house_load_window` | `2 weeks` (history for the house-load profile; 1–4 weeks) |
| `input_text.hba_solar_power_entity_1` / `_2` | empty (solar power sensors in W — wiring, not reset by Apply defaults) |
| `input_text.hba_ev_charger_power_entity_id` | empty = `sensor.ev_charger_power` (must have long-term statistics; that one is recorder-excluded, so use the charger's own sensor) |

Average house load and the solar forecast entities are shared with Solar-aware and the Charge goal. The
average house load is only used while `sensor.hba_house_load_profile` has no profile.

## Labs: Presence per Floor

| Helper | Default |
|---|---|
| `input_boolean.hba_presence` | `off` (nothing is collected) |
| `input_boolean.hba_presence_motion` | `off` (on = every motion / occupancy / presence sensor on a floor counts too) |
| `input_text.hba_presence_floors` | empty = the first 4 HA floors |
| `input_text.hba_presence_sources` | empty (room trackers and binary sensors, comma-separated) |
| `input_number.hba_presence_arrival_delay` | `0` min (a floor counts as occupied at once) |
| `input_number.hba_presence_tracker_wait` | `0` = 2 min (a room tracker counts on a floor after 2 min there) |
| `input_number.hba_presence_hold` | `0` = 10 min (a floor stays occupied 10 min after the last source left) |

## Per-Battery SoC Cutoffs (all 6 slots)

| Helper | Default | Notes |
|---|---|---|
| `input_number.hba_marstek_m{1-6}_charging_cutoff_capacity` | `100` % | |
| `input_number.hba_marstek_m{1-6}_discharging_cutoff_capacity` | `13` % on a Venus E 3.0, `12` % otherwise | A Venus E 3.0 stops discharging itself just below **13.0 %** (it checks its reserve — 100 − app DoD, at least 12 % — against a whole-percent SoC). With 12 % HBA kept handing power to a battery that delivered 0 W. Apply defaults picks the value per battery from its device name. With a lower DoD in the Marstek app, set it to that reserve + 1. |

## Solar Forecast Entity IDs

| Helper | Default |
|---|---|
| `input_text.hba_strategy_solar_forecast_entity_id` | `sensor.solcast_pv_forecast_forecast_remaining_today` |
| `input_text.hba_strategy_solar_forecast_tomorrow_entity_id` | `sensor.solcast_pv_forecast_forecast_tomorrow` |
| `input_text.hba_strategy_solar_aware_forecast_entity_id` | `sensor.solcast_pv_forecast_forecast_today` |

> **Two separate helpers, because the two consumers need different things.**
>
> The first two feed the **Charge goal** (`solar forecast`) and the forecast/surplus
> sensors. They read only the **state** (kWh), so "today" defaults to
> `…_forecast_remaining_today`: the whole-day `forecast_today` keeps counting solar that
> has already been produced, so from midday onwards it makes the goal believe a large
> surplus is still coming and suppresses grid charging during the cheap hours.
> `remaining_today` shrinks as the day goes on and lets the goal fall back to the grid.
> Tomorrow has no "remaining" variant — the whole day is still ahead.
>
> The third feeds **Solar-aware** only (`sensor.hba_solar_charge_outlook` and
> `script.hba_strategy_solar_aware`). It integrates the `detailedForecast` attribute
> (half-hourly breakdown) over the remaining cheap slots, and that attribute exists only
> on `forecast_today` / `forecast_tomorrow`, and only when the Solcast integration's
> half-hourly detail attribute option is enabled. Pointing it at
> `…_forecast_remaining_today` puts the outlook in the `No solar detail` fallback
> (permanent Zero import). **This helper must be a whole-day sensor.**
>
> Leave `hba_strategy_solar_aware_forecast_entity_id` **empty** to inherit
> `hba_strategy_solar_forecast_entity_id` — that is the pre-split behaviour, so existing
> installs keep working untouched.

When either helper is **empty** (e.g. before `apply_defaults` has run), the forecast
is treated as **0 kWh** — the solar forecast charge goal will not reduce the charge
target, so the full battery capacity will be charged from the grid. Run `apply_defaults`
or set these manually in Advanced Settings before using the solar forecast charge goal.

## Solar-aware Strategy

| Helper | Default | Notes |
|---|---|---|
| `input_number.hba_strategy_solar_aware_forecast_threshold_kwh` | `20` kWh | Min. remaining solar forecast to activate Zero import |

## Frank Energie Entity ID

| Helper | Default |
|---|---|
| `input_text.hba_strategy_dynamic_frank_sensor_entity_id` | `sensor.frank_energie_prijzen_gemiddelde_elektriciteitsprijs_alle_uren_all_in` |

## Miscellaneous

| Helper | Default |
|---|---|
| `input_boolean.hba_control_is_debug_mode` | `off` |
| `input_boolean.hba_maintenance_mode` | `off` (on = a battery with RS485 switched off is left alone: no RS485 re-enable, no commands, no limit writes) |
| `input_select.hba_control_strategy_during_ev_charge` | `Full stop` |
| `input_text.hba_strategy_ev_saturated_entity_id` | `""` (empty — Charge PV runs whenever the EV charges; set to the EV side's saturated binary_sensor to gate it) |
| `input_text.hba_strategy_ev_sensor_entity_id` | `""` (empty) |

## Notifications

| Helper | Default | Notes |
|---|---|---|
| `input_boolean.hba_notifications_enabled` | `on` | Master on/off for all HBA notifications |
| `input_text.hba_notify_entity_id` | `""` (empty) | Target notify action — empty falls back to HA persistent notifications |

## Timed EV Charge

| Helper | Default | Notes |
|---|---|---|
| `input_boolean.hba_battery_assist_enabled` | `off` | Master on/off toggle |
| `input_datetime.hba_battery_assist_start_time` | `05:00:00` | Start of discharge window |
| `input_datetime.hba_battery_assist_end_time` | `07:00:00` | End of discharge window |
| `input_number.hba_battery_assist_min_soc` | `20` % | SoC floor — assist stops when average SoC drops below this |
| `input_number.hba_battery_assist_max_discharge_power` | `0` W | Max discharge power during assist; `0` = use battery hardware maximum |
| `input_text.hba_battery_assist_car_connected_entity` | *(empty)* | Optional: entity (`on` = car connected). If empty, condition is ignored |
