# 2×2 systolic array

[`rtl/systolic_array_2x2.v`](../rtl/systolic_array_2x2.v) connects four [MACs](week-9.md). The feeder sends one 4-bit unsigned A value into the left of each row (`a_left_0`, `a_left_1`) and one 4-bit unsigned B value into the top of each column (`b_top_0`, `b_top_1`). Each MAC passes A to its right and B down on the next enabled edge. The four 9-bit running sums are available as `c00`, `c01`, `c10`, and `c11`, where the first digit is the row and the second is the column.

Pulse `reset` high for one rising edge before each product to clear both the sums and the forwarded operands. For `C = A × B`, drive these inputs before each rising edge with `enable` high:

| Enabled edge | `a_left_0` | `a_left_1` | `b_top_0` | `b_top_1` | Outputs complete after edge |
| --- | --- | --- | --- | --- | --- |
| 1 | A[0][0] | 0 | B[0][0] | 0 | |
| 2 | A[0][1] | A[1][0] | B[1][0] | B[0][1] | `c00` |
| 3 | 0 | A[1][1] | 0 | B[1][1] | `c00`, `c01`, `c10` |
| 4 | 0 | 0 | 0 | 0 | All four |

The fourth enabled edge lets the last operands already inside the array reach the bottom-right MAC. Read the result after that edge and drive `enable` low to hold it. A rising edge with `enable` low and `reset` low pauses both the sums and the operands in flight, so it doesn't count toward the four edges.

## ModelSim

From the repository root, enter these commands in the ModelSim Transcript:

```tcl
vlib work
vlog -sv rtl/mac.v rtl/systolic_array_2x2.v sim/systolic_array_2x2_tb.v
vsim -onfinish stop work.systolic_array_2x2_tb
add wave -radix unsigned sim:/systolic_array_2x2_tb/*
run -all
```

If the `work` library already exists from the single-MAC simulation, skip `vlib work`.

The testbench multiplies `[1 2; 3 4]` by `[5 6; 7 8]` and expects `C = [19 22; 43 50]`. It checks the partial sums on every step, pauses mid-product, and verifies that reset clears the array and that the maximum dot product (450) fits in every output. A passing run prints `PASS: 2x2 systolic array product, timing, pause, reset, and maximum sum`.

## Icarus Verilog

From the repository root:

```sh
iverilog -g2012 -s systolic_array_2x2_tb -o /tmp/systolic_array_2x2.vvp \
    rtl/mac.v rtl/systolic_array_2x2.v sim/systolic_array_2x2_tb.v
vvp /tmp/systolic_array_2x2.vvp
```
