# Week 9 single MAC

[`rtl/mac.v`](../rtl/mac.v) implements one multiply-accumulate (MAC) cell for the Mini-TPU systolic array. Each cell keeps a running sum for one output matrix entry and passes its operands to the next cells in the array.

## Number format

Both operands are 4-bit unsigned integers (0–15). A product is 8 bits and can reach 225. The default 9-bit accumulator holds up to 511, which covers the maximum 2×2 dot product of 450. For a 4×4 dot product, set `ACC_WIDTH` to 10 to hold up to four products totaling 900.

## Clock behavior

| Condition at rising edge | `sum` | `a_out` and `b_out` |
| --- | --- | --- |
| `reset` is high | Clear to zero | Clear to zero |
| `reset` is low and `enable` is high | Add the product of `a_in` and `b_in` | Capture the current inputs |
| Both are low | Hold the previous sum | Hold the previous operands |

Reset is synchronous and takes priority over enable. In the array, `a_out` goes to the cell on the right and `b_out` goes to the cell below. With a shared enable, those cells sample the forwarded operands on the next enabled edge.

## Simulation

From the repository root, enter these commands in the ModelSim Transcript.

```tcl
vlib work
vlog rtl/mac.v sim/mac_tb.v
vsim -onfinish stop work.mac_tb
add wave -radix unsigned sim:/mac_tb/*
run -all
```

The testbench checks the sum after every rising edge used by the test. It verifies the sequence 0 → 6 → 26 for the input pairs (2, 3) and (4, 5), forwarded operands, the disabled hold, reset priority, and the maximum 2×2 sum of 450. A passing run prints `PASS: MAC reset, accumulation, forwarding, hold, and maximum sum`.
