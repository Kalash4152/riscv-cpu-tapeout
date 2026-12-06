# RV32E compute tile on SKY130

This folder is a standalone Tiny Tapeout project root. The CPU boots from a 76-word ROM and hosts a signed Booth MAC, nine-operation ALU, selectable Peres arithmetic and a streaming lookup engine. The nominal clock is 20 MHz. [Pinout and integration metadata](info.yaml) and [operation and test instructions](docs/info.md) describe the interface.

The RTL source list is in info.yaml. The packet-level cocotb test uses only the public pins for both RTL and powered gate-level simulation. Install test/requirements.txt, then run make in test/. The GDS workflow invokes the upstream ttsky27a SKY130 action with separate precheck and gate-level jobs. A local build is not a shuttle reservation or an acceptance decision.

The FPGA working project owns the shared source files. After editing the CPU RTL in that project, run scripts/sync_tt.py from the parent project and repeat the regressions. The template is based on TinyTapeout/ttsky-verilog-template revision 9b7c4c5441c83268b3e53596b471a4e92a3e2ab5. PicoRV32 retains its upstream copyright and license in src/picorv32.v.
