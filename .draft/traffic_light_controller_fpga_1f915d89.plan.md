---
name: Traffic Light Controller FPGA
overview: Build an 8-state HLSM traffic light controller in VHDL for the DE-2 board, reusing the lab_10 SRAM unchanged to store the two independent programmable green durations, following the exact lab_10/memory file structure and coding style (component files + package + top_level with U1/U2 port maps + testbench).
todos:
  - id: copy-sram
    content: Create traffic_light/ and copy SRAM.vhd unchanged
    status: pending
  - id: clkdivider
    content: Write clkDivider.vhd with generic divisor
    status: pending
  - id: switchloader
    content: Write SwitchLoader.vhd (SW to SRAM writer)
    status: pending
  - id: controller
    content: Write TrafficController.vhd (8-state HLSM, 3-process style)
    status: pending
  - id: sevenseg
    content: Write sevenSeg.vhd decoder
    status: pending
  - id: package
    content: Write myTrafficCompo.vhd component package
    status: pending
  - id: toplevel
    content: Write top_level.vhd wiring all components to DE-2 pins
    status: pending
  - id: testbench
    content: Write tb_top_level.vhd covering all scenarios
    status: pending
  - id: simulate
    content: Run simulation and verify all scenarios pass
    status: pending
isProject: false
---

# Traffic Light Controller (DE-2, VHDL)

All files go in a new folder `traffic_light/`, written in the same style as [lab_10/memory](lab_10/memory) — lowercase keywords, `bhv` architectures, 3-process FSM (state register / next-state / output) like [lab_10/memory/MemController.vhd](lab_10/memory/MemController.vhd), a component package like [lab_10/memory/myMemCompo.vhd](lab_10/memory/myMemCompo.vhd), and a top_level that only wires components with `U1:, U2: ...` port maps and short comments.

## Block diagram

```mermaid
flowchart LR
    SW["SW(7:0)"] --> Loader[SwitchLoader]
    Loader -->|"Write addr 0 = NS, addr 1 = EW"| RAM["SRAM (unchanged)"]
    RAM -->|Data_out = green seconds| FSM[TrafficController]
    FSM -->|Read_Addr| RAM
    CLK[CLOCK_50] --> Div[clkDivider]
    Div -->|1 Hz tick| FSM
    KEY0["KEY(0) ped"] --> FSM
    KEY1["KEY(1) emergency"] --> FSM
    FSM --> LEDR["LEDR(9:0)"]
    FSM --> Seg[sevenSeg x3]
    Seg --> HEX["HEX2:HEX0"]
```

## Files

1. **`traffic_light/SRAM.vhd`** — exact copy of [lab_10/memory/SRAM.vhd](lab_10/memory/SRAM.vhd), zero changes. Address 0 holds NS green seconds, address 1 holds EW green seconds (each SW nibble zero-extended to 32 bits). Independent addresses keep the two durations fully independent.

2. **`traffic_light/clkDivider.vhd`** — divides 50 MHz to a 1-clock-wide 1 Hz tick pulse. `generic (divisor : integer := 50_000_000)` so the testbench can shrink it (e.g. 10) for fast simulation.

3. **`traffic_light/SwitchLoader.vhd`** — tiny component that continuously writes the switches into SRAM: alternates each clock between `Write_Addr = 0, Data_in = SW(3:0)` and `Write_Addr = 1, Data_in = SW(7:4)`, `Write = '1'` always. This is what makes the durations runtime-programmable with no reprogramming.

4. **`traffic_light/TrafficController.vhd`** — the 8-state HLSM, in the same 3-process pattern as `MemController`:
   - `type state_type is (ns_green, ns_yellow, all_red_1, ew_green, ew_yellow, all_red_2, ped_walk, ped_clear);`
   - **Clocked process**: state register + countdown register + ped-request latch. On state entry, countdown loads from SRAM `Data_out` (green states, clamped to min 1 if switches read 0) or from constants (`YELLOW_TIME = 3`, `ALLRED_TIME = 2`, `WALK_TIME = 6`). Decrements on the 1 Hz tick. `KEY(0) = '0'` (active-low) sets `ped_pending` at any time; it clears when `ped_walk` is entered.
   - **Next-state process**: combinational, transitions when count hits 0; `all_red_1`/`all_red_2` branch to `ped_walk` if `ped_pending = '1'`, otherwise to the opposite green. `ped_clear` is the all-red after walk that returns to `ns_green`.
   - **Output process**: drives NS/EW light vectors, walk LED, pending LED. Emergency (`KEY(1) = '0'` held) forces both roads red and walk off **here only** — the state register and countdown are untouched, so release resumes exactly where it was. Also drives `LEDR(9)` while held.
   - Also outputs: `Read_Addr` to SRAM (set to the upcoming green's address during yellow/all-red so `Data_out` is ready before green entry, `Read = '1'` permanently), the current count (for HEX1:HEX0), and a 3-bit state code (for HEX2).

5. **`traffic_light/sevenSeg.vhd`** — 4-bit binary to active-low 7-segment decoder. Count is at most 15, so tens/ones split is a simple `if count > 9` comparison.

6. **`traffic_light/myTrafficCompo.vhd`** — package declaring all five components, same layout as `myMemCompo.vhd`.

7. **`traffic_light/top_level.vhd`** — DE-2 ports: `CLOCK_50`, `KEY(1 downto 0)`, `SW(7 downto 0)`, `LEDR(9 downto 0)`, `HEX0/HEX1/HEX2`. Instantiates U1 clkDivider, U2 SwitchLoader, U3 SRAM, U4 TrafficController, U5–U7 sevenSeg, with internal wire signals and the same comment style as your existing top_level. Pin mapping per the proposal table (LEDR[2:0] NS G/Y/R, LEDR[5:3] EW G/Y/R, LEDR[6] walk, LEDR[7] pending, LEDR[9] emergency).

8. **`traffic_light/tb_top_level.vhd`** — testbench using `divisor => 10` so one "second" is 10 clocks. Scenarios covered in order:
   - Reset and normal cycle: SW = `1000_0101` (NS = 5 s, EW = 8 s), verify full NS green → yellow(3) → all-red(2) → EW green → yellow → all-red sequence and countdown values.
   - Runtime reprogramming: change SW mid-green, confirm the *current* phase finishes with the old value and the *next* green entry uses the new value.
   - Independence: NS and EW use different values simultaneously.
   - Pedestrian: press KEY0 during NS green → pending LED on immediately, phase not interrupted, walk served at the next all-red, pending cleared after service.
   - Emergency: hold KEY1 mid-green → all LEDs red instantly; release → same state and remaining count resume.
   - Zero guard: SW nibble = 0 → green clamps to 1 second.

## Verification

Compile and simulate the testbench with GHDL or ModelSim (whichever is available on this machine) and check all scenario assertions pass.