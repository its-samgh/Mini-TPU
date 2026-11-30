# VGA matrix multiplication comparison

Open `tpu_vga.qpf` in Quartus and run **Start Compilation**. Program the DE1-SoC with `output_files/tpu_vga.sof` and connect a PS/2 keyboard to the board.

1. Press **KEY0** to clear both matrices and results. Set **SW3:SW2** for the size before typing the first digit. The green cell marks the current entry, and both input and result grids resize to match.
2. Type a top-row digit from **0** to **9**, then press **Enter** to save it. **Backspace** clears the pending digit. Fill A first, then B, left to right across each row. Enter only the active N×N cells of each matrix. A red cell signals a keyboard frame error. Type the digit again to continue. The first pending digit locks the size until **KEY0**, including if you cancel that digit with Backspace; changing size switches during entry, computation, or restart has no effect.
3. Once **LEDR2** lights, press **KEY1** to start both multipliers. Press **KEY1** again to rerun the same matrices or **KEY0** to enter a new pair.

| SW3:SW2 | Size N | Values to enter (A + B) | TPU steps | Sequential steps |
| --- | --- | --- | --- | --- |
| `00` | 4×4 | 32 | 10 | 64 |
| `01` | 2×2 | 8 | 4 | 8 |
| `10` | 3×3 | 18 | 7 | 27 |
| `11` | 4×4 | 32 | 10 | 64 |

The physical systolic array still has 16 MACs. Smaller modes feed zero outside the active rows and columns and stop after `3N−2` steps. The sequential multiplier visits just the active cells and takes `N³` steps. Unused storage entries stay zero.

A and B show the saved inputs in cyan and magenta. The arrows mark the directions in which their values enter the systolic array.

The top result grid shows the TPU and the bottom grid shows the sequential multiplier. Each cell shows a white dash until its first product arrives, a yellow running sum while accumulating, and a green final sum after the Nth product. The board shows the TPU count on `HEX1:HEX0` and the sequential count on `HEX3:HEX2`. Each pair holds its final count until reset or restart.

Set **SW1:SW0** to choose the shared step rate. You can change it during a run. Both methods keep their current sums and counts.

| SW1:SW0 | Step rate | Sequential time for 4×4 |
| --- | --- | --- |
| `00` | Manual. Press **KEY2** for each step. | 64 presses |
| `01` | 1 step/sec | 64 sec |
| `10` | 4 steps/sec | 16 sec |
| `11` | 8 steps/sec | 8 sec |

In manual mode, press **KEY1** to start the run, then use **KEY2** to advance. Holding **KEY2** counts as one press.

| Method | MAC units | First result | Full matrix | Completion order |
| --- | ---: | ---: | ---: | --- |
| TPU | 16 available | N | 3N−2 | Diagonals |
| Sequential | 1 | N | N³ | Left to right across each active row |

For a quick 2×2 lab check, set **SW3:SW2 = 01** and **SW1:SW0 = 01**, reset, then enter A as `1, 2, 3, 4` and B as `5, 6, 7, 8`, pressing Enter after each digit. Start with **KEY1**. Both outputs should be `[[19, 22], [43, 50]]`, with `HEX1:HEX0 = 04` and `HEX3:HEX2 = 08`.

For a 4×4 check, fill A's rows with 1, 2, 3, and 4 and B's rows with 5, 6, 7, and 8, repeating each value across its row. Both C grids should finish with rows of 26, 52, 78, and 104.

## Read the code

1. The PS/2 decoder validates keyboard frames. Each confirmed digit goes into a shared matrix pair at row/column positions within the selected N×N region, using a four-column storage stride. Entry becomes ready after `2N²` values, and both matrices stay stable until **KEY0** clears them. [keyboard_decoder.v](../rtl/keyboard_decoder.v)
2. The Milestone 2 logic runs the feeder, MAC array, and HEX readout. Both multipliers share the step pulse from the divider or the debounced **KEY2** button. The divider starts a new interval when the speed changes, and the VGA scanner keeps running at 50 MHz. [m2-tpu.v](../rtl/m2-tpu.v) [tpu_vga.v](../rtl/tpu_vga.v)
3. The sequential multiplier uses one product and one accumulation on each enabled edge. A zero-based cell at row `r` and column `c` receives its Nth product at step `N * (N*r + c + 1)`. The TPU finishes the same cell at step `N + r + c`. The 160×120 renderer uses those counts for colors and resizes all four grids to N×N. [tpu_vga.v](../rtl/tpu_vga.v)
4. The course adapter takes the pixel's `x`, `y`, and `color` and drives the monitor. This copy uses the course's black 160×120 background. [vga_adapter.v](../vga/adapter/vga_adapter.v)

For a project created in the Quartus wizard, set the top-level entity to `tpu_vga` and the device to `5CSEMA5F31C6` (Cyclone V). The settings file lists the Verilog sources, the MIF and SDC files, and the board pin assignments. Keep the background at `vga/black.mif` relative to the Quartus project folder. [tpu_vga.qsf](../tpu_vga.qsf)

The active project pin assignments are taken from the supplied [DE1_SoC.qsf board template](<../pin assignment/DE1_SoC.qsf>). All 77 top-level signal bits, including PS/2, KEY2, SW2 and SW3, have matching locations and 3.3-V LVTTL standards. The full-board template is kept as a reference; the project settings use only signals exposed by `tpu_vga`. The existing `tpu_vga.sdc` remains the active timing constraint file.

## Simulate

The integration test uses the board top level with a VGA simulation shell. It checks PS/2 digits and Enter, Backspace, bad parity and frame timeout recovery, entry cursors and start gating, 2×2/3×3/4×4 entry and zero padding, size locking, every shared computation step, all speed modes, button bounce/hold, both HEX counts, resized grids and completion colors, restart, and reset. It compares both multipliers against an independent matrix-product reference.

```sh
iverilog -g2012 -s tpu_vga_tb -o /tmp/tpu_vga.vvp \
  rtl/mac.v rtl/systolic_array_4x4.v rtl/m2-tpu.v rtl/keyboard_decoder.v \
  rtl/tpu_vga.v sim/vga_adapter/vga_adapter.v sim/tpu_vga_tb.v
vvp /tmp/tpu_vga.vvp
```

Use the simulation shell only for this test; Quartus uses the course adapter from `vga/adapter` instead. Quartus compilation and DE1-SoC testing are pending.
