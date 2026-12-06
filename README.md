# RV32E compute tile on SKY130

A PicoRV32 CPU running register-only RV32E firmware shares an 8-bit arithmetic datapath with a signed Booth MAC, a nine-operation ALU and a streaming lookup engine. Firmware can select conventional or Peres-based ADD, SUB and unsigned Wallace multiplication. The **6×2 Tiny Tapeout layout closed at 20 MHz** with zero setup, hold, slew and capacitance violations across nine extracted corners. [Pinout](info.yaml) · [Commands and UART protocol](docs/info.md)

[**Download the final GDSII**](https://github.com/Kalash4152/riscv-cpu-tapeout/releases/download/sky130-6x2-20mhz/tt_um_rv32e_compute.gds) · [Full submission bundle](https://github.com/Kalash4152/riscv-cpu-tapeout/releases/download/sky130-6x2-20mhz/tt_submission.zip) · [Verified build at `65478a7`](https://github.com/Kalash4152/riscv-cpu-tapeout/actions/runs/47671439605)

![Final routed SKY130 layout of the 6×2 RV32E compute tile](docs/rv32e-layout.png)

*GDS layout rendered by the Tiny Tapeout workflow for the verified build.*

## FPGA board runs

The Digilent Arty A7-100T ran the compute core at 20 MHz. After a BTN0 reset, the 76-word boot program returned **20** for the signed dot product and **60** for each of three multiplier configurations. Each run then interrupted a Booth request after two bytes and used BTN0 to reset the tile. The host verified the second boot before sending 400 commands over the 115200-baud UART.

| Physical capture | Command replies matched | Distinct command bytes | Boots checked | Partial-command recovery |
|---|---:|---:|---:|---|
| [Run 1](docs/verification/board/run1.jsonl) | 400 / 400 | 256 | 2 | Passed |
| [Run 2](docs/verification/board/run2.jsonl) | 400 / 400 | 256 | 2 | Passed |

Both captures include transmitted bytes, expected responses and received responses. The 800 command replies exclude the boot frames and markers. The run status records the SHA-256 of the local FPGA bitstream. [Board run status](docs/verification/board/status.json)

## Simulation results

| Verification | Result |
|---|---|
| Vivado XSim and Icarus Verilog RTL regressions | 16 benches passed in both simulators. Each produced 524,288 arithmetic result, flag and latency records. Python checked the outputs, and the two simulators produced matching traces. [Cross-simulator results](docs/verification/cross-simulator.json) · [XSim audit](docs/verification/xsim-audit.json) · [Icarus audit](docs/verification/icarus-audit.json) |
| Arithmetic and streaming units | The signed Booth MAC covered all 65,536 operand pairs. The ALU passed 767 functional vectors and 226 ordered completions. The stream engine passed 512 ordered transfers under stalls and reset. [Unit test results](docs/verification/unit-tests.txt) |
| CPU, boot ROM and UART | The mixed CPU bench completed 320 commands covering all 256 command bytes. The board-level rehearsal passed 400 commands. All 16 RTL benches passed again during physical closure. [Rehearsal](docs/verification/rehearsal.txt) · [Final RTL regression](docs/verification/icarus.txt) |
| Routed gate-level simulation | The powered-netlist UART test passed. Vivado XSim successfully applied the nominal extracted SDF and passed the wrapper boot, enable/disable, UART idle and GPIO direction checks. [Gate simulation results](docs/verification/gate-simulation.txt) · [SDF comparison](docs/verification/sdf-comparison.txt) |

## Extracted timing at 20 MHz

LibreLane 3.0.17 used the SKY130A high-density standard-cell library and a 50 ns clock period. The table combines three interconnect RC corners with fast, typical and slow silicon. Worst setup slack was **+31.8445 ns** at maximum RC and slow silicon. Worst hold slack was **+0.1087 ns** at minimum RC and fast silicon, above the +0.050 ns design guard.

| RC | Silicon | °C | V | Setup slack (ns) | Hold slack (ns) | Slew violations | Cap violations |
|---|---|---:|---:|---:|---:|---:|---:|
| MIN | FF | −40 | 1.95 | +37.8841 | +0.1087 | 0 | 0 |
| MIN | TT | 25 | 1.80 | +36.9503 | +0.3099 | 0 | 0 |
| MIN | SS | 100 | 1.60 | +32.2885 | +0.8279 | 0 | 0 |
| NOM | FF | −40 | 1.95 | +37.8267 | +0.1106 | 0 | 0 |
| NOM | TT | 25 | 1.80 | +36.8678 | +0.3128 | 0 | 0 |
| NOM | SS | 100 | 1.60 | +32.0533 | +0.8342 | 0 | 0 |
| MAX | FF | −40 | 1.95 | +37.7729 | +0.1130 | 0 | 0 |
| MAX | TT | 25 | 1.80 | +36.7888 | +0.3160 | 0 | 0 |
| MAX | SS | 100 | 1.60 | +31.8445 | +0.8391 | 0 | 0 |

Setup and hold total negative slack were zero in every row. The final layout uses a 200 µm repair wire limit and a fanout limit of six. Adding five signal buffers and rerouting cleared the last 26 worst-corner slew violations. Routing DRC, Magic DRC, LVS and antenna checks passed. The Tiny Tapeout precheck also passed its KLayout, boundary, layer and pin checks. [Full-precision corners](docs/verification/corners.csv) · [Official metrics](docs/verification/metrics.csv) · [Precheck results](docs/verification/precheck.md)

## Reproducing the build

The source list and top module are in [info.yaml](info.yaml). The FPGA working project owns the shared RTL. After edits there, run `scripts/sync_tt.py` from that project and repeat its regressions. In this repository, install [the test requirements](test/requirements.txt) and run `make` in [test/](test/) to exercise the public pins. The [GDS workflow](.github/workflows/gds.yaml) calls the upstream `ttsky27a` action and runs precheck, gate simulation and the nine-corner electrical check.

The release records FPGA hardware verification and ASIC layout signoff. Shuttle acceptance and fabricated-silicon measurements are separate milestones. The template comes from TinyTapeout/ttsky-verilog-template revision `9b7c4c5441c83268b3e53596b471a4e92a3e2ab5`. PicoRV32 retains its upstream license in [src/picorv32.v](src/picorv32.v).
