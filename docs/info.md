## How it works

A register-only RV32E boot program uses an 8-bit streaming lookup engine and signed Booth MAC to compute a four-term dot product of 20. It checks three multiplication configurations against 60 and then accepts UART commands. Commands 0x00 through 0x08 select addition, subtraction, AND, OR, XOR, one-bit left and right shifts, unsigned Wallace multiplication and unsigned division. Commands 0x09, 0x0A and 0x0B select signed Booth multiplication, accumulation and accumulator clear. Bit 7 selects the Peres-based implementation of ADD, SUB and Wallace multiplication. FPGA LUTs and conventional CMOS cells implement the Boolean functions; the design makes no physical energy-recovery claim.

## How to test

Supply a 20 MHz clock. Enable the design, hold RX on ui_in[1] high and assert then release active-low reset. Use UART at 115200 baud, 8N1. At boot, four eight-byte reports precede byte 0x42. A request contains a command followed by two byte operands. Wait for the eight-byte response before issuing another request. It contains 0xA5, the echoed command, a four-byte little-endian result, flags (overflow/error, sign, carry, zero) and execution cycles. For example, transmit 87 FE 03 and expect A5 87 FA 02 00 00 00 04.

## External hardware

The Tiny Tapeout demo-board UART bridge uses ui_in[1] for RX and uo_out[0] for TX. No external memory is required.

## Detailed behavior

The core resets synchronously. The external active-low reset can assert the reset synchronizer asynchronously. Keep the clock running during startup and assert reset when selecting the design; deselecting with the clock running holds it in reset. A UART framing error or overrun clears on the next good byte. Signed MAC wraps to 32 bits and sets V for signed overflow. For unsigned multiplication flag bit 2 is the raw high bit of the 16-bit product. The eight-entry stream ROM indexes the lowest three input bits. Firmware uses x0 through x15.
