# Week 10 - 2x2 Matrix Feeder and HEX Readout

## Overview

This week, we implemented a matrix feeder and HEX cycle counter and integrated them with the 2x2 systolic array.

The feeder provides staggered matrix inputs to account for the one-cycle forwarding delays between MACs. The HEX readout displays the number of completed computation cycles.

## Matrix Feeder

The feeder uses a cycle counter to select the matrix elements supplied to the array.

| Cycle | A Top | A Bottom | B Left | B Right |
|---|---|---|---|---|
| 0 | 1 | 0 | 5 | 0 |
| 1 | 2 | 3 | 7 | 6 |
| 2 | 0 | 4 | 0 | 8 |
| 3+ | 0 | 0 | 0 | 0 |

The feeder advances only when `step_enable` is active. After supplying the matrix elements, it outputs zeros to allow the remaining values to propagate through the array.

## HEX Readout

The readout uses an 8-bit BCD counter to track completed computation cycles.

- `HEX0` displays the ones digit.
- `HEX1` displays the tens digit.
- `LEDR9` indicates counter overflow at 99.
- `LEDR0` indicates completion of the 2x2 multiplication.

A clock divider generates a computation-enable pulse every second from the 50 MHz board clock. The feeder, array, and counter advance together using this pulse.

`KEY0` resets the system, while `KEY1` starts the computation.

## Testing

The integrated feeder and 2x2 array were verified using the `m1.v` ModelSim testbench.

The final output matrix was:

```text
19  22
43  50
```

The top-level design was also tested in DESim, where the HEX displays counted from `00` to `04` and LEDR0 activated upon completion.

For faster simulation, the DESim testbench overrides the clock divider without changing the one-second interval used by the FPGA design.

## Next Steps

- Expand the feeder to support 4x4 matrices.
- Integrate the 4x4 systolic array.
- Connect the expanded cycle counter and prepare the VGA result display.
