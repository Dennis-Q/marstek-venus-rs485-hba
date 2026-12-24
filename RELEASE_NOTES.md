# HBA Release Notes

HBA version numbers follow the pattern **`{HBC-version}-r{N}`**. The HBC version indicates
which upstream release HBA is aligned with; the revision `r{N}` is the HBA build number and
**always increases** — it does not reset when HBA aligns with a newer HBC version (e.g.
`v4.10.1-r21` → `v4.15.1-r22`, never `v4.15.1-r1`).

For upstream changes in each HBC version, see the
[HBC Release Notes](https://github.com/gitcodebob/marstek-venus-rs485-node-red/blob/main/RELEASE_NOTES.md).
This document covers HBA-specific changes only.

---

## Unreleased (dev builds report v4.10.1-r29)

### Added

- **Preview: a new dashboard with levels and help** (`lovelace/hba_dev.yaml`, URL `/hba-dev/`; optional). A *Level*
  badge at the top of every view (Basic / Advanced / Pro / Debug) decides which cards show: Basic keeps the everyday
  settings, Advanced adds the tuning, Pro the diagnostics, Debug the raw data next to the feature (Planned internals,
  savings sensors; back to Pro after an hour). A *Help* badge switches the long explanations on (off again after 30
  minutes); without it you see one short sentence. Plus a *Most used* view. Installed with the `dev` branch only, with
  its two settings (`packages/hba/hba_dev_dashboard.yaml`); a release updates it when it is already there; it shows
  once registered as `hba-dev` in `configuration.yaml` (README "HBA dev dashboard"). `battery_assistant.yaml` stays
  the main dashboard.
- **Planned: predict the next night's price** (Prices, off by default, October to March). After a cheap night the plan
  could use the stored energy the next morning, because it did not know yet that the day after would be dearer. On =
  it expects the night after the known prices to cost about 0.92 × the last 23:00 price, and the day after to look like
  the last known day. It keeps energy only as far as that day's dearest hours are worth more, and never counts a kWh
  for more than charging it again. A dearer hour today still uses or sells it. The Planned view shows the expected price under the plan,
  compared with the night before it, also with the setting off.
- **Planned: Never Self-consumption** (Strategies the plan may use, off by default), next to Never Zero import. Both
  on = the battery is not used for the house: only Charge, Charge PV, Sell, battery to car and Full stop
  remain, and a Sell must pay for itself. Without a valid plan HBA then runs Charge PV, not Self-consumption.

### Fixed

- **Planned: Never Zero import** could still show and run Zero import in an hour in which the sun was expected
  to cover the house. Now Full stop.

### Changed

- **Savings view: history per day under each block.** The tiles open the sensor's running total when clicked (the
  statistic card has no tap action), which showed a confusing number; each block now has its own bar chart of
  the last 30 days right under its tiles, so you see on which days it gained or lost. With the EV project
  installed (0.2.21 or later) a **Car compensation** block shows what charging a compensated car gained
  (`sensor.ev_compensation_gain`); hidden without it.
- **Planned: no short stop at the hour change for less than a cent.** Batteries that reach their Charge target in
  the last 5 minutes now go straight on into the next Charge hour when that hour is at most €0.01/kWh cheaper (was:
  only when it was not cheaper; Sell the same the other way round). A car hour whose kWh are in keeps charging
  in its last 10 minutes when the next hour is also a car hour, at most €0.01/kWh cheaper. Before, both stopped for
  8 s to 8 min and started again at the hour, two extra charger switches for a gain of less than a cent.

---

## v4.10.1-r28 — December 2026 — Major

**Major release:** the dashboards change places and a few things need a step from you. Read *Upgrading* first.

### Upgrading from r27 — read this first

- **Dashboards swapped.** `lovelace/battery_assistant.yaml` (`/home-battery-assistant/`) is now the full HBA
  dashboard (the former preview: Planned, Car, Savings, decision log, Labs). The former main dashboard, close to
  HBC's layout, is the optional `lovelace/battery_assistant_hbc.yaml`; register it as `hba-hbc` if you want to keep
  it (README *HBC-based dashboard*). The installer no longer updates `lovelace/battery_assistant_preview.yaml`:
  remove that file and its `hba-preview:` entry in `configuration.yaml`, then restart HA. See *Changed*.
- **Battery files: replace them** (recommended on HA 2026.12): it stops the "Received invalid sensor state:
  unknown" errors. The installer puts the new ones next to yours as `.new`. See *Fixed*.
- **Flow label texts changed** (table under *Changed*). Only if your own automations or cards compare with them.
- **HBC coexistence file:** the installer now decides by itself whether it is needed and offers to remove it when
  HBC is gone. Afterwards delete the `hba_hbc_*` entities HA shows as "not provided". See *Changed*.
- **Removed:** `input_number.hba_control_debug` (unused); delete it if HA lists it as not provided.

#### Labs presence renamed (only if you use it)


- **Labs presence has new entity IDs without "labs"**, so they can stay the same if the feature ever leaves Labs:
  `hba_labs_presence*` → `hba_presence*`, `hba_labs_floor_N_*` → `hba_presence_floor_N_*`,
  `hba_labs_home_occupancy` → `hba_presence_home_occupancy`. The file is now `hba_presence.yaml`; the installer removes
  `hba_labs_presence.yaml`. Nothing to do if you never switched Labs presence on.
- **Keep your presence history:** before updating, rename the five occupancy sensors in Settings → Entities
  (`sensor.hba_labs_floor_1_occupancy` → `sensor.hba_presence_floor_1_occupancy`, floors 2-4 and `home` the same).
  After the update, delete the old `hba_labs_*` entities (no longer provided), then rename the new occupancy sensors
  that got `_2` to the name without `_2`: they continue the history. Without these steps the history starts again.
- **Set the presence settings again** (on/off, motion, floors, sources): they are new helpers.

### Fixed

- **No control while Home Assistant stops.** During a restart the battery entities go away a few seconds before HA
  is done, and HBA kept running on them: battery commands into entities that were gone and decision log lines such
  as "Zero import (empty) → Full stop" and "No plan: No battery data" (seen 14 December). A new sensor
  `sensor.hba_ha_stopping` holds the time HA started to stop; the control loop, the Planned plan and its decision log
  skip for at most 60 seconds after it, or until HA has started again. The plan made at the start still runs.
- **Decision log: "no change" no longer hides a car change in later hours.** Only the running and next hour
  are compared, so a re-plan that added car charging for the night was logged as "no change". The line now
  ends with "now and next hour unchanged", and when the plan's car energy moves by 0.5 kWh or more it adds
  e.g. "car 0.0 → 11.3 kWh".
- **Insights → Limits now names the BMS when the BMS share set a battery's limit.** With *Share BMS shortfall in
  power groups* on, a battery the BMS slows down (cold cells, near full) was sometimes shown as limited by its
  power group, although the group was far below its max: the limit the group wrote is the BMS power, and the
  battery voltage moving a few watts decided which name the row got. It now says BMS; Power group only when the
  group's own split is lower.

- **No more "Received invalid sensor state: unknown" errors on HA 2026.12.** The battery files' cell voltage delta,
  lifetime / monthly round-trip efficiency and remaining capacity sensors wrote the text "unknown" when there was
  nothing to calculate (at a start, or a battery that never charged); HA 2026.12 logs an ERROR for that on a sensor
  with a unit. They now report no value, which shows as unknown as before. Replace your battery files to get it.

- **README: which solar forecast integrations work.** The charge goal works with any kWh forecast sensors; Planned
  and Solar-aware need Solcast (its half-hourly `detailedForecast`). The README said any integration works.
- **Planned view: the car's Departure (hour) no longer changes by a scroll on a phone.** It shows the hour; tap it
  to change it in a dialog (a scroll over the slider had set the departure to 00:00).
- **No false "battery not responding" right after a power-group leader change.** When a group hands the lead
  to another battery, the old leader's max discharge (or charge) power drops to its follower share, e.g.
  2500 → 1100 W, and the battery gives that while its command may still be higher for a minute or two. The
  check now also takes the battery's own max power register as what it can do, the same way it already took
  the BMS limit (prod 26-11: M1 alerted at 19:02 and cleared 26 s later).
- **Planned: no small top-up Charge hours after a full charge.** After a full charge a battery often reads
  98.9-99 % instead of 100 %, so the plan saw ~0.1 kWh of room and planned a tiny Charge (e.g. at 13:00
  before a Sell; also rows like "Charge 8.9 → 8.9 kWh"). A battery HBA already counts as full (within 1 % of
  its charge cutoff, or its BMS at 0 A) now counts as at its cutoff in the plan, in Planned's Charge / Sell
  targets and in the solar-for-the-car target.
- **Car question at every plug-in.** With *Ask before Normal* on, a plug-in asked about Normal only between
  the reminder time (default 20:00) and 22:00. Before it, the question waited for the reminder; after 22:00
  it waited for the next day's, and with no answer the car charged Normal that night. It now asks right after
  every real plug-in, whatever the time; the reminder still asks when no question went out that day.

### Added

- **Labs presence: three timing settings** (0 = today's behaviour). *Arrival delay*: a floor counts as
  occupied only once someone is still seen there that many minutes after arriving, from any source on the
  floor (hallway motion, then the kitchen), so a short visit such as fetching a coffee or the dogs' leash does
  not count; meant for heating per floor. *Tracker wait* (default 2 min): how long a room tracker must stay
  on a floor before it counts. *Hold* (default 10 min): how long a floor stays occupied after the last source
  left (motion-only installs may want longer, mmWave shorter). New attributes `arrived` and `confirmed` on
  `binary_sensor.hba_presence_floor_N_occupied`. Changing a setting changes what the occupancy history means
  from then on.

### Changed
- **The preview dashboard is now the HBA dashboard** (user 2026-12-09). `lovelace/battery_assistant.yaml`
  (`/home-battery-assistant/`) now has everything the preview had: Planned, Car / EV planning, Savings, the
  decision log, Labs. The former main dashboard, close to HBC's layout, is kept as the optional
  `lovelace/battery_assistant_hbc.yaml` (register it as `hba-hbc`, see README "HBC-based dashboard"); a banner
  on it says which HBA features it lacks. The installer no longer downloads
  `lovelace/battery_assistant_preview.yaml` and reminds you to remove an old copy and its `hba-preview:` entry.
  The suggested sidebar icons follow the dashboards: `mdi:home-battery` (was the preview's) for the HBA
  dashboard, `mdi:battery-charging` for the HBC-based one; change the `icon:` in your `configuration.yaml` if you like.

- **The installer decides about the HBC coexistence file by itself.** It installs or updates
  `hba_hbc_coexistence.yaml` without asking when Home Battery Control is found where HBC's guide puts it:
  `packages/house_battery_control.yaml` / `house_battery_control_config.yaml`, or HBC entities in the Node-RED
  add-on's `flows.json`. Not found: it asks; answering no writes `packages/hba/.no_hbc`, so it does not ask again
  (delete that file to be asked). An installed coexistence file without HBC: it asks whether to remove it and moves
  it to `hba_hbc_coexistence.yaml.removed`. Before, an installed coexistence file was always updated, also long after
  HBC was removed. After a removal, delete the `hba_hbc_*`, `hba_take_control`, `hba_yield_to_hbc` and conflict guard
  entities that show as "not provided".
- **`script.hba_apply_defaults` no longer sets the HBC Node-RED add-on slug.** It named an entity of the optional
  coexistence file, which Spook reports as an unknown entity on installs without that file. The handoff scripts
  now use the standard slug `a0d7b954_nodered` while `input_text.hba_hbc_nodered_addon_slug` is empty; a slug
  you entered yourself is kept.
- **Planned: the battery covers the house at break-even.** In the choice between Full stop and Zero import /
  Self-consumption, the wear cost no longer counts on what the battery gives the house, so the battery covers the
  house as soon as a stored kWh saves more than it is worth later. Zero import also covers what the house uses
  above the forecast. The plan's cost still includes the wear. Example (prod, wear 0.01): an evening at 0.50 buy
  with a night refill at 0.39 was Full stop, now Zero import. Measured: the batteries are as efficient at evening
  house loads (91-92 %) as at Sell power (92 %).

- **Planned charges from the grid as early as it pays.** Each hour of waiting now counts as 0.15 ct per kWh, so a later
  hour has to be really cheaper (3 hours: 0.45 ct) to get the charge. Before, hours that cost the same got the charge in
  any order, and a night could stop after 20 minutes while the last kWh were left for the hours where cold cells near
  full charge slowly. Charging early leaves time to catch up and warms the cells sooner. The waiting
  cost only steers the choice: the plan's cost and the savings stay at the real prices.
- **Planned view: "↳ Full stop from ~HH:MM" after a Charge counts with the power the BMS allows** (cold cells above
  ~70 % SoC: 15 A / 10 A), so a Charge that needs the whole hour no longer shows an early stop.
- **Planned car hours on Auto: no more switching between Car first and Balance.** Balance is used from
  5 cents cheaper (was 2), and once chosen it stays until Car first is 5 cents cheaper. On a night with flat
  prices the two are a few cents apart, and Auto switched between them at almost every new plan, also while
  the car was charging (its rate jumping between full power and Balance's low rate).
- **Car comparison table (Cars view): compensation and net.** For a car whose home charging is compensated
  (EV project), the table under *Car hours next to the batteries* now has two more rows: *Compensated* (car kWh
  × the car's max price) and *Net for you* = car cost − compensated + what the car costs the batteries compared
  with No car (− = you gain). It shows whether charging the car at home pays, or a free charger elsewhere is
  better. Shown when the No car column is worked out (Insights mode or priority Auto).
- **Planned: a full battery in a sunny hour is Charge PV, not Full stop.** When nothing goes in or out, the
  plan names the hour Charge PV if the sun is up and storing it is worth more than exporting it; that now
  includes a full battery. If a load takes a little out, Charge PV refills it from the sun, where Full stop
  exported the sun. Full stop stays when exporting the sun is worth more, and at night.
- **Clearer flow labels** (Overview *Flow* / *Executing*, the history of `sensor.hba_active_strategy`,
  Insights *Flows used*). One arrow style (" → "), the last part is always the name of what runs, and a reason
  sits in brackets on the step that decided it:

  | Before | Now |
  |---|---|
  | Charge PV → Self-consumption (charge only) | Charge PV |
  | Charge PV → Full stop | Charge PV (full) → Full stop |
  | Charge → Self-consumption (sun refills battery) | Charge (sun refills) → Self-consumption |
  | Zero import → Full stop (SoC at minimum) | Zero import (empty) → Full stop |
  | Standby / peak shave → Self-consumption (import) / (export) | Standby / peak shave (import limit) / (export limit) → Peak shaving |
  | EV stop trigger | EV charging → Full stop |
  | EV stop trigger — Peak shave active | EV charging → Standby / peak shave |
  | During EV charge → Charge PV → … | EV charging → Charge PV |
  | Planned → Car — Grid overflow → Self-consumption | Planned → Car (grid overflow) → Self-consumption |
  | Timed EV charge — Grid overflow → Self-consumption | Timed EV charge (grid overflow) → Self-consumption |
  | Planned → Car from the batteries → Discharge to EV | Planned → Car → Discharge to EV |

  Only the text changes, not what the batteries do. If you have your own automations or cards that compare
  with one of the old texts, update them.
- **Planned: follows the battery's BMS tables.** The Venus E 3.0 BMS sets its charge and discharge current
  from two tables (temperature of the warmest cell × SoC), now read from its firmware (BMS 115). The plan
  used "30 A below 12 °C (coldest cell)" at any SoC. Now every energy level gets what the BMS allows there:
  e.g. at 10-15 °C 70 A up to 70 % SoC and 30 A above (one morning a battery dropped to 30 A at 72 % and
  12.6 °C, which the plan did not expect), 10 A below 5 °C, 5 A below 0 °C, 40 A discharging below 20 % SoC
  when under 10 °C. A charge that crosses 70 % or 90 % SoC is planned slower from there. With *Share BMS
  shortfall* on, the other batteries of a power group are counted at the power they then get.
- **Planned, experimental: predicted cell temperature for batteries in a cold room** (off by default). New
  setting *Battery room temperature sensor* (Planned view, Cold batteries;
  `input_text.hba_strategy_planned_battery_room_temp_entity_id`). The BMS lets much less in when the cells
  are cold (Venus E 3.0: 10 A at 0-5 °C, 5 A below 0 °C), and charging warms them (about 3.8 °C per kWh per
  battery). Until now the plan kept the temperature of now for every later hour, so on a freezing night it
  spread the charge over too many hours or gave up part of it. With the sensor set, the plan predicts each
  battery's warmest cell per hour and per stored energy (cooling toward the room, warming by what it charged
  since the lowest point of the plan) and gives every hour the BMS limit it expects there. The Planned view
  shows the room temperature and the warmest cell expected per hour; Insights → *Cold batteries per hour*
  shows per hour the warmest cell, the max charge power and what a Charge before the cheapest Charge hour costs
  extra (for the hour, and per kWh). When a Charge hour starts with cold cells and a cheaper Charge hour with
  more charge power follows within 6 hours, the decision log line says so, e.g. "Runs Planned → Charge. Cold
  cells: warmest 3.0 °C, max 1.6 kW; the plan expects 4.7 kW at 05:00. Costs +€0.03 (€0.017/kWh) vs charging
  at 05:00." After an HA start the plan is made again once the room temperature sensor has a value (a
  Zigbee sensor comes back about a minute later; re-plan reason "room temperature back"). Batteries indoors:
  leave it empty (nothing extra is calculated).
- **Planned calculates about twice as fast, same plan.** HA waits while the plan is made (prod: 1.1-1.4 s,
  more with the car or the cell prediction). The best partial Charge / Sell target is now found in one step
  instead of trying each level, and hours without sun skip options that cost exactly the same. Dev: 0.35 ->
  0.2 s per plan; seven test situations (with and without car, battery to car, cold cells) gave the same
  plans to the last digit.
- **BMS limit log names the warmest cell.** The *HBA BMS* Logbook line said "Coldest cell"; the BMS picks
  its limit by the warmest cell, so the line now shows that one ("… Warmest cell 5.2 °C, SoC 25 %.").
- **Power groups, BMS share: up to ~200 W more for the other batteries.** A battery held back by its BMS
  counted as its BMS power + 100 W, rounded up to the next 100 W; it now counts as its BMS power (current
  limit × battery voltage). Example (prod, 30 A at 53.4 V = 1602 W): it counted 1800 W, so the other battery
  in a 3600 W group got 1800 W; now it gets 1998 W. Measured on prod: a battery never charges above its BMS
  power, and its own limit is that value too, so the group still never goes over its max power.

### Removed

- **`input_number.hba_control_debug` ("Debug value").** Taken over from HBC, but nothing in HBA (or HBC's own
  flows) ever wrote or read it. HA may list the old entity as no longer provided; remove it there if you like.
  PID tuning uses Insights mode and the PID values (error signal, PID output, P / I / D terms).


---

## v4.10.1-r27 — November 2026

### Upgrading from r26 — read this first

- **Battery files:** no change since r26 (if you skipped r26, replace them as its upgrade notes say).
- **Car hours priority *Balance* is removed.** A setting still on *Balance* falls back to *Auto*, which now
  chooses Balance per car hour when it is cheaper. Options: Auto, Car first. See *Changed*.
- **Spook users:** with fewer than six batteries Spook reports *Unknown entities* in several HBA
  automations, a script, a few template sensors and both dashboards. HBA works fine; see the README section
  *Known limitation: Spook repairs for batteries you don't have* for why and how to ignore them once.

### Added

- **Labs presence: which motion sensors count per floor.** The floor *Present* sensors have a new attribute
  `motion_sensors`: every motion / occupancy / presence sensor on that floor that counts (on or off), so you
  can check that a new sensor is picked up. It changes only when a sensor is added or moved; `by` still
  names the ones that are on as one entry, *Motion sensors*.
- **Preview dashboard, EV Charge view: Insights mode badge at the top.** The Car section's comparison of
  Car first / Balance / No car needs Insights mode; the badge shows whether it is on and turns it on.

### Changed

- **Planned: car hours priority decided per hour.** Up to the car's Minimum the car now always goes
  first. Above it, *Auto* tries Balance (the batteries leave the car its 6 A minimum) only in the car hours
  where the batteries charge from the grid next to the car, and keeps it only when the whole plan is more
  than 2 cents cheaper. At runtime Balance follows the running hour, not one choice for the whole plan.
  **The option *Balance* (every car hour) is removed**: set by hand it could cost more than Car first
  (Normal spread over 4 hours). A setting still on Balance falls back to Auto. Options now: Auto, Car first.
  The Car section shows the Balance column with its number of hours.

- **Decision log: the car's targets by name.** A re-plan because the car reached a target now says which,
  e.g. "car reached Normal and Leftover (100 %)", instead of "car targets reached 1 → 3".
- **Decision log: your car choices.** Each answer to the car question gets a line ("Car question answered:
  Not leaving (Next departure)"), and so does a choice going back to Auto after its departure. The re-plan
  after a car choice (plugged in / out, next departure, Normal from the grid, departure time) is now always
  written, also when the running and next hour stay the same: a Not leaving answer at 20:00 moves the
  night hours and left no line. Car SoC steps are still only written when they change those hours.
  A *settings changed* re-plan now names the setting that changed, with the old and new value, from the
  dashboard or an answer alike: "settings changed (Planned: car next departure: Auto → Not leaving)",
  "settings changed (Planned: efficiency: 85 → 80)". Every Planned setting counts (the planner's own
  settings, the car's, the solar forecast and price entities). The plan sensor has a new attribute
  `plan_setting` with that text.
- **Decision log: a re-plan that changes nothing is one short line.** When the running and next hour stay
  as they were, the line ends with "no change" instead of repeating both hours: what runs or was already
  planned is no new decision.
- **Decision log: the latest plug-in time passing is named.** With battery to car on and the car not
  plugged in, the plan stops counting on the car at its latest plug-in time and re-plans. The line now reads
  "Re-plan, latest plug-in time 18:00 passed (car not plugged in)" instead of "car changed (battery to car
  before the latest plug-in True → False)", which read as if something happened to the car.

### Fixed

- **No false "battery not responding" when the BMS or a full battery slows it down.** The alert now
  compares what a battery delivers with what it can deliver: its command, or less when its BMS current
  limit × battery voltage is lower (one cold evening the BMS cut discharge to 40 A at 17-24 % SoC, three
  batteries gave exactly that and each raised the alert). Near full a charging battery slows down below its
  BMS limit by itself, from about 95 % on a cold day: the alert now skips it from 6 % below the charge
  cutoff instead of 3 %. A battery that gives much less than its BMS allows still raises the alert.
- **Planned: cold batteries planned at their winter charge power.** Below about 10 °C the battery's BMS
  allows only ~30 A (~1.6 kW instead of ~2.5 kW), all through a cold night's charge. The plan counted the
  full power for every hour after the running one, so on a cold night it planned too much into the last
  cheap hour and ended short (one night 1.1 kWh). A battery whose coldest cell is below 12 °C now counts at
  30 A for the later hours; when it warms up the next re-plan counts it at full power again. The plan
  summary lists the batteries counted cold (`cold`).
- **Planned: the car can start at the beginning of a car hour.** In the first 2 minutes of a car hour,
  until the car charges, the batteries already keep the car's room on its phases. Before, they charged at
  full until the car drew power, and with a busy phase the charger's own load balancing could refuse the
  start: on one night the car started 12 minutes late, when a house load stopped.
- **Planned: battery charging next to the car planned as it really runs.** In a car hour the plan counted
  the car at its power and left out the house, so it expected more battery charging next to the car than
  the phases allowed (one night 3.1 kW planned, 2.5 kW real, 0.8 kWh less stored). It now counts the car at
  *EV max current* when that is higher, as the batteries do while it charges, and takes the house's average
  use (minus sun) off the room on the battery phases, for Car first and Balance alike. Auto may now pick
  Balance in a few more hours: Car first loses more room than Balance.
- **Car section: Car first / Balance / No car compared over the same hours.** *Batteries store* and *cost
  out* were counted per column over that column's own car hours, so a Balance plan with three car hours
  was compared with Car first and No car over two, and No car seemed to store less. All columns now use
  one window, from the first to the end of the last car hour of either choice; the row names it.

---

## v4.10.1-r26 — November 2026

### Upgrading — read this first

- **Replace your battery files** (`marstek_m*_modbus_tcp.yaml`). The installer never overwrites them; it
  puts the new ones next to them as `.new` and warns. Copy each `.new` over your file (keep your own IP
  address and slave id). They read the BMS discharge limit at the right scale (it read ten times too low),
  read the BMS limits every 60 s, use `timeout: 5` and poll slow values less often. See *Fixed* below.
- **From r23:** install r25 first if you can: r26 no longer converts the savings running total of r23. Without that
  step it still works, but *Saved* dips once by the value of the energy below the cutoffs (~€0.35 per
  battery) the first time the batteries run empty, and the sensor's own value keeps its start offset.

### Added

- **Planned decision log.** Each decision of Planned writes one line to the HA Logbook (name *HBA
  Planned*; filter on `sensor.hba_decision_log`, or see the **Decisions** card at the top of Insights in
  the preview dashboard), so a stop or a start can be explained
  later: the re-plan reason with what changed (e.g. *new prices or forecast (solar today 3.1 → 4.2 kWh):
  13:00 Charge to 4.95 kWh at €0.21 (for a dearer slot later) (was Charge to 3.52 kWh)*), Charge / Sell /
  Car done with the stored energy, and every change of what runs (*Runs Planned → Charge done → Full
  stop*). A re-plan that changes neither the running nor the next hour writes nothing, unless a setting,
  the refresh icon or an HA start caused it. Only while Planned is the strategy.
- **BMS limit log.** A Logbook line (name *HBA BMS*, on `sensor.hba_decision_log`) when a
  battery's BMS starts or stops limiting its charge or discharge power (cold cells, near full or empty),
  with the current, the power it allows, the battery's own limit, the coldest cell and the SoC. A level
  must hold 2 minutes, as for the BMS share; levels that still allow the battery's own limit write
  nothing. Works with every strategy.
- **Power limit log.** A Logbook line (name *HBA Limits*, on `sensor.hba_decision_log`) when the batteries
  start or stop running at the main fuse, car first, Balance or BMS limit — the same moments as the
  Overview's "limited" line — with the power they can do and, with Planned in a Charge / Sell / Car hour,
  the power the plan counted on. Works with every strategy.

- **Maintenance mode** (`input_boolean.hba_maintenance_mode`, default off; Advanced
  settings → Battery maintenance). For a battery that support works on: switch it on, then switch RS485
  off on that battery. HBA no longer switches RS485 back on and leaves that battery alone: no commands,
  no limit-register writes, no work-mode change, and its share goes to the other batteries. In a power
  group its own max charge / discharge power stays reserved (or its register, when higher), because HBA
  does not know what it will do. A warning banner shows while the option is on; the RS485 alert comes
  once with the maintenance text. A battery that restarts meanwhile also stays at RS485 off. Switching
  the option off switches RS485 back on at once.
- **Power groups: share BMS shortfall** (`input_boolean.hba_power_group_bms_share`, experimental, default
  off; Power groups settings). When a battery's BMS allows less than its own max power — cold cells (below
  ~5 °C a Venus E 3.0 allows 30 A, about 1.6 kW), or nearly full / empty — HBA counts it at what the BMS
  allows (current limit × battery voltage + 100 W) and gives the rest of the group's power to the other
  batteries. Example: group 3600 W, cold leader at 1.6 kW: the other battery gets 1900 W instead of 1100 W.
  Only from 200 W below the own limit and once the BMS level has held 2 minutes, so the registers are not
  rewritten at every small change; lowering first, as always. Charge and discharge. The planner keeps
  planning later hours with the full limits (`charge_nominal` / `discharge_nominal`). Needs the battery
  files with the discharge-limit fix below.
- **A battery with RS485 off gets no share** (Full control, also without the option): it ignores every
  command, so its share goes to the other batteries, also in the seconds after a restart until RS485 is
  back on. The limit source shows *RS485 off* for it.

- **Planned: charge the car from the batteries** (`input_boolean.hba_strategy_planned_car_battery`, default
  off; needs the EV project with *Follow assisted*). A new plan action **Car** (🔋→🚗 in the plan table):
  the batteries cover the house and the rest goes into the car, when a battery kWh is worth more there
  than sold, used in the house or kept. A kWh in the car is worth the all-in price of a grid car hour it
  replaces (that hour then charges less); above those hours, up to Leftover, the max price
  for a car whose charging is compensated (new per-car switch in the EV project) or else the cheapest known
  price — never more than refilling the batteries from the grid would cost, so the plan never buys for
  the car through the batteries. With *Allow grid charging for Normal* off, grid energy bought after
  plug-in never goes to the car. It runs through the Timed EV charge push (same guards, the EV project's
  `assisted_battery` mode) at the house's expected use plus the car's charge power; with an energy meter
  on the charger the push stops when the car has that hour's kWh, and the batteries cover the house for
  the rest. It pauses while the plan is out of date or the P1 meter is lost. New settings: *ends before departure* (hours, default 1;
  grid car hours run up to the departure) and *latest plug-in time* (default 18:00: until then the plan
  may keep battery energy for a car that is not plugged in yet; at that time without the car it is free
  again). With the switch on, the car question also comes at plug-in when Normal is already in, as long
  as the car is below Leftover, and at the reminder time only when it did not ask yet that day.
  The Car section shows what the batteries give, its value and cost.

### Changed

- **Planned: "Allow grid charging for the car" is now "Allow grid charging for Normal"** — the same
  switch and entity; it always meant the grid above Minimum.
- **Planned: plan out of date is no longer silent.** When no new plan could be made for the running
  slot (usually an error in the plan calculation), Planned already ran Self-consumption; now
  `binary_sensor.hba_plan_out_of_date` turns on, with a banner in the Overview, a notification
  *Planned has no current plan* and a resolved message when a plan is made again (also checked after
  an HA start or automation reload).
- **Planned: Car first vs Balance side by side** (with a Difference column, the car's price per kWh and the batteries' cost out after the car hours, and a *No car* column: the same plan without the car, with a line saying what the car costs the batteries — a third calculation, ~0.2 s, only in plans with car hours next to charging batteries). With car hours next to charging batteries the plan
  now always works out both choices (also when one is set by hand) and the Car section shows them in a
  table: car hours and kWh, car cost, what the batteries store in those hours, batteries + house, kWh
  that do not fit, total — plus which one runs and by how much. Insights (Planned — decisions) gets two
  lines: the car SoC that is being kept while the car integration has none (EV project), and the
  re-plans of the last 24 h counted by reason (new reason *car changed*, split off from *new prices or
  forecast*).
- **Planned with the car: car hours priority** (*Car hours with charging batteries*, Car section,
  `input_select.hba_strategy_planned_car_priority`). In an hour where both the car and the batteries
  charge from the grid (Charge alongside EV): **Car first** = the car at full power, the batteries the
  room it leaves (as before); **Balance** = the batteries leave the car its 6 A minimum + 1 A per phase,
  so the charger slows the car instead of pausing it; the car counts at its minimum (4.1 kW; a 1-phase car 1.4 kW, from the EV project's car info) and gets
  more hours. **Auto** (default) works out both and keeps the cheaper one (batteries + car, car kWh that
  no longer fit at the max price; Balance only when it saves more than 2 cents). The Car section shows
  which one runs and both totals. With a fixed choice the other one is only worked out while Insights mode
  is on, and so is the *No car* column (each is one more plan calculation, during which HA waits); the
  Car section says so. At runtime Balance is a mode of Charge alongside EV
  (`binary_sensor.hba_ev_charge_alongside` mode *Balance*, room in `sensor.hba_phase_room` `ev_bal_w`,
  limit source *Balance Lx*). Nothing changes in the EV project: the charger's own limit throttles the car.
- **Planned with the car: the car limits the batteries only while it charges.** In a car hour the
  batteries got only the phase room the car leaves (or nothing) for the whole hour, even when the car
  needed just a few minutes of it (0.8 kWh at 10.5 kW ≈ 5 min). Now that limit counts for the car's
  share of the hour; the rest has the batteries' normal charge power. Example: 3.6 kWh more stored at
  0.242 instead of buying earlier at 0.251, and the afternoon Sell it pays for stays in the plan.
- **P1 meter lost: the batteries stop.** No reading from `sensor.p1_meter_power` for a minute (meter
  or its connection gone) → every battery is stopped, whatever the strategy, with a banner and a
  notification *P1 meter lost, batteries stopped*; control continues by itself at the first reading.
  Before, the batteries kept their last command until the meter was back. The *control stalled* alert
  is now only about a hanging cycle. **Add an `availability:` line to your own P1 Meter Power sensor**
  (see `hba_config.yaml.example`): without it a lost meter reads as 0 W.

- **A quick second master-mode change is no longer dropped.** Choosing another mode while the previous
  one was still being applied (a few seconds) was ignored; Disabled and then Full control right after
  left the control loop off. The changes now run one after the other.

- **Problems that are already there at a start or reload are reported.** Battery offline, control
  stalled, P1 meter lost, RS485 mismatch, limits not restored, charge goal conflict and the EV link are
  checked again 5 minutes after an HA start or an automation reload. Before, a problem that began just
  before it (or was there all along) gave no notification, and a restart removed its bell entry.

- **Planned: the car is back in the plan right after a restart.** The plan made at an HA start had no
  car (its integration was not up yet) until the next 5-minute check; the car was told to wait meanwhile.
  It is now re-made as soon as the car is known.

- **Planned: a plan that is out of date no longer runs on.** When no new plan can be made, Planned
  runs Self-consumption (*Planned (plan out of date)*) from 5 minutes after the last planned slot.

- **Installer checks the battery files.** It never overwrites them, so fixes to them did not reach
  existing installs. It now warns when a battery file is not the current version (and puts the new
  one next to it as `.new`), when another Marstek Modbus file under `packages/` still has the long
  timeout or the fast polling, and when two files under `packages/` have the same name.

- **Installer: all files or none.** Every file is downloaded and checked first and only then put in
  place; a download that fails halfway leaves the installation as it was (before: some files new, the
  rest old). Downloads are retried, and the branch is resolved to a commit once.

- **A battery that drops out and comes back no longer upsets the numbers.** A battery counts while
  its state of charge can be read; its capacity (polled every 5 minutes, the last thing to come back)
  is remembered in `sensor.hba_battery_capacity`. Before, a battery that was back still counted as
  0 kWh for minutes, Planned then re-planned for energy that was never gone and booked it as bought.
  Average SoC is taken over the batteries that can be read (a missing one counted as 0 %).

- **Smaller fixes:** the PID no longer counts on a battery that is offline or faulted (it reacted
  late after a load drop with a battery away); changing the master mode skips a battery that does not
  answer instead of waiting on it; power-group limit registers are no longer written two or three
  times per change; a failed nightly calculation no longer wipes the house load profile.

- **Two alerts at the same moment both arrive.** The second one was dropped while the first was
  being sent to the phone.

- **Plan history shows what the car got:** a past hour in the Planned table has a line *🚗 Car X kWh*
  when the charger's energy meter counted car charging in it (needs the EV charger energy meter).

- **Refresh icon in the Planned view:** next to the *Plan* heading; makes a new plan at once (the line
  below shows "refresh asked"). Useful after plugging the car in or out, which the plan otherwise
  only sees at its next 5-minute check.

- **Planned × car: a day at home is no deadline any more.** When the car stays home on the day of the
  next departure (a day in *Car home in daytime on*, or your own answer), Normal takes the cheapest
  known hours until the first departure on a day it is not home — also in the daytime, already the
  evening before. Before, "home" only lowered Normal by the expected sun and the car still charged
  in the night before the departure time. Minimum is still in by the departure when the day only
  comes from the list, and waits too after *Not leaving*.
- **Two settings renamed, with new options** (the old ones start on Auto):
  *Next departure* — Auto / Not leaving / Leaving (was *Car tomorrow*: Auto / Home / Away) and
  *Normal from the grid* — Auto / Minimum only / Min. until home day (was *Normal coming night*:
  Auto / Skip tonight / Skip until home day). Entities:
  `input_select.hba_strategy_planned_car_next_departure`, `…_car_normal_skip`.
- **The evening question** shows the car's level, Minimum and Normal on a first line, and has three
  buttons: *Not leaving / Minimum only / Min. until home day*, or on a home day from the list
  *Not leaving / Leaving / Minimum only*.
  While *Min. until home day* runs, a short notice in its place says until which day Normal stays
  skipped, with *Charge* and *Dismiss* buttons; it removes itself from the phone after an hour.
- **The answers end by themselves once their departure has passed**, checked all the time
  (`sensor.hba_planned_car_choice` remembers which departure). The old reset ran at one clock
  minute and was missed after a restart or a changed departure time. Changing the departure time
  after answering keeps the answer as long as the departure stays on the same day.

- **Less recorder load:** `binary_sensor.hba_control_loop_stalled` has `seconds_since_cycle` only during a
  stall (it changed at every control cycle: 100–800 rows an hour). Labs floor sensors list the motion
  sensors as one entry *Motion sensors* (switching between an mmWave's moving and still target wrote
  ~1300 rows a day).
- **Efficiency:** Savings uses the same round-trip efficiency as Planned, so also Planned's efficiency
  setting when it is not 0 (it always used the measured value). The measured value skips batteries that
  report less than 60 % or more than 90 % (was 50–100 %): a new battery's lifetime value can start far
  too high (110 %, then about 100 % for weeks), and then Planned saw cycles as nearly free. The Planned
  view then shows a warning with those batteries and the value to set by hand.

- **A battery that stops answering no longer holds up the others:** HBA wrote the batteries one after
  the other and waited for every Modbus write, so one battery that hangs (cable pulled, battery
  frozen) stopped the control loop for all of them — 10.5 minutes with the battery files as they
  were. Two changes:
  - **The batteries are written at the same time.** Each cycle starts the writes for all batteries
    together and waits until they are done, at most 2 s. A battery that does not answer keeps its
    own write waiting in the background and gets no new command until that write ends or the battery
    reports again; the others carry on. Measured with fake batteries (one silent, refusing
    connections, or answering 2 s / 6 s late): the others never missed a command. A battery that
    answers very late is itself still hard to control.
  - **Battery files** (`marstek_m*_modbus_tcp.yaml`): `timeout: 5` instead of 20, and 24 values that
    change slowly are read every 5 minutes instead of every 30 s (cell voltages, Wi-Fi / Bluetooth /
    cloud state, Wi-Fi signal, AC frequency, monthly energy, total energy), so writes wait less behind
    reads. **The installer never overwrites your existing battery files**, so an existing install only
    gets this when you change them by hand; the timeout is the line `timeout: 20` near the top of each
    file. Do not keep a copy of the old file anywhere under `packages/` with the same file name: Home
    Assistant then loads the copy instead of the new file.

### Fixed
- **EV banner wording:** "They charge only when Full stop wants to" (the running strategy's name put into the
  sentence) now says the batteries are idle while Full stop runs, and otherwise "as far as <strategy> charges
  them". Both dashboards.
- **Prices missing: HBA keeps the hours it knew.** When the price source gave no prices (Frank Energie
  unavailable for hours on 2026-11-20 from 00:45), HBA's price data went empty at the next refresh, Planned had
  no plan and ran Self-consumption, and a planned car hour was lost. HBA now keeps the known prices of today
  and tomorrow (`sensor.hba_energy_prices_data` attributes `stale` / `stale_since`), so Planned and Dynamic run
  on until those hours end. New: `binary_sensor.hba_prices_stale` with a banner on both dashboards, a
  notification after an hour and a resolved message.
- **Planned: the batteries get the car's room back as soon as the car is full.** The plan only noticed the car's
  SoC in 5 % steps, so a car reaching its target (98 -> 100 %) did not re-plan and the batteries kept charging at
  the lower power next to the car for up to 40 minutes. Reaching Minimum, Normal or Leftover now re-plans at the next 5-minute check.
- **Planned: no one-minute stop between two Charge (or Sell) hours.** When Charge reaches its target in the last
  5 minutes and the next hour charges too at a price that is not lower, the batteries go straight on to the next
  hour's target instead of stopping until the hour ends.
- **No more false "battery not responding" near full:** the battery files read the BMS limits every 60 s
  (was 90 s) and the alert waits 90 s (was 60 s). Near full the BMS cuts the charge (M2 at 92-93 %: 1630
  to 540 W); HBA only lowers its command once it reads the new BMS limit, so the alert fired and cleared
  seconds later. **Replace your battery files** (the installer puts the new ones next to them as `.new`):
  with the old files (90 s) the alert can still fire now and then.
- **BMS discharge current limit read ten times too low:** the battery files read register 35112 with
  scale 0.01, so *Battery Discharge Current Limit* showed 10 A where the BMS allows 100 A (the battery
  discharged 2.7 kW meanwhile). Now 0.1, like the charge current limit: 100 / 80 / 50 / 40 / 20 A. HBA did
  not use this value yet; its long-term statistics jump by a factor of ten once. **Replace your battery
  files** (`.new` next to them).
- **Battery files M2–M6: RS485 control select unavailable while the battery cannot be read**, as M1's
  already was. Before, an offline battery's select kept showing the last value HA sent. New installs only:
  the installer never overwrites an existing battery file (copy the `availability:` of that select by hand
  if you want it).
- **Ask before Normal: the question comes right after plug-in instead of 6 minutes later, and only for a
  real plug-in.** Planned makes a new plan as soon as the car is plugged in or out (before: at the next
  5-minute check), and the question waits for that plan (a second or two). An HA restart or a template
  reload with the car connected no longer asks again. When it only asks for the departure, the
  first line now says why Normal has no grid hours (already in, grid charging off, covered by Minimum or
  solar, or no hour below the max price).
- **Timed EV charge / battery to car: waiting for the car without an EV-charging entity.** With no
  EV-charging entity set, "the car is not drawing" now comes from the charger power sensor (below 300 W
  for 3 minutes), so the push stops instead of exporting until the overflow guard trips.
- **No false alerts after an automation reload:** the control-loop watchdog and the battery offline check
  ignore delays for 2 minutes after `automation_reloaded` (a reload can freeze HA for a while; new
  `sensor.hba_last_automation_reload`).
- **Without an EV charging entity, the batteries stopped all the time:** with "EV charging entity_id" left
  empty, HBA behaved as if a car was charging (label "EV stop trigger", Full stop with the default setting).
  Installs with an EV entity filled in were not affected.
- **Charge with an import limit charges from the grid again.** With *Import power limit* on, Charge (and
  Planned's Charge) ran as plain Self-consumption: the meter went to 0 W and the batteries could even
  discharge. Now the meter is kept at the import limit and the batteries take what is left of it, never
  discharging. Under Planned the planned charge power is not applied while the limit is on.
- **Take control from HBC now sets Node-RED to manual start** (and Yield back to auto). The command
  that does this was sent with an empty add-on name and boot mode, failed silently, and Node-RED came
  back after a host restart.
- Charge → Sell keeps its flow label (it was written and overwritten with "Sell" every cycle).
- Cell voltage difference is a whole number of mV (the rounding was applied to the wrong part).
- The Controller state card no longer fails when `sensor.p1_meter_power` does not exist.
- The notify action suggestions only list the mobile app's own phones (other notify entities were
  shown as `notify.mobile_app_…` actions that do not exist).
- Docs: a fresh install starts on *Very safe*, *Regular* is the validated preset to switch to;
  DEFAULTS.md version; which battery files have an `availability:` on their selects.

### Removed

- Upgrade code for versions before r25: the savings conversion (r25), the Dynamic v1/v2 migration check,
  notification and banner (r22), the installer's move of HBA files from the old location directly in
  `packages/`, and the old solar outlook state *No data*. Their entities stay behind as *unavailable*
  (`binary_sensor.hba_dynamic_migration_needed`, `automation.hba_notify_dynamic_migration`,
  `automation.hba_dynamic_migration_resolved`): delete them in **Settings → Entities** if you like.

---

## v4.10.1-r25 — November 2026

Savings update on top of r23 (dev builds reported r24 and r25; r24 was never released on its own).

### Upgrading from r23 — read this first

- **Nothing to set.** The savings sensors convert their running total once at the first update, without
  a jump in their values or statistics. Planned keeps using the measured efficiency (setting 0).
- `sensor.hba_savings_self_consumption` is new; its statistics start at the update.
- The Savings view on the preview dashboard changed (see *Changed*); the default dashboard is unchanged.

### Added

- **Savings:** `sensor.hba_savings_self_consumption`, what plain Self-consumption alone would have saved
  compared with no batteries (the simulated battery the comparison already used). Saved = this + vs
  Self-consumption, so the Savings view now adds up. New block *Self-consumption alone* with the same
  four periods, and a third bar in the History charts. Its statistics start at the update.
- `sensor.hba_round_trip_efficiency`: the batteries' measured round-trip efficiency (average of the
  lifetime values). It keeps its last value over a restart or while Modbus is not up yet; 83 % only when
  it never had one. Planned (efficiency setting 0) and the savings sensors both use it.

### Changed

- **Savings bookkeeping:** the energy below the discharge cutoffs no longer carries a cost, so each new
  charge counts at what it really cost when it is used (a start value of 0.57/kWh on that energy made
  cheap charges look expensive for days). Efficiency per direction now comes from the measured round
  trip (~91 % at 83 %) instead of a fixed 94 %. A new install starts all three sensors at 0 (they started
  at the value of the stored energy). An existing accumulator is converted once, without a jump.
- **Planned:** efficiency fallback 83 % instead of 85 % when no battery reports a valid value.
- **Savings view:** both blocks show the same periods, two tiles per row: today, last 7 days, this month,
  this year (*Last 3 days* dropped; the per-day chart shows it), plus *Since the start* across the full
  width (everything in the statistics).

---

## v4.10.1-r23 — November 2026

First release on `main` since r21 (dev builds reported r22 and r23; r22 was never released on its
own). Includes ports of HBC v4.11.0 – v4.15.1 changes that apply to HBA. HBA is not yet fully
aligned with v4.15.1 (the peak-shaving latch and multi-provider Dynamic are still open), so the
version prefix stays at 4.10.1 for now.

### Upgrading from r21 — read this first

- **Breaking: Dynamic v1 is removed and Dynamic v2 is now "Dynamic"** — entity IDs drop the `_v2`
  (`script.hba_strategy_dynamic`, `input_number.hba_strategy_dynamic_max_cheap/expensive_hours_per_day`).
  Update your own dashboards and automations that use the old names. A notification lists leftovers
  of the old files until they are gone. Details under *Removed — breaking*.
- **Changes for every install, no setting needed:**
  - Batteries stop exactly at their SoC cutoff (Venus E 3.0 stopped 0.5 % early before).
  - Charging follows each battery's BMS limit, and what one battery cannot take goes to the next.
  - After the priority battery, power goes to the next battery in line (cyclic), not always to
    battery 1, so the batteries level out.
  - Venus E 3.0: a battery held at its floor by the firmware (until ~17 %) gets no discharge share.
- **Only with *Apply defaults* (existing settings are kept):** discharge cutoff 13 % on a Venus E 3.0,
  slow charge off when all batteries are E 3.0, PID presets one Ki step higher (*Regular* = 0.30).
- **Opt-in, nothing changes until you switch it on:** power groups (every battery starts in *Own*),
  Charge alongside EV, the Planned strategy and car planning, Labs, the preview dashboard. The
  Savings sensors run for everyone but only read.

### Added

- **Savings** (new `packages/hba/hba_savings.yaml`, new *Savings* view on the preview dashboard,
  today and this month also on Home). `sensor.hba_savings` is a running total in EUR of what the batteries saved
  compared with no batteries, measured every 15 s from the P1 meter, the battery power and the
  price of the moment (buy price; sell price and deduction from the Planned price settings).
  Energy still in the batteries counts at what it cost, so a charging day is not a loss; wear is
  not subtracted. `sensor.hba_savings_vs_self_consumption` compares with a simulated
  Self-consumption battery of the same size: what the strategy added on top. Both are long-term
  statistics, so the dashboard shows today, last 3 / 7 days, this month, this year and bars per
  day and per month. Works with every strategy. Survives restarts through a hidden copy
  (`input_text.hba_savings_store`).
- **Labs: presence per floor** (new `packages/hba/hba_labs_presence.yaml`, new *Labs* view on the
  preview dashboard, off by default). Records how much of every hour each HA floor is occupied, as
  long-term statistics (`sensor.hba_labs_floor_1..4_occupancy`, `sensor.hba_labs_home_occupancy`), to
  predict heating (one AC per floor) and house use later. Sources: room trackers whose state is an
  area name (e.g. Bermuda), binary sensors, and optionally every motion / occupancy / presence sensor
  on the floor; a room tracker counts on a floor after 2 min there (short jumps to the floor above or
  below are ignored); a floor stays occupied 10 min after the last source left. Only collects data:
  nothing controls the batteries and Planned does not read it.
- **Planned can plan the car** — with *Plan the car* on and the EV project following (*Follow assisted*),
  Planned picks the car's cheapest hours before departure: *Minimum* at any price, *Normal* only with
  *Allow grid charging* and below the max price. It tells the EV project through
  `binary_sensor.hba_ev_assist` (`ev_mode`, `ev_limit`). In those hours the batteries get what room is
  left and do not discharge. A day the car is home in the sun leaves room for it (weekdays setting +
  *Car tomorrow* override). The EV Charge view has a Car section with the settings, instructions, the car hours and a check that shows whether all settings are OK. Minimum above the max
  price: the EV project asks Charge or Skip. Without the EV project nothing changes.
- **Sun into the car by price** — with Plan the car, the plan sends exported sun to the car where
  selling pays less than a kWh in the car is worth (the dearest grid hour it saves, else the max price),
  and buys that much less from the grid for Normal. The batteries still get the sun first where storing
  pays more. Shown as *☀️ 🚗 Car X kWh sun* in the plan and in the Car hours (with the price
  comparison per sunny hour). The live solar rule (`binary_sensor.hba_ev_solar_allowed`) applies the
  same price check: new reason `price` when exporting pays more.
- **Ask before Normal** — an optional evening question: skip Normal tonight, or until the next day the car is home (wait for the weekend's solar). It shows that day's expected spare solar and speaks up when solar looks too low; no answer means it charges, Minimum always stays. Solcast gives up to 7 days; the Car check warns when those sensors are off.
- **Preview the car** — *Preview only* plans the car and shows what it would do to the batteries, but
  applies nothing: the batteries run the plan without the car and the EV project follows its own rules,
  with a banner on top. It costs a second plan calculation, only while it is on.
- **Warning when the EV project does not listen** — banner, notification and resolved message when Plan
  the car or Timed EV charge is on but the EV project is missing, too old, or Follow assisted is off.
  `binary_sensor.hba_battery_assist_active` stays; the EV project now reads `binary_sensor.hba_ev_assist`,
  so update both projects together and turn on Follow assisted for Timed EV charge.
- **Planned decides the solar for the car** — with Plan the car, the batteries get the sun first until they
  have what the plan uses before the next charge; after that the car gets it for the rest of the day (sun the
  batteries would not use goes straight into the car, without the battery losses). Before that the car only
  gets sun while the batteries charge at their maximum (from 3 minutes, back off after 5 minutes below it).
  In an hour the plan exports the sun, the car takes it only with the new setting *Solar the plan would
  export* (off by default). New `binary_sensor.hba_ev_solar_allowed` (reason, target); under Planned
  `binary_sensor.hba_batteries_before_ev` follows it instead of the kWh setting. `binary_sensor.hba_ev_assist`
  `ev_mode` is now `force`, `battery`, `solar` or `wait`, and **`wait` now means no solar either**: update
  the EV project together with HBA.
- **Plan table shows what runs after Charge / Sell** — when a Charge or a small Sell is expected to be done
  at least 10 minutes before the end of the hour, the row shows the strategy HBA runs for the rest of it,
  e.g. *Charge → Charge PV from ~14:35*.
- **Plan table: Sun column, what really ran, Cost out where it matters** — a Sun column with the forecast
  kWh per slot (a morning the plan expected the sun to cover showed only "Zero import · empty"). Executed
  hours list every strategy their plans had (*Charge → Full stop*) instead of only the last re-plan's.
  Cost out only on the running slot and on rows where energy leaves the battery.
  *for / keep for HH:MM* names the first hour the stored energy drops below what was there before
  (a Charge on top of enough energy for the morning now says when its own energy is used).
  Car hours get their own line with the car's expected charge level after that hour: *🚗 Car 1.5 kWh →
  ~62 %* (from its SoC now, never above the limit); the Car hours table shows the same, plus the limit.
- **Planned: finer energy steps, with the real step and a time estimate** — the step can now go down
  to usable ÷ 100 (was ÷ 40, so 0.45 kWh was the finest step for 18 kWh). Settings show the step the
  plan really uses and the expected calculation time, now and with tomorrow's prices, from the last
  plan's measured time (it grows with the square of the number of steps).
- **Planned: debug copy of each plan** — switch *Keep a copy of each plan (debug)* (default off) stores
  every new plan in `sensor.hba_planned_strategy_debug` as compact rows (sun, house, runner-up per slot)
  that the recorder keeps, to look back at what a plan expected.
- **Planned: the car no longer takes the sun the plan stores before a grid Charge** — *EV Solar
  Allowed* ended its window at the next grid Charge; with the plan's highest point just before it,
  the batteries' target became 0 and the car got the morning sun (batteries near empty). A grid Charge
  only tops up, so the window now runs to the next morning's sun.
- **Planned: car hours count the sun and charge the batteries alongside** — in a car hour the car takes
  the sun first (it pulls more than the sun gives, so there is nothing for Charge PV to store); the
  batteries only get the sun above the car's kWh (was: the plan stored the sun next to an 11 kW car).
  Grid Charge alongside the car only when HBA can keep the phases within the limits — new
  `binary_sensor.hba_ev_alongside_ready`: the EV charging entity and per-phase grid power sensors are
  set up. Then Planned charges alongside whatever *Strategy during EV charge* says (that setting stays
  for the other strategies), capped by the room the car leaves, car first (*EV first* in a car hour).
  Not ready: only the leftover sun, or nothing, per that setting, with a line in the Car section saying
  what is missing. The plan table marks a Charge car hour with *+ 🚗 Car …*; a car hour in which the
  batteries get nothing says *Full stop* (not Charge PV), and never Zero import / Self-consumption.
  The sun the car takes counts at the export price in the car's cost.
- **Planned: a car hour stops at its planned kWh** — new setting *EV charger energy meter* (a kWh
  counter, Peblar: `sensor.peblar_ev_charger_lifetime_energy`). `sensor.hba_ev_hour_energy` counts what
  the car got in the running slot; once the plan's kWh for that slot are in, `ev_mode` goes from force
  to wait, so the rest waits for the cheaper hour the plan chose (was: full power until the car's limit,
  11 kWh at 00:00 where the plan wanted 5.5). Overshoot ~0.2–0.3 kWh (meter every 60 s + stop delay).
  Empty = as before. The Car hours card shows "This hour: X of Y kWh". A re-plan inside the hour counts
  what the car got before it plus its own kWh for the rest of the hour (first prod night: re-plans
  stopped the car at 2.5 of 5.5 and 6.1 of 11 kWh).
- **Planned: house use margin** (default 15 % via Apply defaults, 0 until set) — the plan counts on that
  much more house use, so an hour the battery covers still has energy left when the house uses more
  than usual. What is left stays stored for the next plan. *Reserve for unexpected loads* is renamed
  *Never plan below*: it never was a buffer (the plan never buys it).
- **Planned: sun per half hour** — what the battery must cover and what it may store are added up per
  half hour of the Solcast forecast, so sun late in an hour no longer covers the house earlier in it
  (2026-11-04: 0.7 kWh forecast at 08:00, battery empty at 07:47). The plan table stays hourly; such an
  hour gets a second line *↳ ☀️ late sun: X kWh needed before, Y over*.

### Fixed

- **Car question twice in one evening:** a question at plug-in (e.g. 19:32) was followed by the same
  question at the reminder time (20:00) when Normal had hours in the plan. The reminder now asks only when
  no question went out that day yet, as it already did for battery to car. A new plug-in still asks.
- **Entity health checks the core sensors** — `binary_sensor.hba_entity_health` now also warns when
  total commanded / max charge / max discharge power, average SoC, remaining / available / usable
  energy, battery offline, RS485 mode mismatch or the control-loop watchdog is missing. Before, it
  watched only a few entities, so a broken core sensor went unnoticed.
- **Strategy label no longer flips at SoC minimum** — Zero import and Full stop overwrote each
  other every control cycle, which wrote thousands of recorder rows. Label only.
- **Venus E 3.0 low-SoC latch** — a battery that reached its floor refuses to discharge until
  about 17 %, while HBA still counted it as available (prod 2026-10-30: two batteries commanded at
  1100 W stayed at 0 W around 15 %, and the PID wound up to −2275 W). HBA now tracks this
  (`sensor.hba_power_limits` attribute `latched`, set below 13.0 %, cleared at 18.0 %, assumes app DoD
  88 %) and gives the power to the next battery. The PID limit, battery assist and Zero import's
  "all empty" check follow it. The discharge cutoff stays at 13 %.
- **Planned: small Charge targets no longer wake every battery** — Charge runs at the power the
  hour needs, rounded up to whole batteries, instead of always at full power. A small charge ends
  well above the latch's release point on fewer batteries.
- **Planned: no false re-plans during a spread-out Sell** — the "off by" check assumed full power.
- **Power groups: capped batteries run after every group's leader** — with several groups, a
  capped battery could run before the next group's leader (order 1, 4, 2, 3 with leader 4). This
  applies to all strategies, for charging and discharging.
- **Warning when the Charge goal "solar forecast" is followed by a strategy that does not store
  PV** — the goal only buys what the sun will not fill, so after it the batteries must take the
  PV. With *When done charging* = Full stop, Sell, Zero import or Standby the PV was exported;
  as the remaining forecast dropped the target rose, and Charge bought the energy back from the
  grid in ~3-minute bursts at full power every 5 minutes (prod 2026-10-28 12:00–13:35, Timed
  period B). New `binary_sensor.hba_charge_goal_conflict` warns as soon as the settings
  combine this way, whatever strategy is active: an alert in Master Battery Control (Overview)
  and at the top of the Charge / Sell view, on both dashboards, plus a
  notification + resolved.

- **Number of batteries is a number box, not a slider** — easy to drag by accident on a phone,
  and a wrong count drops batteries from control at once.

- **No false *RS485 control mismatch* for an offline battery** — a battery that cannot be read
  shows its RS485 mode as *unknown*, which counted as a mismatch (prod 2026-10-25, M2 power
  cycle: mismatch notification on top of the offline one). The offline banner covers that.

- **Installer: commit lookup failed on large commits** — with `pipefail`, `grep -m1` stopping
  early on a 100+ KB GitHub API response (a merge commit with a big diff) broke the pipe and
  the installer fell back to "latest commit unknown". grep now reads a here-string.

- **Prices one hour off on the DST change** — day boundaries were "midnight + 86400 s" and the
  price table counted rows as hours since midnight. A DST day lasts 25 (October) or 23 (March)
  hours, so on 2026-10-25 every slot after the repeated 02:00 showed one row too late (the
  cheapest 02:00 CET appeared at 03:00), Dynamic did not mark tomorrow's last hour (it fell
  outside "tomorrow"), and Solar-aware's end of today was an hour off. Day boundaries now come
  from local midnights (`timedelta(days=1)`), the price table labels rows by local time (the
  second 02:00 gets a row "02:00²", a skipped one shows "-") and the slot counters use the real
  day length (24/25 when the source delivers only 24 hourly prices for a 25-hour day).

- **A restarted battery was skipped by HBA until its limits were set again** — after a
  restart a Marstek reports max charge / max discharge power (44002/44003) as 0 until they
  are written, while the battery itself keeps limiting at its stored value (firmware: the
  Modbus read comes from a RAM copy that a restart clears). HBA's distribution used that 0 as
  the battery's maximum and gave it no power. Both registers reading 0 now counts as a
  restart: HBA uses the last known limit and writes it back. A deliberate 0 W on one
  direction still counts as 0 W.
- **Large grid connections or six batteries could stop battery control** — the PID helpers
  had HBC's ranges (error and output ±15 kW, P/I/D terms ±10 kW). In HBC those are display
  values; in HBA they *are* the controller state, so a value outside the range made the write
  fail and aborted the control cycle. A 3 × 25 A connection already allows ~17 kW, and the
  I-term reaches 15 kW with six batteries. The ranges are now ±100 kW and every write is
  clamped to that range.
- **One battery with a hung network link froze control of all batteries** — when a battery's
  Modbus TCP connection hangs (prod: a touched cable), HA keeps it "available" for minutes
  while it waits (timeout 20 s + retries). The next write to it blocked the control loop:
  10.5 minutes without PID updates or writes to *any* battery. HBA now treats a battery whose
  battery power has not reported for 30 s (3 polls) as offline: it skips writes to it, gives
  its share to the other batteries, and re-sends the command as soon as it reports again. The
  "Battery offline" banner, notification and persistent notification now also cover a silent
  battery (3+ minutes), naming it from the new `batteries` attribute of
  `binary_sensor.hba_any_battery_offline`.
- **Solar-forecast charge target jumped to "fill completely" every evening** — the target
  only counted *today's* remaining sun, so after sunset it became the full usable capacity
  (18 kWh on prod while ~30 kWh of sun was forecast for the next day) until Solcast rolled
  over at midnight and it fell back to 0. A cheap evening slot would have bought ~10 kWh from
  the grid that the next morning's sun replaces anyway. Once today's sun is done (remaining
  forecast < 0.1 kWh, afternoon) the target now counts on tomorrow's surplus — the same
  figure it uses after midnight. The Charge/Sell view shows which day the target counts on;
  "use battery if the sun refills it" follows the same surplus.
- **"Batteries are exporting to the grid" blamed the batteries for solar export** — it showed the
  full grid export (e.g. 4,400 W, mostly solar) as battery export, and after switching away
  from Sell it lingered ~30 s although the batteries had already stopped (the sustained sensor
  holds 30 s). The banner now also requires the batteries to be discharging > 500 W right now,
  and banner + notification show the battery share of the export (≈ min(discharge, export))
  separately from the solar part.
- **Solar-aware switched from Zero import far too late when the cheap slots fall short** —
  the switch deadline was "start of the *last* cheap slot minus deficit ÷ max charge power",
  e.g. 14:35 with cheap hours 12:00–16:00 and a 4 kWh shortfall, so it exported all morning
  and the shortfall was never stored. The solar *inside* the cheap slots is already counted,
  so the shortfall has to be stored *before the first* cheap slot, at the rate the morning sun
  actually delivers: the deadline now walks the Solcast half-hour forecast backwards from the
  first cheap slot (net of house load, capped at charge power) — ~10:36 for that example. Not
  enough morning sun at all → store from now on. The Insights card shows the title first and,
  once the deadline has passed, "Self-consumption — storing solar since …" instead of a stale
  "Zero import until …".
- **Notifications were lost when the push target is invalid** — the "Notify action invalid"
  notice promises a fallback to persistent notifications, but the dispatch only checked
  whether the target was *empty*; an invalid one was still called and failed with "Action …
  not found", dropping the alert. It now falls back as promised. Missing priority / tag /
  colour also default properly (they were sent empty).
- **"When done charging / selling → Solar-aware" fell back to Full stop** — the option was in
  both selects but neither script had a branch for it. Both now run Solar-aware.
- **Master mode periodic reapply no longer fights the battery** — the first version also forced
  work mode *manual* in Full control. A Marstek with RS485 control enabled reports *anti-feed*,
  and writing *manual* takes it out of RS485 control, so every 5 minutes the automation fixed
  one setting and the battery undid the other: alternating pairs of batteries ignored HBA
  (seen on production after deploying this dev build). In Full control it now re-applies RS485
  only, exactly like HBC. It also re-applies right away (10 s settle) when a battery's mode
  changes, not only every 5 minutes: a restarted Venus E 3.0 comes back with RS485 control off
  (prod 2026-10-25: M4 ignored HBA for 2 minutes until the next tick).
- **Overtemperature: Overview banner + working "resolved"** — a banner now lists every battery
  above 60 °C with its temperature (the notification already existed). The "resolved"
  notification could never fire: its condition checked that the reading *before* cooling below
  55 °C was ≥ 60 °C, which a `below: 55` trigger never sees — so the persistent notification
  also stayed forever. It now fires when an overtemperature alert was raised since it last ran.
- **`script.hba_apply_defaults` aborted on installs without the coexistence package** — its
  last step wrote the Node-RED add-on slug to a helper that only exists with
  `hba_hbc_coexistence.yaml`. That step is now skipped when the helper is absent.

### Removed — breaking

- **Dynamic v1 is gone; "Dynamic v2" is now just "Dynamic"** (as HBC v4.11.0). The
  contiguous "cheapest N hours" window strategy (`hba_strategy_dynamic.yaml`, which needed
  the HACS Cheapest Energy Hours macro) is removed. HBA no longer depends on Cheapest Energy
  Hours at all.
  Dynamic v2's entities drop the `_v2` too: `hba_strategy_dynamic_v2.yaml` →
  `hba_strategy_dynamic.yaml`, `script.hba_strategy_dynamic_v2` → `script.hba_strategy_dynamic`,
  `input_number.hba_strategy_dynamic_v2_max_cheap/expensive_hours_per_day` →
  `input_number.hba_strategy_dynamic_max_cheap/expensive_hours_per_day`.
  **After updating (restart Home Assistant):**
  - `input_select.hba_strategy` cannot restore `Dynamic v2` (the option no longer exists)
    and falls back to **Full stop** — select **Dynamic** again. Anyone who ran v1 "Dynamic"
    now gets the Extreme-Pair Matching strategy; check its settings.
  - **Re-enter max cheap / expensive hours** — the renamed helpers start at 0 (no cap);
    values cannot carry over to a new entity_id.
  - A **migration banner** on the Overview (`binary_sensor.hba_dynamic_migration_needed`)
    lists exactly which leftovers your install still has, whether the old `_v2` file is
    still loaded, and whether any new Dynamic entity is missing — with the steps to fix
    each. It disappears once everything is cleaned up.
  **Price sources:** Dynamic currently reads **Frank Energie** only. The other providers
  were only supported through v1; they are on the to-do. The pricing-source select now
  offers just Frank Energie.
  **`install.sh` overwrites `packages/hba/hba_strategy_dynamic.yaml` with the new Dynamic and
  deletes the old `hba_strategy_dynamic_v2.yaml`** — if you install manually, do both
  yourself, or `sensor.hba_energy_prices_data` is defined twice.
  **Orphaned entities to delete** — quickest way: **Developer Tools → States**, filter entities
  on `hba` and state on `unavailable`, then for each one click the ⓘ icon, the cog, **Delete**
  (or select several at once in **Settings → Entities** and delete them together). The full list: `automation.hba_dynamic_period_calculation`,
  `script.hba_strategy_dynamic`, `input_datetime.hba_strategy_dynamic_cheapest_start` /
  `_cheapest_end` / `_expensive_start` / `_expensive_end`,
  `input_number.hba_strategy_dynamic_cheapest_hrs` / `_expensive_hrs` /
  `_threshold_cheapest_period` / `_cheapest_avg_tariff` / `_expensive_avg_tariff` /
  `_expensive_avg_delta`, `sensor.hba_estimated_profit_per_kwh`,
  `binary_sensor.hba_dynamic_cheap_threshold_met` / `_expensive_threshold_met`,
  `script.hba_strategy_dynamic_v2`, `input_number.hba_strategy_dynamic_v2_max_cheap_hours_per_day`
  / `_v2_max_expensive_hours_per_day`. Which of these exist depends on the install — the
  banner shows yours.
- **Lab features dashboard view** — Dynamic's settings, price table and chart moved into the
  Dynamic view (see Changed: Timed and Dynamic have their own views).

### Added

- **Planned strategy** (new `packages/hba/hba_strategy_planned.yaml`) — plans per price slot over
  all known prices (today, and tomorrow once published) in time order: charge in cheap hours for a
  later, dearer hour, sell at the peaks, and in between Self-consumption, Charge PV, Zero import or
  Full stop, whichever costs least. Unlike Dynamic (HBC-identical, pairs hours by price rank) it
  can plan "sell tonight → charge at night → sell tomorrow morning", and knows a battery must be
  charged before it can sell.
  - Simulates the battery (stored energy, max charge/discharge power incl. power groups, round-trip
    efficiency — measured by default), the house (average load, shared with Solar-aware) and the
    sun (Solcast per half hour). Optional wear cost per kWh cycled (default 0), reserve for
    unexpected loads, a separate sell-price sensor + deduction (for 2027, when exporting earns the
    market price), and switches to leave out grid charging, Sell or Zero import.
  - `sensor.hba_planned_strategy`: the strategy for the running slot; attributes `plan` (per slot:
    buy/sell price, strategy, stored energy, cost of a kWh out of the battery, reason code) and
    `history` (the last 24 h as executed, with the measured stored energy). Re-plans at every new
    slot, on new prices or a new solar forecast, on a setting change, and when the stored energy is
    more than a set amount off the plan (checked every 5 min). ~0.5 s per plan for 48 hourly slots;
    15-minute prices work the same way.
  - Always calculated; controls the batteries only when *Choose strategy* is **Planned**. Charge
    and Sell run to the stored energy the plan expects at the end of the slot, then hold.
  - Charge and Sell can be partial: the plan may sell down to (or charge up to) any level in between,
    not only everything at max power. E.g. it keeps enough for the hour after the peak when buying
    then costs more than selling now earns, instead of selling everything and buying it back.
    The preview dashboard shows the target: "Sell · down to 1.8 kWh", "Charge · up to 4.5 kWh, for 07:00"
    (Planned view) and "Sell → 1.8 kWh" (Insights → Planned — decisions).
  - A spread-out Sell never imports while there is energy above the target: when the house uses more than the
    power still to be sold (an oven), the battery covers the whole house and sells less for the rest of the
    hour. When Sell reaches its target early, it covers the house for the rest of the hour
    (Self-consumption) unless the energy kept above the target is worth more later: the first later slot
    in which the stored energy goes down buys dearer (or sells higher) than buying now. Otherwise it holds.
    The spread-out Sell takes the batteries' share from the commanded power, not the measured one: the
    Marstek power sensors update only every ~10 s, which made the grid target swing and the batteries
    oscillate between ~1.3 and 3.3 kW every ~30 s (prod 2026-10-29). Now the PID steers straight to the
    power to sell (settles in ~15 s, no overshoot in a simulation with the prod gains).
    A spread-out Sell never runs below the minimum start power (`input_number.hba_control_min_start_power`,
    200 W): a small remainder is sold at that power and reaches the target early, instead of ~80 W for the
    whole hour (a Marstek feeds mostly its own overhead below ~200 W).
  - New setting **Planned: energy step** (`input_number.hba_strategy_planned_energy_step`, 0 = auto = usable
    energy / 20, e.g. 0.89 kWh): the energy levels the plan works with, so also the steps of a partial
    Charge / Sell target. Finest usable / 40 (~1 s per plan instead of ~0.5 s). The Planned view explains the
    step and its cost, and shows the last plan's size and calculation time (`summary`: `slots`, `levels`,
    `step_kwh`, `calc_s`).
  - Sunny hours in which the plan keeps the energy (the sun covers the house): Self-consumption instead of
    Charge PV when a short peak (a Quooker, a kettle) from the battery, refilled by sun that would otherwise
    be exported, is cheaper than importing it: buy price > sell price ÷ round-trip efficiency + wear. Under net
    metering (sell ≈ buy − 0.031) that is not the case, so Charge PV stays; after net metering it switches
    automatically.
  - New **Planned** view in the preview dashboard: the plan table at the top (executed hours greyed, now in
    bold, "Profit €/kWh" for hours where energy leaves the battery = sell price or saved buy price − what that
    kWh cost, "Stored" = kWh at the end of the slot, "House" = kWh assumed), the settings below it. The cost of a
    kWh from the battery ("Cost out") is shown in Insights. Instead of reason codes
    the strategy carries a short hint where it is not obvious: Charge "for 07:00" / holding "keep for
    17:00" (the first later hour in which the battery delivers again), "empty", "full".
  - **Insights → Planned — decisions:** per slot the runner-up strategy, how much more it would
    cost for the whole hour (incl. its effect on later hours) and per kWh ("tie" when the options do
    the same), the assumed sun and house use, the assumptions in one line, and the expected cost of
    the plan versus Self-consumption only.
  - **House use per hour of the day** (`sensor.hba_house_load_profile`, attribute `profile` = 24 values
    in W): calculated every night at 03:15 (at a restart only when the profile is missing or older than 20 h) from the recorder's hourly statistics
    (`recorder.get_statistics`) — grid (P1) + batteries + solar (new settings: up to two solar power
    sensors) − EV charger (`sensor.ev_charger_power` if it exists) — over the last 1–4 weeks (setting,
    default 2). Days below 60 % of the median day (absent, e.g. a holiday) and incomplete days are
    skipped. The planner uses the profile per slot instead of one average (prod: ~0.4 kW at night,
    ~1 kW at midday, ~1.3 kW at 17:00); without a profile the average setting stays the fallback.
    The EV charger power sensor is a setting too: `sensor.ev_charger_power` is recorder-excluded, so it
    has no statistics and car charging counted as house use (prod: 1.7 kW at 03:00, 5 kW at 13:00).
    Sensors without statistics are listed in the profile (`no_statistics`) with a warning. Shown as a
    24-row table with bars in the Planned view; the plan table has a House column (kWh assumed).
  - **Sell spread over the hour:** a Sell slot no longer sells out at full power and then imports for the
    rest of the hour. Per cycle it takes the power needed to reach the planned target at the end of the
    slot; at or above max power (e.g. the first sell hour from full batteries) it sells at full power,
    below it Self-consumption with an export target = that power − expected house use, so the house
    stays covered on top of a steady export. Executed slots keep the planned target (`pe1`) next to the
    measured result, to check that a spread-out Sell sold what was planned.
  - **Max power for later hours = the set limits,** not what the batteries allow at this moment: near full the
    BMS limits charging (prod 2026-10-29: 2.5 kW / 0) and a power-group leader handover dips the registers for a
    few seconds. The plan used that momentary value for every future hour, thought midday could only recharge at
    2.5 kW and moved the morning sell from 07:00 to 08:00. Now only the running slot uses the momentary limit;
    later slots use the power-group targets / last known limits.
  - **Clearer labels:** an empty battery (at the reserve) shows as Self-consumption instead of Full stop / Zero
    import (all do the same then); the "keep for HH:MM" hint only where the battery really holds — not while
    the sun is filling it. Explanation text under the prices no longer renders "~" as strikethrough.
  - **Energy left when the price data ends** is valued at the lowest buy price of the last 12 h of the plan ×
    efficiency (what it will most likely save: the night after), not the average of all buy prices. The average
    included the peaks, so the last evening of the plan kept the battery full at Full stop while the house bought
    from the grid (seen in a 2027 simulation with sell = market price). Mostly replaced anyway once the next
    day's prices arrive.
  - **Minimum advantage of selling** (`input_number.hba_strategy_planned_min_sell_profit`, default 0): the plan
    only sells from the battery when that beats keeping the energy (for the house until the next recharge, or a
    later sale) by at least this much per kWh — the margin shown as "Better by per kWh" in Insights, not the
    profit against what the energy cost.
    Counted as an extra cost per kWh the battery exports (not directly exported sun, not the house share), not
    as real money in the expected result. Unlike the sell price deduction it does not lower the value of
    exporting sun.
  - **What the stored energy cost comes from a ledger:** every 5 min the energy that actually went into the
    battery, priced at the buy price while charging from the grid and at the sell price otherwise (sun). Started
    by replaying the executed history. Before, each plan estimated it (average of the remaining buy prices) and
    passed that on, which showed night-charged energy (€0.41) as €0.65 per kWh out and the morning sell as a loss.
    Feeds "Cost out" (Insights) and "Profit €/kWh" (plan table); decisions unchanged.
  - Insights "Expected" line in words ("with the plan you earn €14.21 · with Self-consumption only you earn
    €10.83 → the plan is €3.38 better") instead of negative numbers.
  - **House in executed (grey) rows = the profile value for the whole hour,** not the plan row's value, which
    only covered what was left of the hour at the last re-plan (showed 0.0 after a late re-plan). The legend says
    it is always the average for that hour over the last weeks, not the measured use.
  - **Spread-out Sell with the sun covering the house:** the grid target is now the measured net house use
    (P1 + battery power) minus the power the battery should deliver, instead of an export target based on the
    expected house use. With sun on the house the old export target became 0 W and the battery delivered nothing
    (2026-10-29, a user's prod). Very small remainders (below the 200 W minimum start power) still don't start a
    battery — on purpose.
  - **No flapping near the target:** once Charge or Sell reached its target in a slot it only resumes when
    the stored energy is 0.3 kWh (~1.5 % SoC) on the wrong side, and Charge stops as soon as every battery
    is at its charge cutoff (prod 2026-10-29 04:32–04:44: Charge ↔ Charge PV every ~30 s near full,
    because the SoC readings jump 98.9 → 100 → 99.0 there).
  - Re-plan on drift: the expected stored energy follows full power for Charge and Sell (they finish
    early in the hour) and a straight line for the other strategies, so a Sell that is on schedule
    no longer counts as "off".
  - Ties (e.g. a full battery) are labelled by what a stored kWh is worth (slope of the plan's value
    table, so the power limit counts: extra energy at 16:00 is sold in the last sell hour, not at the
    peak): hold without discharging when it is worth more later, store the sun only when that beats
    exporting it now; holding without sun shows as Full stop.

- **Preview dashboard** — `lovelace/battery_assistant_preview.yaml`, downloaded by the installer,
  shown once registered (README "Preview dashboard"). HBA's own dashboard improvements land there
  first; the existing dashboard stays close to HBC's for users switching over.
  So far there: per-phase table and power-group text tidied, Advanced settings reordered (short
  sections first, long explanations collapsible, short labels), one name per concept — *Control
  mode*, *Controller sensitivity*, *Timed EV charge* (no "battery assist" wording),
  *Car-first limit per phase* vs *Main fuse per phase* with a cross-reference both ways, the
  RS485 banner in plain language ("A battery is ignoring HBA"); its links stay in the preview.
- `input_boolean.hba_battery_assist_enabled` is now named *Timed EV charge enabled* (entity ID
  unchanged).

- **Watchdog: control stalled** — `binary_sensor.hba_control_loop_stalled` turns on when HBA has
  not run a control cycle for 90 s in Full control (normally one per P1 update, ~1 s). Overview
  banner, notification and *resolved*. The message tells the two causes apart: the P1 meter
  stopped updating, or a cycle hangs — a battery whose network link dropped while HBA wrote to
  it holds the loop until that battery is reachable again (prod 2026-10-02 and 2026-10-25, ~10
  minutes; the batteries keep their last command meanwhile). Watch only: the control loop itself
  is unchanged (a fix for the hang is designed but parked — it would touch the loop timing the PID
  is tuned on).

- **Reminder when Charge or Sell is chosen by hand** — so a one-off Charge or Sell is not
  forgotten (Dynamic's evening Sell does not run while Charge is selected). A notification when
  it is done (*Charging done* / *Selling done*: every battery full / empty, or a fixed goal held
  for 10 minutes — with the solar-forecast goal only "every battery full" counts, because that
  goal moves every 5 minutes and reaching it hands over to the "When done charging" plan), a
  reminder after 1, 2 and 4 hours, an Overview banner from 1 hour, and a *resolved* message when
  the strategy changes. Counted from when Charge / Sell was chosen, also across an HA restart.
  New: `binary_sensor.hba_manual_strategy_done`, `binary_sensor.hba_manual_strategy_long`,
  `sensor.hba_manual_strategy_since`.

- **What limits charging / discharging now** — `sensor.hba_charge_limit_source` and
  `sensor.hba_discharge_limit_source` (like the Peblar's limit source): *Not limited*, *Power
  group A/B/C*, *Own limit*, *Battery setting*, *BMS*, *Slow charge*, *Main fuse*, *Car
  first*, *Full*, *Empty*, *Offline* (also: not read yet), *Fault* (the inverter reports a
  fault) or *Charge alongside EV* — the kind of limit costing
  the most watts below 2500 W per battery. `sensor.hba_limits_now` has the most each battery
  could charge / discharge right now and why (the battery distribution replayed at full
  request, a phase limit shared in battery order); Insights shows it as a table. Only reports;
  what the strategy asks for is not a limit. The two Limit Source sensors are recorded (a row
  only when the reason changes); `sensor.hba_limits_now` is recorder-excluded (every 5 s).
  The Overview shows an info line ("Charging limited to 2821 W in total: the car comes first on
  L1 and L3" — the total of all batteries, with every phase where that limit applies)
  while the batteries actually run at a limit worth knowing about — main fuse, car first or BMS
  — via `binary_sensor.hba_battery_power_limited` (on within 150 W of the max, off 400 W below
  it, 30 s on / 60 s off delay); power groups, full / empty and offline are left out. A Limit
  Source changes only when the old reason is gone, the new one costs 1000 W more, or the new
  one has been on top for a minute, and it names the kind of limit without the phase (the
  phases are per battery in `sensor.hba_limits_now` and in the Overview line) — with the car
  first, L1 and L3 otherwise took turns 50–70 times an hour.

- **Main fuse limit per phase** (`input_number.hba_phase_current_limit`, Advanced settings →
  Power groups, 0 = off) — in every strategy, the batteries on a phase charge (import) or
  discharge (export, e.g. Sell plus solar on the same phase) only as far as that phase stays
  below this current, e.g. 24 A for a 25 A main fuse. Prod 2026-10-25 02:01: L1 at 24 A from
  ~10 A house load plus two batteries charging 3.3 kW on L1, with the limit only active while
  the car charged. Needs `sensor.p1_meter_power_l1/l2/l3` and each battery's phase; combines with
  *car first* (the tighter limit applies per phase). A software limit — the installation must be
  safe without it.
  The room per phase is now one trigger-based `sensor.hba_phase_room` (attributes
  `fuse_charge_w`, `fuse_discharge_w`, `ev_room_w`, `ev_reserve_w`, `ev_source`,
  `missing_sensors`), replacing `sensor.hba_ev_phase_room`; the setup banner sensor is now
  `binary_sensor.hba_phase_sensors_missing` (was `binary_sensor.hba_ev_phase_sensors_missing`).
  Remove the two old entities in Settings → Entities if they show as unavailable.

- **Minimum power to start an extra battery** (`input_number.hba_control_min_start_power`,
  default 200 W, 0 = off) — an extra battery (one not running yet while another already takes
  power) only starts when its share is at least this much; the first battery always may, so a
  low night base load is still covered. Below ~200 W a Marstek mostly covers its own fixed
  ~20–25 W (prod: discharge efficiency ~74 % at 100–200 W, ~87 % at 200–300 W), and a
  few-watt share — e.g. the last bit of a phase's room while the car charges — only toggled its
  inverter Standby ↔ Charge. A battery already running still ramps down to 0 smoothly.
  Advanced settings → next to *Stop after idle for*.

- **`hba_config.yaml.example`** — your own `hba_config.yaml` is never overwritten on updates, so
  new examples (like the ADVANCED per-phase sensors) never reached it. The installer now writes
  the latest template next to it as `packages/hba/hba_config.yaml.example` on every install /
  update. HA only loads `*.yaml`, so it is never loaded — copy what you need into your
  `hba_config.yaml`.

- **Power groups — a combined power limit for several batteries** (HBA-only) — e.g. batteries
  on one breaker, a limit per phase, or plug-in batteries that together keep to the 800 W
  guideline. Put them in group A, B or C (per battery in Advanced settings; default *Own* = unchanged).
  Per group you set a **max power** (the breaker, e.g. 3500 W for 16 A) and a **spread
  policy**. Each battery keeps its own **max charge / max discharge power** — in a group
  they move from the battery's registers to `input_number.hba_marstek_mX_max_charge_power` /
  `…_max_discharge_power` (same Max Power tiles on the dashboard), because HBA now writes
  the registers; the group is an extra limit on top.
  HBA then writes the batteries' **max charge / max discharge power registers** so that, per
  direction, a group never adds up to more than its max power. Because the limits sit *in*
  the batteries, the breaker stays protected when HA is down or a battery runs on its own
  (Marstek app, anti-feed) — HBA's own distribution keeps working inside those limits.
  - *Follow battery order* (default) gives the group's battery that HBA uses first right now
    (Auto balance (SoC) order, else the priority rotation) as much as it can and the others
    the rest, so one battery runs up to its max before a second one starts — each running
    battery costs a fixed ~20–25 W (prod: discharge efficiency ~58–74 % below 200 W,
    87–90 % at 200–500 W, 93–94 % from 500 W up to 2500 W). The ceilings move with that order
    (frozen 30 min) but hand over only when the new first battery is 5 SoC points further
    along than the current leader, or the leader is full / empty — each handover rewrites
    the limit registers (EEPROM), and without this a sunny day would swap at almost every
    30-min order update (prod: ~6 order changes a day in October). The battery distribution
    puts a group's leader first in its group's place in the order (also for *One at a time*),
    so the battery with the high ceiling always runs before a capped one — otherwise
    800–3300 W would run two batteries (extra fixed loss and relay cycles) — also while every battery in the group is
    full or empty, so nothing flips back when they become usable again. *Equal* splits the max power evenly, never
    above a battery's own max. *One at a time* keeps one battery first until it is full or
    empty.
  - A full battery hands its **charge** share to the others, an empty one its **discharge**
    share — charging and discharging are split separately, so a full battery still
    discharges at its full share in the evening. *Full* = within 1 % of the charge cutoff
    (again below cutoff − 4 %); *empty* = within 1 % of the discharge cutoff (again above
    cutoff + 4 %).
  - **Safe swap:** HBA lowers a battery first and raises the other only into room that the
    batteries' *read-back* registers leave, i.e. after the lower has landed. A battery that
    cannot be reached keeps its share reserved — it may still be running on its old limit.
  - Writing an unchanged limit costs no EEPROM cycle (Marstek firmware change guard), and
    limits only change on full/empty/settings changes — a few writes per day.
  - Joining a group starts the battery's own limits from its registers, so an 800 W
    plug-in battery is never raised without you saying so.
    Leaving a group (back to *Own*) writes the battery's own limits back into its registers,
    so no group share (e.g. 800 W charge because it was full) stays behind as its limit. A group with a missing max
    power stays inactive and says so (Overview + Advanced settings banner).
  - **Use at your own risk:** this is a software limit, not electrical protection — a firmware
    bug, a battery reset, an app setting or a configuration mistake can exceed it. Always have
    an electrician check the installation; it must be safe without HBA.
  - New: `sensor.hba_power_limits` (state *Not used* / *Check settings* / *Active*;
    intended limits, groups, full/empty, last known limits as attributes),
    `automation.hba_power_groups_apply_limit_registers`, a *Power groups* section in
    Advanced settings; the register tiles per battery only show while it is in *Own*.
- **Strategy during EV charge: "Charge alongside EV"** (HBA-only) — while the car charges,
  the normal strategy keeps running instead of being replaced: it alone decides *whether*
  the batteries charge (e.g. a cheap hour), but they never discharge into the car (*Timed EV
  charge* still does, on purpose). Who gets the connection depends on the energy in the
  batteries:
  - below **Batteries first below** (`input_number.hba_ev_battery_priority_energy`, kWh of
    usable energy — e.g. what the house needs at night) the batteries charge at full power
    and the charger's own load balancing slows the car;
  - above it the car keeps its speed: the batteries only use what keeps each phase under
    **Phase limit** (`input_number.hba_ev_phase_current_limit`, default 22 A — just below a
    Peblar's ~22.5 A load-balancing threshold), computed every cycle from the per-phase grid
    power. **Define `sensor.p1_meter_power_l1/_l2/_l3`** (W, positive = import; optional
    `sensor.p1_meter_voltage_l1/_l2/_l3`, else 230 V) in `hba_config.yaml`, like
    `sensor.p1_meter_power` — see EXAMPLE 3 there. Only the phases with batteries are needed;
    missing ones are named in a banner (`binary_sensor.hba_phase_sensors_missing`) and get
    no room. Existing installs keep their `hba_config.yaml`: copy the example from the repo.
  - **Car max current** (`input_number.hba_ev_max_current`, default 16 A): with the charger's
    power defined (`sensor.ev_charger_power`, or `sensor.ev_charger_power_l1/_l2/_l3` per grid
    phase — EXAMPLE 4/5 in `hba_config.yaml`), *car first* keeps the room the car still needs
    to reach that current free. Without it the batteries filled the room the car wanted after
    the charger's load balancing throttled it, and the car stayed slow (prod: 5.3 instead of
    10.5 kW for 2.5 minutes). The reservation only ever lowers the batteries' room; without a
    charger sensor HBA works as before. Insights shows what is held for the car per phase.
  - Needs the phase of each battery (`input_select.hba_marstek_mX_phase`, Advanced settings;
    *Not set* counts against every phase) and an EV charger whose load balancing measures the
    whole connection (CT clamps at the grid connection). The per-phase cap goes into the
    1-second commands, not the EEPROM limit registers.
  - New: `binary_sensor.hba_ev_charge_alongside` (attribute `mode` — *Batteries first* /
    *EV first*), `binary_sensor.hba_batteries_before_ev` (on while the batteries come first,
    whether or not the car charges — for a solar-surplus EV controller such as
    ha-smart-ev-charging's *Home battery priority entity*; both switch back to *EV first* only
    0.2 kWh above the reserve, so a car taking the surplus at the reserve does not flip them, and
    keep their state while a battery's SoC is not read yet, e.g. right after an HA restart) and `sensor.hba_phase_room` (room per phase, recorder-excluded like
    `sensor.p1_meter_power_l*` / `sensor.p1_meter_voltage_l*` / `sensor.ev_charger_power` / `sensor.ev_charger_power_l*`:
    they change on every update and copy sensors that are recorded anyway;
    recorder exclusions take effect after a full HA restart).

- **Battery restart: notification + limits written back** — a restarted battery is
  recognised by its limit registers coming back as 0 after it was unreachable (see Fixed).
  HBA writes the last known values back and sends *Battery Mx restarted*. If the limits still
  read 0 five minutes later, `binary_sensor.hba_power_limits_not_restored` raises an
  Overview banner, a notification and a persistent notification (resolved when fixed).
  A restart is also recognised in Full control by RS485 control coming back as *disabled*
  after the battery was unreachable — a power cycle can keep the limit registers (prod
  2026-10-25: M4 came back reading 2500 / 800, no 0). The message asks to check settings HBA
  cannot read over Modbus, such as an output limit set in the Marstek app.

- **Timed: periods D and E** (HBC v4.12) — up to five periods (A–E), each with its own start,
  stop and strategy; add/remove them with the + / − tiles as before. New
  `sensor.hba_timed_active_period` shows which period applies now (A–E or Default; HBC's
  "Current period"); the Timed view shows it with a clock while Timed is the strategy.
  Apply defaults sets D/E off and their strategy to Self-consumption.

- **Priority battery change interval: "Auto balance (SoC)"** (HBA-only) — "Auto balance" (as
  in HBC) rotates the priority every 30 minutes regardless of SoC. With batteries of different
  power that does not balance: on prod the 800 W battery gave far less per turn in the evening
  peak and stayed ~50 % above the others all night. The new option decides the order from SoC
  every 30 minutes — fullest battery discharges first, emptiest charges first, and a load or
  solar surplus above one battery's max flows to the next in line — and keeps it until the
  next half hour, so a running charge or discharge is never reshuffled. A battery only moves
  up when its SoC differs by more than 3 points. New `sensor.hba_battery_order` (state = the
  battery that discharges first, also mirrored to the priority battery; attributes
  `discharge_order` / `charge_order`); the order is shown under the setting in Advanced
  Settings. "Auto balance", "Daily", "Weekly" and "Never" are unchanged. **It is the new
  default** (apply defaults and fresh installs); existing installs keep their current setting
  until you select it.

- **New "When done charging" option: *Charge PV — use battery if the sun refills it***
  — with the *solar forecast* charge goal, it holds the battery (Charge PV) only when energy
  had to come from the grid; when the forecast surplus covers the whole usable capacity
  (charge target 0 kWh) it continues with Self-consumption. A cheap night hour on a sunny day
  then no longer leaves the battery idle while the house buys grid power the sun replaces
  anyway; on a cloudy day the grid-charged energy is still kept for the expensive hours.
  Target 0 stays 0 however far the battery discharges, so it cannot flip back to grid
  charging. With other charge goals the option behaves exactly like Charge PV.
  It is the new default set by `script.hba_apply_defaults` (was *Full stop*); existing
  installs keep their setting until defaults are applied.
- **Dynamic migration: notification** (`automation.hba_notify_dynamic_migration` / `_resolved`)
  — after the r22 update, a push and persistent notification point to the Overview banner and
  list the two steps every upgrade needs (re-select Dynamic, re-enter max hours).
- **Entity health: notification** (`automation.hba_notify_entity_health` / `_resolved`) — when a
  critical HBA entity is missing or registered under a different entity ID for 5+ minutes, a
  push and persistent notification now list them (previously only the Overview banner).
- **Battery offline: notification** (`automation.hba_notify_battery_offline` / `_resolved`) — a
  configured battery that is unreachable over Modbus for 3+ minutes now sends a push and a
  persistent notification naming it (previously only the Overview banner showed this), and a
  "back online" message afterwards.
- **Master mode periodic reapply** (`automation.hba_master_mode_periodic_reapply`, from HBC
  v4.11.0) — every 5 minutes HBA checks each configured battery's RS485 control mode and
  work mode against the active master mode and corrects any that drifted (firmware update,
  Marstek app, BMS reset). A battery with RS485 off silently ignores every forcible command.
  Unlike HBC it only writes a select that is actually wrong, so a healthy install costs no
  Modbus traffic. `Disabled` is left alone (soft kill-switch). The RS485-mismatch
  notification still fires after 30 s and now says HBA will correct it; the "resolved"
  notification follows once it has.
- **Grid cycle profit** (`sensor.hba_dynamic_cycle_spread`, from HBC v4.11.0) — average gross
  price spread per complete cheap→expensive cycle across the marked Dynamic v2 slots (today
  and tomorrow), in ct/kWh — HBC's `gross_spread`, same calculation. Shown in the Dynamic v2
  section as "Grid cycle profit today".

### Changed

- **Planned: strategy names say what the battery does** — where nothing goes in or out of the battery
  the plan says *Full stop*, or *Charge PV* while the sun is up (sunrise–sunset from `sun.sun`, not the
  forecast amount) and storing is worth it. No more Charge PV at night, no Zero import / Self-consumption
  on an empty battery (was: empty = Self-consumption). The running slot keeps its strategy after running
  empty (e.g. *Zero import*, which stops by itself); the table shows *until empty* / *empty*.
  While the sun is up and a stored kWh is worth less than buying one, such an hour runs *Zero import*
  (or *Self-consumption* instead of *Charge PV*): the battery covers what the forecast missed (a cloud,
  a kettle) instead of the grid, and costs nothing when the sun does cover the house.
- **Planned: after an early Charge / Sell, the plan decides the rest of the slot** — HBA re-plans once
  when the target is reached and runs what that plan says (Full stop, Zero import, Self-consumption or
  Charge PV), instead of always Charge PV after Charge and a fixed rule after Sell. The plan table's
  second line (*↳ … from ~HH:MM*) shows that choice in advance.
- **Batteries stop exactly at their SoC cutoff** — HBA allowed discharging only above
  cutoff + 0.5 % and charging only below cutoff − 0.5 %. With a whole-percent SoC that meant
  "stop at the cutoff", but batteries that report tenths (Venus E 3.0) stopped 0.5 % early:
  with a 13 % cutoff at 13.5 % (prod), leaving ~25 Wh per battery unused per cycle, and a
  100 % charge cutoff counted as full at 99.5 %. The offset was not a hysteresis (it did not
  prevent restarting either) and its stated reason, a relay that chatters, does not exist on a
  Venus E. All checks — distribution, PID anti-windup, Charge / Charge PV / Zero import end
  conditions, Timed EV charge — now compare against the cutoff itself, as HBC does.
  Whole-percent batteries behave as before.

- **Charging follows the battery's own limit** — near full (and when cold) the BMS lowers its
  charge current, and the battery caps every charge setpoint at voltage × that limit, also
  HBA's forced charge. HBA asked for more, the difference was simply lost, and the next
  battery did not get it. The distribution now caps each battery at what its BMS allows right
  now (`sensor.marstek_mX_battery_charge_current_limit` × battery voltage), so the rest goes
  to the other batteries straight away. Venus E 1/2: ~1270 W from 90 %, ~500 W from 95 %;
  Venus E 3.0: 100/80/50 A (above the 2500 W inverter max) and 0 A when full.
  `sensor.hba_total_max_charge_power` uses the same cap; a power group treats 0 A (at ≥ 90 %)
  as full.
- **Slow charge off by default when every battery is a Venus E 3.0** — its BMS allows
  ≥ 2500 W up to full, so HBC's fixed 95 % → 1500 W / 99 % → 1000 W only slowed it down.
  *Apply defaults* now sets both limits to 0 (off) for an all-E 3.0 setup and keeps 1500 /
  1000 W otherwise. Existing installs keep their values.

- **Discharge cutoff default 13 % on a Venus E 3.0** — the battery stops discharging on its
  own just below 13.0 % (its reserve, 100 − app DoD and at least 12 %, is checked against a
  whole-percent SoC — firmware analysis + prod, where every final stop of four E 3.0s was at
  12.9–13.1 % while HBA still commanded discharge). With the old 12 % HBA kept giving a share
  to a battery that delivered 0 W, often for hours. *Apply defaults* now sets 13 % for
  batteries reporting `VNSE3`, 12 % for others; existing installs keep their value — set it
  by hand (Advanced settings → per battery).

- **PID presets shifted up one Ki step; `Regular` is now Ki 0.30** — **Very safe / Safe /
  Regular / Responsive** are now Ki **0.15 / 0.22 / 0.30 / 0.40** (was 0.10 / 0.15 / 0.22 /
  0.30). Measured on production against the 2.25 kW night load on four batteries: residual
  8 s after the step **410 → 137 W**, cost per pulse 0.77 → 0.72 ct, worst brief undershoot
  −188 W. `Safe` is the previous `Regular`. `Responsive` (0.40), measured a night and a day:
  cheaper per step (0.64 ct) but overshoots on large steps (worst −795 W) and oscillates around
  solar balance (~4.5 s swing, hundreds of charge↔discharge switches per hour) — trade-off
  table in DEFAULTS.md, which now also explains what to expect with a slower P1 meter.
  `Low peak (grid limit)` keeps its measured Ki 0.22 (now: Safe without output damping).
  `script.hba_apply_defaults` sets Ki 0.15 to match `Very safe`. Existing installs keep their
  current values until a preset is selected again.
- **Timed and Dynamic have their own views** (HBA layout; HBC keeps one combined view) — the
  "Timed / Dynamic" view is split into **Timed** (`/home-battery-assistant/timed`) and
  **Dynamic** (`/home-battery-assistant/dynamic`). Cards are unchanged; links and the Dynamic
  migration banner point to the new Dynamic view.
- **Timed periods can run past midnight** — a stop time earlier than the start (e.g.
  22:00 → 06:00) now wraps, as in HBC; before, such a period never matched. A period now runs
  up to (not including) its stop time, so back-to-back periods no longer overlap by a second.

- **Batteries now level out: after the priority battery, power goes to the next battery in
  line, not always to battery 1** — HBA (like HBC) filled/emptied the priority battery and then
  batteries 1, 2, 3 … in number order, so the overflow always went to the lowest-numbered
  battery and the highest one lagged, however the priority rotated (production, 4 batteries:
  SoC spread up to 55–68 %; with priority 3, batteries 3+4 almost never shared the load). The
  order is now cyclic from the priority battery (priority 3 → 3, 4, 1, 2), for charging and
  discharging, so each battery is second in line equally often as the priority rotates.
- **Solar-forecast charge goal: the house reserve now shrinks with the remaining day** —
  *Solar reserved for house* is a whole-day amount, but it was subtracted from the
  *remaining* forecast, so the charge target ran away during the day (production, 1 Oct: 12.0
  → 18.0 kWh while the sun filled the battery 9.4 → 13.1 kWh) until a cheap afternoon slot
  charged from the grid. The reserve is now scaled by the share of today's sun still to come
  (remaining ÷ whole-day forecast); target and available then move together (shortfall 2.6 /
  2.3 / 3.3 kWh at 07 / 12 / 15 h that day instead of 2.6 → 6.0). Before sunrise nothing
  changes. Uses the Solar-aware forecast entity (`…_forecast_today`) as the whole-day figure;
  if that is unset or the same entity, behaviour is unchanged. New
  `sensor.hba_usable_battery_energy`; `sensor.hba_solar_forecast_surplus_today` shows
  `house_reserve_remaining` and `remaining_share`. The charge target, distribution card,
  goal-reached and "covers battery" sensors and the Charge script now all read these instead of
  six separate copies of the calculation.
- **Installer shows the commit for non-release installs, and uses the target's own file list**
  — `HBA_BRANCH=dev` (or the `main` fallback) now prints `branch : dev @ <hash> (<date>)` plus
  the commit subject, repeats it on the Done screen, and downloads every file from that exact
  commit (fetching by branch name could mix commits within one run). The installer also hands
  over to the `install.sh` of the version being installed, so its file list always matches:
  `main`'s r21 installer aborted half-way on current `dev` (it still listed the renamed
  `hba_strategy_dynamic_v2.yaml`). Installers from r21 and older lack the hand-off — to install
  `dev` with them, fetch `dev`'s `install.sh`.
- **Persistent notifications go through `script.hba_notify_dispatch`** — alerts pass
  `persistent_id` (optional `persistent_title` / `persistent_message`) and their "resolved"
  counterparts pass `resolve_id`, instead of each automation creating and dismissing its own.
  Behaviour is unchanged (persistent notifications are still created even with HBA push
  notifications switched off), except: without a push target an alert no longer appears in the
  bell twice, and a "resolved" message no longer leaves a bell entry of its own. The HBC
  conflict alert now has a persistent notification too; *Take control* and *Yield to HBC* both
  dismiss it.
- **Unexpected grid export: Overview banner, persistent notification and "resolved"** — the
  alert was push-only; it now also shows as a banner (same conditions: batteries discharging
  while > 1 kW goes to the grid, outside Sell and Timed EV charge), creates a persistent
  notification, and sends a "stopped" message afterwards, like the other alerts. Its text said
  "over 2 minutes"; the sensor turns on after 1 minute.
- **RS485 mode mismatch: Overview banner** — names the battery that has RS485 control
  disabled while HBA is in Full control (previously notification-only; Insights had a row).
- **Battery-not-responding notification explains max-power mismatches** — when a battery
  sits at ~800 W while HBA commands more than 900 W discharge, the notification now says it
  is almost certainly Marstek's **800 W output limit** (the default until unlocked in the
  Marstek app) and names the HBA entity to set to 800. Every not-responding alert also lists
  "HBA's max power higher than the Marstek app allows" as a cause, next to the SoC/BMS ones.
  Text corrected from "30+ s" to the actual 60 s delay. The same information now also shows
  as a **banner on the Overview** while any battery is not responding (per battery:
  commanded vs delivered power and the likely cause), like the other HBA alerts.
- **HBA ↔ HBC handoff section hides when the coexistence package is not installed** —
  Advanced settings showed "Entity not found" cards on installs without
  `hba_hbc_coexistence.yaml`; it now shows a one-line note on how to add it instead.
- **A manual Full stop now beats the EV stop trigger and Timed EV charge** (from HBC v4.13.0)
  — previously an active EV override ran its configured strategy (Standby / Charge PV) or
  the assist push even with Full stop selected. Full stop is now checked first, and
  `binary_sensor.hba_battery_assist_active` turns off under Full stop so the EV side leaves
  `battery_assist` instead of charging from the grid.

---

## v4.10.1-r21 — October 2026

First release on `main` since r11. It also ships **r12 and r13** (their sections below were
written at the time but never merged separately), plus everything listed here. Interim dev
builds carried version strings `v4.10.1-r14` … `r20`; none were released on their own.

### Added

- **Dedicated Solar-aware forecast entity**
  (`input_text.hba_strategy_solar_aware_forecast_entity_id`) — Solar-aware no longer shares
  the Charge goal's solar forecast entity. The two consumers want different sensors: the
  Charge goal reads only the kWh **state**, so `sensor.solcast_pv_forecast_forecast_remaining_today`
  suits it best (a whole-day figure keeps counting solar already produced, which on a dull
  day suppresses grid charging during the cheap hours); Solar-aware integrates the
  `detailedForecast` **attribute**, which only the whole-day `…_forecast_today` sensor
  carries. Sharing one helper forced a choice between a correct charge goal and a working
  solar outlook — picking `remaining_today` silently parked
  `sensor.hba_solar_charge_outlook` in its `No solar detail` fallback (permanent Zero
  import). `sensor.hba_solar_charge_outlook` and `script.hba_strategy_solar_aware` now read
  the new helper, falling back to `input_text.hba_strategy_solar_forecast_entity_id` when
  it is empty, so existing installs are unaffected until they set it. Exposed on the
  dashboard under **Advanced settings → Solar-aware strategy**; `apply_defaults` sets it to
  `sensor.solcast_pv_forecast_forecast_today`.

- **Solar-aware config warning now detects a missing `detailedForecast`** — the
  Advanced-settings alert previously only fired when the forecast entity was unset or
  unavailable, so the most common misconfiguration (a valid sensor that carries no
  half-hourly detail) produced no warning at all — Solar-aware just quietly stopped
  following the outlook. The alert now names the offending entity and says which sensor to
  use.

- **Solar charge outlook sensor** (`sensor.hba_solar_charge_outlook`, in
  `hba_strategy_others.yaml`) — trigger-based template sensor that pre-computes net solar
  energy expected during today's remaining cheap price slots. Reads Solcast's
  `detailedForecast` attribute (list of 30-min `pv_estimate` periods) and integrates the
  proportional overlap with each cheap slot, then subtracts the configurable house load.
  Exposes six attributes: `solar_in_cheap_slots_kwh`, `needed_kwh`, `solar_covers_charge`
  (bool), `cheap_slots_remaining` (int), `last_cheap_slot_ts` (epoch), and
  `self_consume_deadline` (ISO UTC string). Falls back gracefully to a diagnostic state
  naming the missing input — `"No solar entity"` (configured entity absent/unavailable),
  `"No solar detail"` (entity lacks the `detailedForecast` attribute — wrong Solcast sensor
  or half-hourly detail attribute disabled), or `"No price data"` (no price marks);
  re-evaluates on every price-data change and every 15 minutes. Resolution-aware: works
  correctly with both PT1H and PT15M price data.

- **Solar-aware house load** (`input_number.hba_strategy_solar_aware_house_load`) — new
  helper for the average household consumption to subtract from solar production when
  computing net solar available for charging (default: 300 W).

- **Solar-aware strategy: decision-tree rewrite** — `hba_strategy_solar_aware` now reads
  from `sensor.hba_solar_charge_outlook` instead of computing inline. Six-step decision
  tree (evaluated in order): (1) no cheap slots remain today → Self-consumption; (2) outlook
  in a diagnostic fallback state → Zero import (safe fallback); (3) total solar forecast < threshold →
  Self-consumption (not a solar day); (4) solar covers full charge need → Zero import; (5)
  current time before `self_consume_deadline` → Zero import (still time to export); (6) else
  → Self-consumption. Fixes a 15-min resolution bug where the old code used `slot_ts + 3600`
  to check slot expiry — now uses `as_timestamp(m.end)` from the marks array.

- **Overtemperature notification** — `automation.hba_notify_battery_overtemperature` fires
  when any `sensor.marstek_mX_internal_temperature` reaches ≥ 60 °C for 2 minutes (10 °C
  below BMS thermal-protection trip at ~70 °C). Sends a push notification (orange, high
  priority) and a persistent HA notification. `automation.hba_notify_battery_overtemperature_resolved`
  clears it when temperature drops below 55 °C for 5 minutes (5 °C hysteresis). All six
  battery slots are covered; M4–M6 never fire on 3-battery systems (sensors unavailable).

- **Entity health check** (`binary_sensor.hba_entity_health`, device_class `problem`) —
  polls ten critical entity IDs with `has_value()` every 5 minutes. Turns `on` (problem)
  when any are unavailable or missing; `missing_entity_ids` attribute lists them. Dashboard
  shows an `ha-alert error` banner at the top of the home view when the sensor is `on`.

- **Anti-windup: `assignable_discharge` variable** — `hba_strategy_self_consumption` now
  computes an `assignable_discharge` local variable that sums max discharge power only for
  batteries where `binary_sensor.hba_marstek_mX_not_responding` is `off`. The I-term clamp
  lower bound uses this instead of total max discharge power, so batteries in thermal
  protection or otherwise unresponsive do not inflate the anti-windup ceiling.

- **Modbus write de-duplication** (`script.hba_write_battery`,
  `input_number.hba_control_write_refresh_secs`, `input_text.hba_last_cmd_m{1-6}`) — every
  forcible charge/discharge command now goes through one script that remembers what it last
  sent per battery and skips the three register writes when the command is unchanged and
  younger than the refresh interval (default 30 s; `0` restores write-every-cycle). Each
  Modbus write costs ~150 ms, so writing all registers for three batteries every cycle took
  ~1.3 s and, with `mode: single`, stretched the control loop to 2.24 s under load —
  skipping every other P1 sample exactly during load steps. Measured on production: 78 % of
  writes set a register to the value it already held; de-duplication cuts writes by 62 %
  and cycle work from 1.30 s to 0.49 s, so the loop runs at the 1.1 s P1 rate again.
  Exposed under **Advanced settings → Modbus command throttling**; Insights → Controller
  state shows the per-battery write cache and its age.

- **Fifth PID preset: `Low peak (grid limit)`** — `Kp 0.35 / Ki 0.22 / Kd 0.1 / error
  damping 20 % / output damping 0 %`. Regular's gains with output damping removed; the only
  preset that is not a pure Ki step. Measured on production against Regular on the recurring
  2250 W load over **two nights** with the two arms **interleaved pulse by pulse**, the arm
  order reversed on the second night: the instantaneous peak 3 s after the step fell by
  **~10 % (p = 0.0008, stratified by night, 29 pulses)** — 19 % on the first night, 7 % on the
  second — with **no cost penalty** (0.71 → 0.64 ct per disturbance, not significant) and no
  degradation of the tail. Output damping smooths the commanded power, so removing it lets the
  batteries swing at the disturbance sooner.
  **This is for a hard *instantaneous* limit — a fuse or a contracted connection cap, where
  1600 W of transient is ~7 A on a phase.** It does nothing for a capacity tariff such as the
  Dutch *capaciteitstarief*, which bills the monthly maximum of **15-minute averages**: 300 W
  lasting 3 s moves a 15-minute average by under 1 W. Use `power_limit_import` for that.
  Regular remains the default.

### Changed

- **Battery-not-responding detector: `delay_on` 30 s → 60 s, plus a SoC guard** — the
  detector compares the commanded power (rewritten every ~1 s) with `ac_power` (polled every
  ~10 s), and the Marstek ramps at only ~460 W/s, so during an ordinary ramp the
  measurement legitimately trails the command. At 30 s this raised false alerts on normal
  regulation. Replaying the condition over 59.7 h of production gave a longest ramp of
  37 s, so 60 s leaves headroom while still catching a real fault promptly. No alert when
  SoC is within 3 % of the relevant cutoff — a near-empty battery declining to discharge is
  expected, not a fault.

- **Charge goal's solar forecast default is now `…_forecast_remaining_today`** —
  `apply_defaults` sets `input_text.hba_strategy_solar_forecast_entity_id` to
  `sensor.solcast_pv_forecast_forecast_remaining_today` instead of the whole-day
  `…_forecast_today`. The whole-day sensor keeps counting solar that has already been
  produced, so from midday onwards the `solar forecast` charge goal saw a surplus that was
  no longer coming and left the batteries uncharged through the cheap hours — worst on a
  dull day, when the grid is the only way to fill them. `remaining_today` shrinks as the
  day goes on. This default was previously pinned to the whole-day sensor only because
  Solar-aware shared the helper and needed its `detailedForecast` attribute; that
  constraint is gone now that Solar-aware has its own entity (above). Tomorrow's helper is
  unchanged — there is no "remaining" variant for a day that has not started.
  **Existing installs keep their current value** until `apply_defaults` is re-run.

- **PID presets rebuilt as a monotone Ki ladder** — **Very safe / Safe / Regular /
  Responsive** at Ki **0.10 / 0.15 / 0.22 / 0.30**, all sharing Kp 0.35, Kd 0.1 and damping
  20 %/10 %. This fixes two real defects in the shipped set: the default `Regular` was Ki
  **0.05**, the *slowest* controller available, and the ordering was not monotone (`Safe` at
  Ki 0.3 was six times more aggressive than `Regular`). `Regular` is now the validated
  operating point — 143 W residual 8 s after a real 2.25 kW step, zero setpoint crossings.
  The presets vary only Ki because **Kp 0.35 is a measured optimum**, bracketed on both sides
  on production (cost per disturbance 0.74 / 0.61 / 0.71 ct at Kp 0.20 / 0.35 / 0.55), and
  damping 20 %/10 % was likewise validated against 0 %/0 %.
  **Breaking:** the `Regular (original HBC)` option has been **removed** — HBC gates its PID
  behind a rate limiter while HBA runs it on every P1 update, so HBC's published gains are
  dramatically more aggressive here and do not transfer. Anything currently sitting on that
  option must be re-selected after the upgrade.

- **Insights view: EV-coordination debugging** — the Controller state card shows the
  during-EV-charge policy and (for Charge PV) the live saturation-gate state
  (🟢 saturated — absorbing residual / ⏸ not saturated — batteries stand down / no gate
  configured). The strategy line is relabelled `Configured:` and the "Flows used" tree no
  longer renders the configured strategy as the parent of EV/assist override flows —
  overrides now appear directly under Control loop with an "overridden while the EV
  charges" note. New **Battery response (24 h)** history-graph of the
  `hba_marstek_mX_not_responding` sensors to see at a glance if/when batteries stopped
  tracking commanded power — shows only the configured batteries (conditional card
  variants per `hba_battery_count`, same pattern as the home-view per-battery graphs).

- **Timed EV charge: no more grid-dump cycling when the EV won't draw** — when Timed EV
  charge (battery assist) is armed but the EV has not drawn power for 3+ minutes (charger
  waiting for a tag scan, car paused via its own limit/schedule, car API dead), the assist
  push is suspended and the dispatch falls through to the **configured strategy** — instead
  of the previous behaviour of cycling ~2 min of full battery export against the overflow
  guard indefinitely. New `binary_sensor.hba_battery_assist_waiting` carries the state
  (recorded, so waiting periods are visible in history); the assist push resumes on the
  next control cycle as soon as the EV-charging entity turns on. The 3-minute startup
  grace exists because the assist push is what creates the export the EV controller ramps
  up on. Only applies when `input_text.hba_strategy_ev_sensor_entity_id` is configured —
  installs without it keep the previous behaviour. Includes waiting/resumed notifications
  and dashboard alerts (Timed EV Charge section + Insights flow card). The active_flow
  label is deliberately untouched: while waiting, the flow shows the fallback strategy
  that is actually running.
  **Pairing note:** automatic resume requires ha-smart-ev-charging ≥ 0.2.8, which keeps
  the charger armed in battery_assist mode while the battery side abstains — older EV
  versions disarm the charger ~5 minutes into a waiting period, after which the car
  cannot resume drawing and assist stays suspended until re-toggled.

- **EV stop trigger policy: boolean → select** —
  `input_boolean.hba_control_has_power_limit_during_ev_charge` is replaced by
  `input_select.hba_control_strategy_during_ev_charge` ("Strategy during EV charge",
  options: Full stop / Standby / peak shave / Charge PV, default Full stop). The first two
  options reproduce the old off/on behaviour. The new **Charge PV** option lets the
  batteries charge the solar residual the EV cannot take — e.g. when surplus sits between
  the 1-phase 16 A maximum (~3.7 kW) and the 3-phase switch threshold (4.8 kW), up to
  ~1.1 kW previously exported unused. Discharge stays disabled and Charge PV's setpoint
  targets ~0 W grid, so the batteries only absorb what the EV leaves exported and never
  compete with the charger (the EV project adds battery charging power back into its
  excess signal, keeping battery activity invisible to the charger's phase/amp decisions).
  Charge PV assumes an EV controller with that battery awareness — with a third-party
  solar-tracking charger that lacks it, the charger would see its surplus shrink and back
  off; use Full stop or Standby there. HBA remains fully standalone: with no EV sensor
  configured (`input_text.hba_strategy_ev_sensor_entity_id` empty) this select is never
  consulted.
  **Saturation gate** (`input_text.hba_strategy_ev_saturated_entity_id`): running Charge PV
  while the EV controller is actively regulating means two control loops share one grid
  signal — observed in production as increased import/export spread (the battery
  trickle-charged ~118 W chasing the charger's regulation noise). When this pointer is set
  to an EV-side "charger saturated" binary_sensor (ha-smart-ev-charging ≥ 0.2.9 publishes
  `binary_sensor.ev_charger_saturated`: commanded limit pinned at 16 A, or the charger
  derated below the commanded value by CT/household load balancing), the Charge PV branch
  only runs while the charger is saturated — a constant load with genuinely unconsumable
  surplus — so the two controllers never regulate the same watts. Chatter is handled on the
  EV side with delay_on/delay_off hysteresis; not saturated falls through to Full stop.
  Pointer empty = previous behaviour (Charge PV whenever the EV charges).
  (An interim dev-branch build briefly shipped
  `input_number.hba_control_ev_charge_pv_export_offset` as a setpoint-offset mitigation;
  the saturation gate supersedes it and the helper was removed — if you pulled that build,
  delete the orphaned entity from the UI.)
  **Migration:** if you had the old boolean ON, select "Standby / peak shave" once; the
  orphaned `input_boolean` entity can be deleted from the UI.

### Fixed

- **Control loop no longer acts on a half-updated P1 reading** — the common P1 template
  (`consumption − production`) changes state twice per DSMR telegram, and the first change
  pairs new consumption with old production. `hba_control_loop` (`mode: single`) started
  on that first change and dropped the second. Measured on production: 43 % of telegrams
  double-trigger, and when the two values differed the PID acted on the half-updated one
  **~80 % of the time** — off by > 500 W in ~630 telegrams/day, up to 3.2 kW. A 100 ms
  settle delay at the start of the loop lets both sensors land (gap p50 16 ms, p99.9
  43 ms); the second trigger is dropped silently and the strategy reads the settled value.
  Verified after deploy: 0 of 425 cycles used a half-updated value. The next telegram is
  ≥ 1 s away, so the loop rate is unaffected.
- **Self-consumption: "unsupported operand type(s) for +: 'float' and 'str'"** — with
  error dampening on, an error that repeats exactly between cycles left a floating-point
  residue (e.g. `d_term = -3.55e-16`). HA's template type inference treats
  scientific-notation output as a string, so that cycle aborted. All PID intermediates
  are now rounded to 3 decimals; stored terms were already rounded to 0.1, so control
  behaviour is unchanged.

- **Total loss of battery control when the priority battery index exceeded
  `battery_count`** — the distribution waterfall seeded its order with the priority
  battery without checking it exists; that phantom battery absorbed all power, so every
  real battery was commanded to stop. Hit on production when `battery_count` was lowered
  after auto-balance had rotated priority to battery 2: the pack sat at 0 W under a full
  Sell command. `hba_set_batteries` now clamps the index to `1..battery_count` in both the
  charge and discharge branches. With the rotation interval on **Never**, the stale index
  would otherwise have persisted indefinitely.

- **Dynamic v2: duplicated price slots** — when the Frank Energie integration (HiDiHo01
  fork) failed its tomorrow-fetch it appended a second copy of today's prices (24 slots as
  48 entries). Extreme-Pair Matching then marked duplicate slots, so a configured 5 cheap /
  2 expensive hours yielded only 3 / 1, and the Lab price table showed cheap midday hours
  as cheap night hours. `sensor.hba_energy_prices_data` now de-duplicates by timestamp, and
  the price table assigns each slot to its day by timestamp instead of list position. Both
  are no-ops on clean data.

- **Insights mode stayed on forever after a restart** — the 15-minute auto-off needed a real
  off → on transition, and restoring `input_boolean.hba_control_is_debug_mode` to `on` at
  startup is not one, so a restart during Insights mode left it on (writing PID terms at
  ~1 Hz) indefinitely. The automation now also re-arms on HA start, and re-enabling Insights
  restarts the 15-minute window.

- **Timed EV charge stall watchdog** (`binary_sensor.hba_battery_assist_stalled`) — ON
  when the assist push is commanding discharge (`sensor.hba_active_strategy` ==
  `Discharge to EV`) but the pack has delivered < 150 W for 3+ continuous minutes: the
  BMS is refusing (e.g. the V3 firmware's ~13% floor sits above a 12% configured cutoff,
  thermal protection, faults) or Modbus writes are being silently ignored — behaviour the
  SoC-based eligibility checks cannot see. While ON, `hba_battery_assist_active` drops,
  so the EV side leaves `battery_assist` mode and stops the charger instead of charging
  from grid. Deliberately stateless (no latch that can get stuck): the sensor's 30-min
  `delay_off` is the hold-off, after which assist gets one clean retry; a persistent
  stall re-trips after 3 min, bounding grid draw to ~3 min per half hour. The
  active-strategy condition inherently excludes the legitimate low-power states
  (assist-waiting fallback, grid-overflow branch). Notification on each trip; Overview
  alert banner + Insights checklist rows (stalled state and per-battery dischargeable
  check) added.

- **Timed EV charge kept the EV charging from grid after the batteries hit their
  per-battery discharge cutoffs** — `binary_sensor.hba_battery_assist_active` gated only
  on *average* pack SoC vs `hba_battery_assist_min_soc`, while `hba_set_batteries` skips
  each battery individually at its `discharging_cutoff_capacity` (+0.5 buffer). When every
  battery was at its own cutoff but the average still sat above `min_soc` (unbalanced pack,
  or `min_soc` ≤ the cutoffs), assist stayed armed with zero deliverable watts: the EV
  remained in `battery_assist` mode — which deliberately never stops on lack of excess —
  and charged from grid (observed in production 2026-07-17: ~48 min of ~4 kW grid import,
  batteries at 0–1 W). The sensor now additionally requires at least one battery to be
  individually dischargeable, using the exact `hba_set_batteries` discharge-eligibility
  check (SoC > per-battery cutoff + 0.5, inverter not Fault/unknown/unavailable), so
  assist ends the moment HBA can no longer assign discharge power to any battery.

- **PT15M: `mark_now` refreshed only hourly** — `sensor.hba_energy_prices_data`'s time
  trigger was `hours: /1`, so with 15-minute price resolution the pre-computed `mark_now` /
  `is_now` attributes lagged slot boundaries by up to 45 minutes (a cheap slot starting at
  HH:15 would not reach the Dynamic v2 dispatch until the next full hour). The trigger is
  now `minutes: /15`; with hourly price data the extra evaluations recompute an identical
  result, so PT1H behaviour is unchanged.

- **Insights "Dynamic pricing — now" card showed v1 windows while running Dynamic v2** —
  the cheap/expensive times came from the v1 contiguous-window `input_datetime` helpers
  (driven by the v1 `cheapest_hrs` helper and only recalculated hourly / on v1 helper
  changes), so with Dynamic v2 active the displayed windows neither matched the marks nor
  reacted to the v2 max-hours helpers. The card now branches on the active strategy: for
  Dynamic v2 it renders today's actual marked slots from `sensor.hba_energy_prices_data`
  (contiguous slots merged into ranges, e.g. "13:00–15:00, 17:00–18:00"), which update
  immediately on max-cheap/expensive-hours or delta-threshold changes since the sensor
  triggers on those helpers; for Dynamic v1 the contiguous window display is unchanged.

- **Solar-aware debug card disappeared in the `Insufficient` state** — the Insights
  "Solar-aware — now" markdown card used `| strftime('%H:%M')` as a Jinja *filter*, which
  does not exist in HA templates (`strftime` is a datetime *method*; unknown filters only
  error when the branch containing them actually executes). With outlook `Covered` the
  deadline branch was never taken and the card rendered; with `Insufficient` (e.g. cheap
  hours reduced so remaining slots can't cover the charge) the deadline branch executed,
  the template errored at runtime, and the whole card vanished. Both occurrences replaced
  with `| as_timestamp(0) | timestamp_custom('%H:%M')` (verified to render correct local
  time). Reproduced empirically: a template sensor executing `| strftime` fails to create,
  while the same expression inside a never-taken `{% if false %}` branch loads fine.

- **Frank Energie PT15M resolution support** — `sensor.hba_energy_prices_data` hardcoded
  `datapoints_per_hour = 1` and assumed 3600-second slot intervals. When the Frank Energie
  integration is configured to PT15M resolution (`select.frank_energie_settings_resolution = pt15m`),
  the sensor now detects the slot interval dynamically (96 entries/day at 15-min intervals)
  and adjusts all downstream calculations: `now_slot_ts` floors to `step_sec`; cheap/expensive
  slot caps scale by `pph`; `end_str` uses `step_sec` instead of 3600. The dashboard price
  table was already resolution-aware and required no changes.

- **Anti-windup Self-consumption I-term clamp** — I-term in `hba_strategy_self_consumption`
  is now clamped to `[−assignable_discharge, assignable_charge]`, where `assignable_discharge`
  excludes batteries currently marked `not_responding`. Previously the anti-windup used total max
  discharge power regardless of which batteries were actually responding.

- **PID reset on Zero import entry** — `automation.hba_zero_import_pid_reset` now also fires
  on entry to Zero import (covers the Solar-aware → Zero import path). Previously only Sell
  and Charge had on-entry PID resets.

- **Entity names and unique_ids** — all six `not_responding` binary sensors renamed to
  `"HBA Marstek M{N} Not Responding"` (entity_id `binary_sensor.hba_marstek_mX_not_responding`).
  `"Estimated Profit per kWh"` → `"HBA Estimated Profit per kWh"` (`sensor.hba_estimated_profit_per_kwh`).
  Three stale unique_ids corrected: `hba_active_strategy`, `hba_is_charging`, `hba_charge_goal_reached`.

---

## v4.10.1-r13 — June 2026

### Added

- **Battery not-responding sensors** — six `binary_sensor.hba_marstek_mX_not_responding`
  (delay_on: 30 s) detect when a configured battery stops tracking commanded power: RS485
  enabled + |commanded power| ≥ 300 W + |actual − commanded| > 15% sustained for 30+ s.
  Used as availability gates in the anti-windup clamp and to surface per-battery status in
  the Insights view.

- **RS485 mode mismatch sensor** — `binary_sensor.hba_rs485_mode_mismatch` (delay_on: 30 s)
  fires when the master mode is Full control but any configured battery has RS485 control
  disabled. Attribute `mismatched_batteries` lists the affected M-slots.

- **Notifications file** — all notification automations and the `script.hba_notify_dispatch`
  routing script moved to a dedicated `hba_notifications.yaml` package file, keeping
  `hba_strategies_core.yaml` focused on strategy dispatch.

---

## v4.10.1-r12 — June 2026

### Added

- **Solar-aware strategy** — new `hba_strategy_solar_aware` dispatches between *Zero import*
  and *Self-consumption* based on whether cheap hours remain today and the remaining solar
  forecast exceeds a configurable threshold (default 20 kWh).
  - **Before the cheap window on a sunny day** → Zero import: all solar production exports
    to the grid for maximum revenue. Charging happens during the configured cheap window
    (e.g. Dynamic v2 → Charge PV).
  - **After the cheap window, or on a cloudy day** → Self-consumption: batteries absorb
    solar surplus and cover evening loads.
  - Selectable as the default sub-strategy for Dynamic v2 and Timed; also available as a
    standalone strategy.
  - One new helper: `input_number.hba_strategy_solar_aware_forecast_threshold_kwh`
    (default: 20 kWh via `hba_apply_defaults`).
  - Cheap-hours detection is today-only — tomorrow's prices published mid-afternoon by
    Frank Energie don't incorrectly keep the strategy in Zero import mode all evening.
  - Falls back silently to Self-consumption when the solar forecast entity is not configured
    or when Dynamic v2 prices are unavailable.
  - Dashboard: conditional "Solar-aware settings →" navigation tile appears in the
    timed-dynamic and Dynamic v2 views when the default is set to Solar-aware; a dedicated
    section in Advanced Settings shows the threshold helper, a description, and a
    configuration warning when the solar entity or prices are missing.

### Fixed

- **Zero import: discharge spike on strategy switch** — Zero import now resets PID state
  (`input_number.hba_control_i_term` and `hba_control_pid_output` to 0) on entry. Previously,
  a stale I-term carried over from a prior charging sub-strategy (e.g. Dynamic v2 cheap →
  Charge PV, then transitioning to Zero import as the default) sat inside the
  `charge_disabled` anti-windup clamp range `[−assignable_discharge, 0]` and was not
  corrected within 1–2 cycles. This caused an immediate discharge spike the moment
  `charge_disabled` took effect — even when P1 was already near zero or about to go
  negative from solar surplus. The fix aligns Zero import's on-entry PID reset with the
  existing reset policy already applied by the Charge and Sell strategies.

---

## v4.10.1-r11 — June 2026

### Changed

- **Recorder: cell voltage sensors excluded** — `sensor.marstek_m*_battery_cell_*_voltage`
  added to `recorder: exclude:` entity_globs. With three batteries × 16 cells each, these
  generate ~90 000 state writes/day. Live values remain readable in Developer Tools; the
  useful chart target is `sensor.marstek_m*_battery_cell_voltage_delta` (min/max spread).
- **Recorder: raw Modbus sensors excluded** — `sensor.marstek_m*_forcible_charge_power_number`,
  `sensor.marstek_m*_forcible_discharge_power_number`, and `sensor.marstek_m*_inverter_state_number`
  added to `recorder: exclude:`. These are the raw Modbus register reads backing the already-excluded
  template entities and update on every poll (~38 000 writes/day combined).
- **Recorder: `select.marstek_m*_forcible_charge_discharge` restored** — removed from
  `recorder: exclude:` so that charge/discharge mode transitions are visible in history.
  The select changes state infrequently (only on direction changes) and is useful for
  diagnosing control-loop behaviour.
- **`input_number.hba_control_pid_output` intent clarified** — explicitly kept in the
  recorder (useful for PID chart history) and excluded only from the logbook. The previous
  "uncomment to exclude" comment was ambiguous and has been replaced with an explanatory note.

---

## v4.10.1-r10 — June 2026

### Added

- **Logbook noise suppression** — new `logbook: exclude:` block in `hba_helpers.yaml`
  hides all high-frequency HBA/Marstek control-loop entities (battery power/mode selects,
  scripts, PID state, idle timestamps, flow-trace helpers) from the HA logbook. Without
  this, the logbook accumulates ~800 000 entries/day from internal battery control calls.
- **Recorder: Marstek control outputs now excluded** — `number.marstek_m*_forcible_charge_power`,
  `number.marstek_m*_forcible_discharge_power`, and `select.marstek_m*_forcible_charge_discharge`
  added to `recorder: exclude:`. These were generating ~136 000 state changes/day with no
  diagnostic value.
- **`install.sh`: logbook Modbus domain check** — installer now warns if `configuration.yaml`
  is missing the Modbus domain logbook exclusion and shows the snippet to add. The exclusion
  is kept out of `hba_helpers.yaml` itself because other packages (e.g. EV charger) also use
  Modbus and should not be silently suppressed.

---

## v4.10.1-r9 — June 2026

### Fixed

- **`hba_set_batteries` default branch: missing idle-timer hold** — when a battery's PID share
  dropped to 0 (e.g. total load < priority battery max), the default branch immediately sent a
  hard stop (`select = stop`) with no idle-timer check. The battery relay disengaged on the very
  next cycle. Fixed: the default branch now mirrors `getStopSolution()` from Node-RED — sends a
  1 W directed hold while `time_idle < idle_time`, hard stop only after the timer expires.

- **Write-symmetry: both power registers always equal** — in all active and idle-hold paths,
  `forcible_charge_power` and `forcible_discharge_power` are now written to the same value
  (`share` W or 1 W). Previously the non-active register was zeroed, risking relay disengagement
  if the battery processed the 0 W write before the `select` mode change. Only full stop and
  idle-stop (`select = stop`) paths still write 0 to both registers — those are the only
  intentional relay-disconnect points. Matches HBC behaviour.

- **Direction-flip guard: redirect to previous direction** — when the direction-flip guard fires
  (PID wants to flip charge↔discharge but magnitude < hysteresis), the output is now mirrored
  into the previous direction at the same magnitude (`|output| × prev_sign`) instead of being
  zeroed. Zeroing caused an unnecessary 1 W idle hold on every boundary crossing; the redirected
  output keeps the battery actively working near the setpoint. Matches Node-RED HBC behaviour.

---

## v4.10.1-r8 — June 2026

### Breaking: entity renames

Unit suffixes removed from entity IDs for consistency — all other HBA helpers omit the unit
from the ID. Update any automations or templates that reference these directly.

| Old | New |
|---|---|
| `input_number.hba_target_grid_consumption_in_w` | `input_number.hba_target_grid_consumption` |
| `input_number.hba_control_hysteresis_in_w` | `input_number.hba_control_hysteresis` |
| `input_number.hba_battery_assist_min_soc_pct` | `input_number.hba_battery_assist_min_soc` |

`sensor.hba_total_battery_power` unique_id also updated (`hba_total_battery_power_in_w` →
`hba_total_battery_power`) — HA will treat this as a new entity and history will not be linked.

### New features

- **"Battery Assisted EV Charging" renamed to "Timed EV Charge"** — clearer name; entity IDs
  (`hba_battery_assist_*`) are unchanged to preserve HA history.

- **Timed EV Charge: car connected condition** — new optional `input_text.hba_battery_assist_car_connected_entity`.
  When set, `binary_sensor.hba_battery_assist_active` only activates if that entity is `on`.
  Leave empty to ignore (default).

- **Timed EV Charge: max discharge power** — new `input_number.hba_battery_assist_max_discharge_power`
  caps discharge power during the window. `0` (default) means use the battery hardware maximum.
  Range 0–25 000 W to cover up to 6 batteries at single-phase max.

- **Timed EV Charge: reserved energy sensor** — new `sensor.hba_battery_assist_reserved_energy`
  shows how much energy the home can still use after assist stops: `max(0, min_soc − cutoff) × capacity`
  per battery. Reads `0 kWh` when `min_soc ≤ cutoff` (hardware stops at the same point).

- **Timed EV Charge: PID reset** — new `automation.hba_battery_assist_pid_reset` clears
  `input_number.hba_control_pid_output` to 0 when assist starts, stops, or when the
  self-consumption overflow guard releases while assist is active.

- **Notifications framework** — `script.hba_notify_dispatch` routes notifications to a
  configurable legacy `notify.mobile_app_*` service, falling back to persistent notifications
  when the helper is empty. `binary_sensor.hba_notify_target_invalid` validates the configured
  target; `automation.hba_notify_target_validation` surfaces a persistent notification when
  misconfigured. New `input_boolean.hba_notifications_enabled` master switch.

### Fixed

- **`hba_grid_exporting_sustained` overflow guard sign error** — battery power condition was
  `< -500` but `sensor.hba_total_battery_power` is positive when discharging. Changed to `> 500`.

- **Notify validator: modern notify entities rejected** — `notify.xyz` names that correspond to
  a registered HA notify entity silently fail as legacy service calls. The validator now flags
  them as invalid using a `notify.mobile_app_` prefix check (more reliable than the previous
  `states.notify` lookup, which HA may not re-evaluate when notify entities change).
  `available_notify_services` attribute correctly shows `notify.mobile_app_*` legacy service names
  (previous `map('replace', ...)` call was silently a no-op in HA's Jinja2).

- **`sensor.hba_battery_assist_reserved_energy` formula** — hardware-locked energy (below
  `discharging_cutoff_capacity`) was included, making the sensor misleadingly high when
  `min_soc ≤ cutoff`. Fixed to `max(0, min_soc − cutoff) × capacity`.

### Changed

- **Flow label rename** — `Battery assist → EV discharge` → `Timed EV charge → Discharge to EV`.
  Overflow label: `Timed EV charge — Grid overflow → Self-consumption`.
- **Label consistency** — `Standby / peak shave` sub-label casing consistently lowercase everywhere.

### Dashboard

- **EV Charge view** — EV Stop Trigger and Timed EV Charge combined into a single "EV Charge"
  view (path: `ev-charge`). EV Stop Trigger is shown first; Timed EV Charge below it. Advanced
  Settings has two subtitle nav links (EV Stop Trigger, Timed EV Charge) both pointing to this view.
- **Notifications view** — moved out of Advanced Settings into its own view (tab). Notes it is
  an HBA-specific feature not part of HBC.
- **Auto-entities list of notification automations** — Notifications view shows all
  `automation.hba_*notif*` automations with enable/disable toggles.
- **Compact defaults buttons** — "Apply section defaults" and "Reset to defaults" are now
  inline entities rows with `last-triggered` timestamp.
- **Timed EV Charge section** — shows average SoC, reserved energy, and max discharge power.
- **Send test notification** — inline entities row instead of full-width button card.

---

## v4.10.1-r7 — June 2026

### Fixed

- **`hba_grid_exporting_sustained` overflow guard sign error** — the battery power
  condition was `< -500` but `sensor.hba_total_battery_power` is positive when
  discharging. Changed to `> 500`. Previously the overflow guard in battery assist mode
  never triggered, allowing batteries to discharge into the grid unchecked.

---

## v4.10.1-r6 — June 2026

### New feature: Battery Assisted EV Charging

Discharges batteries during a configured time window to direct that capacity to an EV
charger — useful when you have excess battery reserves and want to maximize EV charge
before the car is needed.

**New helpers:**
- `input_boolean.hba_battery_assist_enabled` — master on/off toggle
- `input_datetime.hba_battery_assist_start_time` / `hba_battery_assist_end_time` — discharge window
- `input_number.hba_battery_assist_min_soc` — SoC floor; assist stops when average SoC drops below this

**New sensors:**
- `sensor.hba_average_battery_soc` — average SoC across all configured batteries (also used internally by the Charge and Sell strategy goal checks, replacing inline loops)
- `binary_sensor.hba_battery_assist_active` — true when enabled, within the time window, and SoC above the floor; use this in an automation to start/stop EV charging
- `binary_sensor.hba_grid_exporting_sustained` — true when grid export exceeds 1 kW sustained for 2+ minutes with batteries discharging; used as an overflow guard to fall back to self-consumption

**Strategy dispatch:** the battery assist branch is evaluated above the EV stop trigger in `hba_run_strategy`. When active, batteries discharge at max power via `hba_set_batteries`; falls back to self-consumption if the overflow guard fires.

**Notification:** `automation.hba_unexpected_export_notify` fires a persistent notification when the grid exports unexpectedly (overflow guard active but battery assist is off).

**Dashboard:** new Battery Assisted EV Charging section in Advanced Settings with all controls and status tiles.

---

## v4.10.1-r5 — June 2026

### Improvements

- **Packages moved to `packages/hba/` subdirectory** — HBA files now live under
  `packages/hba/` instead of directly in `packages/`. The installer migrates
  existing installs automatically (asks before moving old files). No HA config
  change required — `!include_dir_named packages` recurses into subdirectories.

---

## v4.10.1-r4 — May 2026

### Improvements

- **Reduced database writes** — HBA scripts, the control loop automation, per-battery
  idle timestamps, and flow-trace helpers are now excluded from the recorder. Eliminates
  tens of thousands of low-value state writes per day.

---

## v4.10.1-r3 — May 2026

### Bug fixes

- **Auto balance priority rotation** — Rotation did not occur under certain circumstances
  (e.g. all batteries charging at mid-range SoC). Fixed to rotate every 30 minutes
  as intended.

### Dashboard

- **Version mismatch warning** — A full-width error banner appears at the top of the
  dashboard when the loaded packages report a different version than the dashboard expects.
  Prompts to reload YAML. Requires `sensor.hba_version` (added in this release).

- **View headers updated** — All view headers now show the current HBA version. Previously
  stuck on v4.10.0-r1.

### New entities

- `sensor.hba_version` — reports the version of the currently loaded HBA packages.
  Used by the dashboard mismatch check; also useful to verify what version is running.

---

## v4.10.1-r2 — May 2026

Minor fixes to reduce log noise and correct HA validation warnings.

### Fixes

- **Solar forecast sensors: invalid `state_class`** — `device_class: energy` requires
  `state_class: total` or `total_increasing`, not `measurement`. Fixed on all four
  solar forecast sensors (`hba_solar_forecast_today/tomorrow` and the surplus variants).

- **Control loop log noise** — `mode: single` on the P1-triggered control loop logs
  "Already running" on every dropped trigger (~1/s during normal operation). Added
  `max_exceeded: silent` to suppress it — behaviour is unchanged, drops still occur.

---

## v4.10.1-r1 — May 2026

Aligns with HBC v4.10.1. Neither bug fixed in HBC v4.10.1 affects HBA — the midnight
price rollover and decimal kWh display issues were already handled correctly. This release
ships two bugs found during initial testing.

### Bug fixes

- **Multi-battery distribution: only priority battery received power** *(critical)* —
  A Jinja2 for-loop scoping bug in `hba_set_batteries` caused only the priority battery to
  receive charge or discharge commands; all other batteries always got 0 W. Affected all
  strategies (Sell, Charge, Self-consumption, etc.).

- **Auto balance cycling every ~75 min instead of 30 min** — The rotation check ran every
  15 min with a hard 1-hour gate, giving worst-case 75-min intervals. Aligned with original
  HBC: checks every 30 min, no time gate (the SoC-limit condition prevents redundant rotations).

### Dashboard

- **Idle state label** — Batteries past their idle timeout now show "⏸ resting" instead of
  "⏹ timeout" in the Insights debug view. The stop state after `idle_time` expires is
  expected; the previous label looked like an error.

---

## v4.10.0-r1 — May 2026

Initial release of Home Battery Assistant. Full native HA port of HBC v4.10.0 —
no Node-RED required.

### Strategies

All ten strategies from HBC v4.10.0 are implemented:

| Strategy | Notes |
|---|---|
| Self-consumption | PID controller, full parameter set |
| Charge PV | Solar-only charging |
| Zero import | Discharge to cover loads, no grid import |
| Standby / peak shave | Soft idle + activates at grid limit breach |
| Charge | Goal-based (full / SoC% / energy kWh / solar forecast) |
| Sell | Goal-based (empty / SoC% / energy kWh) |
| Timed | Up to 3 configurable time windows + default |
| Dynamic v1 | Contiguous window via HACS Cheapest Energy Hours |
| Dynamic v2 | Extreme-Pair Matching; aligned with HBC's "Dynamic 2" |
| Full stop | Stops all batteries, resets PID I-term |

### PID controller
- Kp, Ki, Kd, error dampening, output dampening, hysteresis
- Three-layer oscillation guard: deadband → direction-flip guard → idle hold
- Per-battery idle timers (relay disconnect after configurable idle period)
- I-term stored in `input_number` — survives HA restart (Node-RED loses it on restart)
- Anti-windup: I-term clamped to assignable battery power / Ki
- Four built-in presets: Very safe, Safe, Regular, Regular (original HBC)
  — carried over from HBC and still under review for HBA's implementation
- Hysteresis guidance in Advanced Settings: recommended value is Kp × 50 W

### Dynamic pricing
- v1: HACS Cheapest Energy Hours, all supported price sources
- v2: Extreme-Pair Matching per calendar day, two-pointer algorithm
- Frank Energie sensor entity ID configurable in Advanced Settings
- Threshold binary sensors (`hba_dynamic_cheap_threshold_met` / `…expensive_threshold_met`)
- Estimated profit sensor (shown when expensive strategy = Sell)

### Multi-battery
- Up to 6 Marstek Venus E batteries via Modbus TCP
- Availability gates on unconfigured batteries — no log flooding at low battery counts
- Priority-first load distribution with configurable rotation (Never / Daily / Weekly / Auto)
- Per-battery SoC cutoffs and configurable slow-charge limits near full SoC
- `marstek_m4–m6_modbus_tcp.yaml` generated from fonske's m2 (fonske publishes m1–m3 only)

### Solar forecast
- Solar forecast charge goal (Solcast integration)
- Distribution card: Available / Grid charge / Solar charge portions
- Configurable house consumption reserve (`hba_solar_reserved_for_house`)

### Dashboard
- Close port of the original HBC dashboard (all views, all features)
- Insights view: live flow tracing via `input_text` helpers (replaces Node-RED context sensors)
- Onboarding wizard with Modbus connectivity check per battery
- Lab features view: Dynamic v2 price marks table + 48h ApexCharts bar chart
- HBA ↔ HBC coexistence panel: handoff buttons + conflict guard

### HBA-specific additions
- **Install script** (`install.sh`): one-line install and update via `curl | bash`;
  handles first-install vs update logic, asks about optional files, warns on
  `configuration.yaml` gaps. Supports `HBA_VERSION=` for pinned installs.
- **HBC coexistence** (`hba_hbc_coexistence.yaml`): Take control / Yield to HBC buttons,
  conflict guard (fires if both run in Full control simultaneously)
- **Factory defaults script** (`hba_apply_defaults`): sets all helpers to sensible
  starting values; safe to re-run; documented in [DEFAULTS.md](DEFAULTS.md)
- **`initial:` removed** from all user-configurable helpers — HA now restores from
  `.storage/` on restart instead of resetting to coded defaults

### Installation (fresh)
See [README — Installation](README.md#installation) for full instructions.
Quick start (from `/config`):
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Dennis-Q/marstek-venus-rs485-hba/main/install.sh)
```
