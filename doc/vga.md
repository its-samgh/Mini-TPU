# Simple VGA demo

Open `tpu_vga.qpf` in Quartus and run **Start Compilation**. Program the DE1-SoC with `output_files/tpu_vga.sof`. Press **KEY0** to reset, then **KEY1** to run. A and B show the single fixed pair from the Milestone 2 feeder. C starts blank.

The HEX displays advance once per second. The top-left result appears at `04`, the two cells on the next diagonal appear at `05`, and the bottom-right appears at `10`.

| Matrix | Values from top row to bottom row |
| --- | --- |
| A | 1, 2, 3, 4 repeated across each row |
| B | 5, 6, 7, 8 repeated across each row |
| C | 26, 52, 78, 104 repeated across each row |

## Read the code

1. The Milestone 2 logic runs the feeder, MAC array, and HEX readout. The VGA top level receives its existing step count and the 16 running sums. [m2-tpu.v](../rtl/m2-tpu.v)
2. The display code has two counters that walk the pixels of a 160×120 screen. It draws the A and B values that match the fixed feeder. For C, a cell at zero-based row `r` and column `c` gets its fourth product at step `4 + r + c`. The pixel logic uses that test to decide when to draw the decimal digits from the array. [tpu_vga.v](../rtl/tpu_vga.v)
3. The course adapter takes the pixel's `x`, `y`, and `color` and drives the monitor. This copy uses the course's black 160×120 background. [vga_adapter.v](../vga/adapter/vga_adapter.v)

For a project created in the Quartus wizard, set the top-level entity to `tpu_vga` and the device to `5CSEMA5F31C6` (Cyclone V). The settings file lists the eight Verilog sources, the MIF and SDC files, and the board pin assignments. Keep the background at `vga/black.mif` relative to the Quartus project folder. [tpu_vga.qsf](../tpu_vga.qsf)

Icarus Verilog simulation checked all ten HEX counts, the fixed inputs, and the visible result digits on each step. The simulated adapter used behavioral models for the FPGA RAM and PLL. Quartus compilation and a monitor test are pending.
