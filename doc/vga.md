# VGA matrix multiplication comparison

Open `tpu_vga.qpf` in Quartus and run **Start Compilation**. Program the DE1-SoC with `output_files/tpu_vga.sof`. Press **KEY0** to reset and **KEY1** to start or restart both multipliers. A and B show the shared inputs in cyan and magenta. The arrows mark the directions in which their values enter the systolic array.

The top result grid shows the TPU and the bottom grid shows the sequential multiplier. Each cell shows a white dash until its first product arrives, a yellow running sum while accumulating, and a green final sum after the fourth product. Both methods advance on the same one-second step pulse. The board shows the TPU count on `HEX1:HEX0` and the sequential count on `HEX3:HEX2`. Each pair holds its final count until reset or restart.

| Method | MAC units | First result | Full matrix | Completion order |
| --- | ---: | ---: | ---: | --- |
| TPU | 16 | 4 | 10 | Diagonals |
| Sequential | 1 | 4 | 64 | Left to right across each row |

| Matrix | Values from top row to bottom row |
| --- | --- |
| A | 1, 2, 3, 4 repeated across each row |
| B | 5, 6, 7, 8 repeated across each row |
| C | 26, 52, 78, 104 repeated across each row |

## Read the code

1. The Milestone 2 logic runs the feeder, MAC array, and HEX readout. The divider continues producing step pulses until the sequential multiplier finishes. [m2-tpu.v](../rtl/m2-tpu.v)
2. The sequential multiplier uses one product and one accumulation on each enabled edge. A zero-based cell at row `r` and column `c` receives its fourth product at step `4 * (4*r + c + 1)`. The TPU finishes the same cell at step `4 + r + c`. The 160×120 renderer uses those counts for the colors in both grids. [tpu_vga.v](../rtl/tpu_vga.v)
3. The course adapter takes the pixel's `x`, `y`, and `color` and drives the monitor. This copy uses the course's black 160×120 background. [vga_adapter.v](../vga/adapter/vga_adapter.v)

For a project created in the Quartus wizard, set the top-level entity to `tpu_vga` and the device to `5CSEMA5F31C6` (Cyclone V). The settings file lists the eight Verilog sources, the MIF and SDC files, and the board pin assignments. Keep the background at `vga/black.mif` relative to the Quartus project folder. [tpu_vga.qsf](../tpu_vga.qsf)

Icarus Verilog simulation checked the shared inputs, running sums, VGA colors, and both HEX counts at each step, and confirmed that the final matrices match. Quartus compilation and a monitor test are pending.
