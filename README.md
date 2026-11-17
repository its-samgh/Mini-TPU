# Mini-TPU

Mini-TPU is an ECE241 project to build a Verilog matrix multiplier on the DE1-SoC FPGA board. Board switches select a preset pair of integer matrices. An input feeder streams their values into a 4×4 systolic array of multiply-accumulate (MAC) units, which compute the 16 entries of the result matrix in parallel. The final demo will show the result matrix on VGA and the cycle count on the board's HEX displays.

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
