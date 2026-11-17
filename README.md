# Mini-TPU

ECE241 project to build a Verilog matrix multiplier using a systolic array of multiply-accumulate (MAC) units.

## Milestone 1

Demo a 2×2 matrix multiplication on the FPGA and verify the result and timing in ModelSim.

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
