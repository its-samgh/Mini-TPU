# VGA matrix multiplication comparison

Open `tpu_vga.qpf` in Quartus and run **Start Compilation**. Program the DE1-SoC with `output_files/tpu_vga.sof` and connect a PS/2 keyboard to the board.

1. Press **KEY0** to clear both matrices and results. The green cell marks the current entry.
2. Type a top-row digit from **0** to **9**, then press **Enter** to save it. **Backspace** clears the pending digit. Fill A first, then B, left to right across each row. A red cell signals a keyboard frame error. Type the digit again to continue.
3. Once **LEDR2** lights, press **KEY1** to start both multipliers. Press **KEY1** again to rerun the same matrices or **KEY0** to enter a new pair.

A and B show the saved inputs in cyan and magenta. The arrows mark the directions in which their values enter the systolic array.

The top result grid shows the TPU and the bottom grid shows the sequential multiplier. Each cell shows a white dash until its first product arrives, a yellow running sum while accumulating, and a green final sum after the fourth product. The board shows the TPU count on `HEX1:HEX0` and the sequential count on `HEX3:HEX2`. Each pair holds its final count until reset or restart.

Set **SW1:SW0** to choose the shared step rate. You can change it during a run. Both methods keep their current sums and counts.

| SW1:SW0 | Step rate | Sequential time from start |
| --- | --- | --- |
| `00` | Manual. Press **KEY2** for each step. | 64 presses |
| `01` | 1 step/sec | 64 sec |
| `10` | 4 steps/sec | 16 sec |
| `11` | 8 steps/sec | 8 sec |

In manual mode, press **KEY1** to start the run, then use **KEY2** to advance. Holding **KEY2** counts as one press.

| Method | MAC units | First result | Full matrix | Completion order |
| --- | ---: | ---: | ---: | --- |
| TPU | 16 | 4 | 10 | Diagonals |
| Sequential | 1 | 4 | 64 | Left to right across each row |

To check the demo, fill A's rows with 1, 2, 3, and 4 and B's rows with 5, 6, 7, and 8, repeating each value across its row. Both C grids should finish with rows of 26, 52, 78, and 104.

## Read the code

1. The PS/2 decoder validates keyboard frames. Each confirmed digit goes into a shared matrix pair, which stays stable until **KEY0** clears it. [keyboard_decoder.v](../rtl/keyboard_decoder.v)
2. The Milestone 2 logic runs the feeder, MAC array, and HEX readout. Both multipliers share the step pulse from the divider or the debounced **KEY2** button. The divider starts a new interval when the speed changes, and the VGA scanner keeps running at 50 MHz. [m2-tpu.v](../rtl/m2-tpu.v) [tpu_vga.v](../rtl/tpu_vga.v)
3. The sequential multiplier uses one product and one accumulation on each enabled edge. A zero-based cell at row `r` and column `c` receives its fourth product at step `4 * (4*r + c + 1)`. The TPU finishes the same cell at step `4 + r + c`. The 160×120 renderer uses those counts for the colors in both grids. [tpu_vga.v](../rtl/tpu_vga.v)
4. The course adapter takes the pixel's `x`, `y`, and `color` and drives the monitor. This copy uses the course's black 160×120 background. [vga_adapter.v](../vga/adapter/vga_adapter.v)

For a project created in the Quartus wizard, set the top-level entity to `tpu_vga` and the device to `5CSEMA5F31C6` (Cyclone V). The settings file lists the Verilog sources, the MIF and SDC files, and the board pin assignments. Keep the background at `vga/black.mif` relative to the Quartus project folder. [tpu_vga.qsf](../tpu_vga.qsf)

Icarus Verilog simulation checked keyboard entry and error recovery, VGA entry colors, all four speed modes, and both HEX counts. Both methods produced the same final matrix from the typed inputs. Quartus compilation and DE1-SoC testing are pending.
