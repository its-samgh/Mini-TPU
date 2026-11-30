# Mini-TPU

Mini-TPU is an ECE241 project to build a Verilog matrix multiplier on the DE1-SoC FPGA board. The VGA demo compares a 4×4 systolic array of multiply-accumulate (MAC) units with a sequential single-MAC multiplier. SW3:SW2 selects 2×2, 3×3, or 4×4 multiplication; both methods use the same matrices entered on a PS/2 keyboard. SW1:SW0 selects the shared step speed or manual stepping, and the board's HEX displays show both step counts.

[VGA comparison demo and code walkthrough](doc/vga.md)

## Week 9

[Single MAC design and simulation](docs/week-9.md)

## Milestone 1

Demo a 2×2 matrix multiplication on the FPGA and verify the result and timing in ModelSim.

[2×2 systolic array simulation and feeder timing](docs/systolic-array-2x2.md)

| Owner | Work |
| --- | --- |
| Sam | Build and simulate the 2×2 systolic array. |
| Harish | Build the 2×2 input feeder and HEX readout. |
| Both | Connect the modules and check the FPGA demo against a known matrix product. |

### Integration checklist

- [ ] Agree on the port names, bit widths, and reset behavior.
- [ ] Agree on which operands the feeder sends each clock cycle and when the array outputs are ready.
- [ ] Verify all four output values and their timing in ModelSim.
- [ ] Run the integrated demo on the FPGA and check the HEX readout.
