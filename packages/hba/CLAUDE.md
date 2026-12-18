
## Predicted cell temperature (EXPERIMENTAL, 2026-11-24)

Setting `input_text.hba_strategy_planned_battery_room_temp_entity_id` (empty / unknown = off, nothing extra
runs; prod: the garage sensor `sensor.environment_sensor_onbekend_temperature`). In the planner, right after
the per-battery BMS rows (`ns_p.bats`): per later slot and per energy level, the warmest cell per battery =
room + (cell now − room) × e^(−0.186 × hours ahead) + 3.81 °C per AC kWh above the stored energy of now ×
e^(−0.186 × hours ahead / 2), then the row with the BMS hysteresis (+0.75 up / −3.5 down from the row of now).
A slot whose rows differ from now gets its own key (`cell.at`, `cell.rows`): its own per-level power
(`ns_p.plc` / `ns_p.pld`), slot ceiling (`sl.pc` / `sl.pd`, `sl.pk`) and reach tables (`reach.c[key@hours]`).
Summary `cell`: room, slots with other rows, `tp` = warmest cell at each slot start at this plan's energy.
Why "above the energy of now" (dev tests 11-24): (1) the warmth of a first plan given to a second dropped the
hours that made it (02-05 h at 10 A -> all at 05 h at 30 A); (2) warmth from the low point of the plan in force
flipped between two plans at every re-plan. Now it never counts more warmth than its own charging gives;
cautious in the evening before a Sell and with charging far ahead (decay over half the hours ahead), close at
the low point. Dev, 3 fake batteries, cells 3 °C, 0.1 kWh stored: room 5 °C -> 03-04 h at 10 A then 05 h 4.27
kWh (30 A); room 0 °C -> 10 A all night. On prod (4 batteries, power groups) the first version took 2.3-2.5 s
per plan against 1.1-1.35 s off (11-24 18:02-19:00). Speed-up 11-24 (same plan on dev): a battery's cell
temperature read once per plan, its rows looked up per 0.1 °C and kept (`cell.memo`), the power of each level
worked out once per set of rows (`jobs`, `pw`), slots with the same power per level share one key and one pair
of reach tables (`p0` = now, `p1` ...). Dev: 0.71 -> 0.46 s on, 0.35-0.41 s off.

## Backward pass speed-up (2026-11-24, same plan)

Dev timing per part (11-24): the backward pass was 0.30 of 0.35 s. Two changes, both only in the backward pass
(the forward pass, which names the strategy, still weighs every option):
- Partial Charge / Sell targets: their cost is linear in the target level j plus V[j] (Charge in between imports
  all of net; Sell in between exports dis - d + u with the sun exported = u), so per slot two lists `wl.c` /
  `wl.s` and the best target of a level = min of a slice. Car partial targets keep the loop (the 0.7 kWh
  minimum is an exact threshold per j).
- u = 0: Charge PV = Full stop and Self-consumption = Zero import except the tie-breaker; the twin with the
  higher tie-breaker is skipped.
Proof: `cmp_plan.py`-style render of the template at a fixed time in 7 situations (no car, car preview, battery
to car offered, cold cells with prediction, with and without car), inputs re-set until stable (the fake
batteries overwrite test states on their poll); old vs new identical within 1e-9 in plan and summary.
Dev: 0.35 -> 0.15-0.21 s without the prediction, 0.46 -> 0.33-0.36 s with it.

## Price outlook (2026-12-13, `hba_price_outlook.yaml`)

- Separate function by user request: `input_select.hba_price_outlook_mode` Off (nothing runs) / Preview (calculate
  + one Logbook line a night) / On (Planned uses it). Planned only reads `sensor.hba_price_outlook` attributes
  `factor` + `margin` at the end value, and only in On; `summary.end_outlook` shows the value used.
- **Rule since 2026-12-18 (user idea, replaced the weekday average):** next night's cheapest = factor x price of the
  horizon's last hour (mean of the slots in it). factor = sum(next night min) / sum(23:00 price) over the 60 days,
  >= 14 pairs; none April-September (user: summer the sun fills the room). Planned computes it at every plan, so a
  horizon that moves to tomorrow 23:00 at ~13:00 uses tomorrow's 23:00 price at once. Backtest (prod prices, winter,
  factor from the 60 days before): 32 fills, 90 % right, ~EUR 2.15 per kWh of room per winter; a fitted line a + bx
  gave the same. The weekday rule: 3 of 9 right in prod's check (28 nights up to 12-18; lagged the falling level).
- Dev test 12-18 23:46: factor 0.919, check 28 nights 6 fills 6 right +0.29; On: end value 0.241 -> 0.273 =
  (0.919 x 0.289 / 0.83 - 0.02) x sqrt(0.83); plan status OK, rows unchanged (dev batteries already fill).
- Nightly 00:20 (`hba_price_outlook_update`): `recorder.get_statistics` of the price sensor
  (`input_text.hba_strategy_dynamic_frank_sensor_entity_id`), 60 days, types mean + state (Frank is
  state_class total: only `state`). Per day value = min(night min / eta + wear, avg of 4 dearest 07-24), used
  by the check. eta / wear from Planned's last summary.
- End value with the outlook: (value - wear - 0.02) x ed, value = predicted night / eta + wear, only when higher
  than end_b x ed. Margin 0.02 from the
  backtest (58 -> 68 % right). Backtest + numbers: private repo `tests/price_predict/backtest.py`,
  `claude-memory/hba-backlog.md` "2026-12-13 — Price prediction".
- `check` replays the rule on the last 28 nights with 1 kWh a night (fills / right / net EUR): the success
  criterion before switching On on prod (>= 65 % right and net > 0 after 4 weeks of Preview).
- Dev test 12-13: 60 days used, Monday 0.407 (real Mon 0.37-0.43); On: end value 0.286 -> 0.358 = (0.413 - 0.02)
  x sqrt(0.83); plan rows unchanged on dev (batteries already full and selling Monday).
