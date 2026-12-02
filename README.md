# Mini-TPU

Mini-TPU is a Verilog matrix multiplier demo for the DE1-SoC FPGA. Enter two square matrices on a PS/2 keyboard and watch a 16-MAC systolic array and a single-MAC baseline compute the same product on a VGA monitor. The seven-segment displays count the computation steps for each design.

## Run on the DE1-SoC

1. Open [tpu_vga.qpf](tpu_vga.qpf) in Quartus Prime with Cyclone V device support. The project already selects the `tpu_vga` top level and the `5CSEMA5F31C6` device.
2. Run **Start Compilation** and use Quartus Programmer to load `output_files/tpu_vga.sof` onto the board. Connect a PS/2 keyboard and a VGA monitor.
3. Press **KEY0** to clear the matrices and results. Set **SW3:SW2** for the matrix size and **SW1:SW0** for the step rate.
4. Enter A, then B, moving left to right across each row. Type a top-row digit from **0** to **9** and press **Enter** to commit each cell. **Backspace** clears the pending digit. The first digit locks the matrix size until **KEY0**.
5. When **LEDR2** lights, press **KEY1** to start both multipliers. Press **KEY1** again to restart with the same inputs. Use **KEY0** to enter a new pair.

| SW3:SW2 | Matrix size | Total entries | Systolic steps | Sequential steps |
| --- | --- | ---: | ---: | ---: |
| `00` or `11` | 4×4 | 32 | 10 | 64 |
| `01` | 2×2 | 8 | 4 | 8 |
| `10` | 3×3 | 18 | 7 | 27 |

| SW1:SW0 | Shared step rate |
| --- | --- |
| `00` | Manual. Press **KEY2** once per step. |
| `01` | 1 step/s |
| `10` | 4 steps/s |
| `11` | 8 steps/s |

You can change the step rate during a run. The upper VGA result grid shows the systolic array and the lower grid shows the sequential multiplier. A white dash marks a cell waiting for its first product, yellow shows a partial sum, and green shows a finished value. **HEX1:HEX0** shows the systolic count and **HEX3:HEX2** shows the sequential count.

### Try a 2×2 product

Set **SW3:SW2** to `01` and **SW1:SW0** to `10`. Press **KEY0**, then enter `1, 2, 3, 4` for A and `5, 6, 7, 8` for B, pressing **Enter** after each digit. Press **KEY1**. Both result grids should show the same product.

```text
19  22
43  50
```

The systolic display should stop at `04` and the sequential display at `08`.

## How it works

The keyboard interface stores the two input matrices for both multipliers. The systolic feeder sends rows of A from the left and columns of B from the top, staggering their entry so matching operands meet at each multiply-accumulate (MAC) unit. Results finish along diagonals in `3N − 2` steps for an N×N product. The physical array stays 4×4 and the feeder supplies zeros to unused lanes in smaller modes.

The sequential path accumulates one product per step and fills the result matrix in row order, taking `N³` steps. Both paths use the same step enable, so the counts compare how many enabled steps each design needs.

| Source | Role |
| --- | --- |
| [rtl/tpu_vga.v](rtl/tpu_vga.v) | Board top level, sequential multiplier, VGA renderer, and controls |
| [rtl/keyboard_decoder.v](rtl/keyboard_decoder.v) | PS/2 receiver, digit entry, and matrix storage |
| [rtl/m2-tpu.v](rtl/m2-tpu.v) | Systolic feeder, shared step timing, and parallel step count |
| [rtl/systolic_array_4x4.v](rtl/systolic_array_4x4.v) and [rtl/mac.v](rtl/mac.v) | Processing-element grid and MAC logic |
| [sim/tpu_vga_tb.v](sim/tpu_vga_tb.v) | Board-level integration testbench |

## Run the integration simulation

Run the integration test from the repository root with Icarus Verilog.

```sh
iverilog -g2012 -s tpu_vga_tb -o /tmp/tpu_vga.vvp \
  rtl/mac.v rtl/systolic_array_4x4.v rtl/m2-tpu.v rtl/keyboard_decoder.v \
  rtl/tpu_vga.v sim/vga_adapter/vga_adapter.v sim/tpu_vga_tb.v
vvp /tmp/tpu_vga.vvp
```

The testbench checks PS/2 entry and error recovery, all matrix sizes and step modes, intermediate sums, final products, seven-segment outputs, and selected VGA renderer pixels. It prints `PASS` when all checks succeed. It uses a simulation stub for the VGA adapter. See the [VGA guide](doc/vga.md) for more display details and a 4×4 example.

## Contributors

Sam Ghasemzadeh and Harish Suhirthan

University of Toronto · ECE241 Digital Systems · Fall 2026
