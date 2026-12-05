# Mini-TPU
### FPGA-Based Matrix Multiplication Accelerator

![Verilog](https://img.shields.io/badge/HDL-Verilog-blue)
![FPGA](https://img.shields.io/badge/FPGA-DE1--SoC-red)
![Quartus](https://img.shields.io/badge/Synthesis-Quartus_Prime-purple)
![ModelSim](https://img.shields.io/badge/Simulation-ModelSim-green)

Mini-TPU is a configurable matrix multiplication accelerator designed and implemented in Verilog on the DE1-SoC FPGA.

Inspired by modern Tensor Processing Units (TPUs), this project investigates how parallel hardware architectures can optimize matrix multiplication, a fundamental operation in AI model training.

## Key Features

- **Systolic Architecture:** 4×4 array of 16 interconnected multiply-accumulate (MAC) processing elements.
- **Configurable Matrix Dimensions:** Supports 2×2, 3×3, and 4×4 matrix multiplication.
- **Sequential Baseline:** Single-MAC architecture for direct performance comparison.
- **Keyboard Integration:** Dynamic matrix entry through a PS/2 keyboard with input validation.
- **VGA Visualization:** Real-time display of input matrices, partial sums, and completed results.
- **Performance Tracking:** Independent computation counters and adjustable execution speeds, including manual stepping.

## Performance Comparison

Both architectures process identical input matrices under the same execution settings.

| Matrix Size | Sequential | Systolic | Cycle-Count Ratio |
|:---:|:---:|:---:|:---:|
| 2×2 | 8 | 4 | 2× |
| 3×3 | 27 | 7 | 3.86× |
| 4×4 | 64 | 10 | 6.4× |

The systolic architecture achieves an **84.4% reduction in computation steps** for 4×4 matrix multiplication compared to the sequential implementation.

## System Architecture

```mermaid
flowchart TD
    A[PS/2 Keyboard] --> B[Keyboard Decoder]
    B --> C[Matrix Storage]
    C --> D[Matrix Feeder]
    C --> E[Sequential MAC]
    D --> F[4×4 Systolic Array]
    F --> G[VGA Visualization]
    E --> G
    C --> G
    F --> H[Cycle Counters]
    E --> H
    H --> I[HEX Displays]
```

### Systolic Array

A grid of 16 MAC processing elements performs parallel computation as operands propagate horizontally and vertically through neighbouring elements.

### Matrix Feeder

Staggered operand injection synchronizes data arrival across the array, allowing corresponding matrix elements to meet at the correct processing element during each computation step.

### Sequential Multiplier

A single MAC processes one multiplication and accumulation per step, providing a baseline to demonstrate the computational advantage of parallel hardware architectures.

### User Interface

A PS/2 keyboard and VGA monitor allow users to enter custom matrices and observe both architectures computing the same matrix product in real time.

## Development & Verification

- Modular RTL design using Verilog.
- Functional simulation and debugging using ModelSim.
- Integration testing using Icarus Verilog.
- Hardware synthesis using Quartus Prime.
- Physical deployment and testing on the DE1-SoC FPGA.
- Verification across all supported matrix dimensions and execution modes.

## Technologies

| Technology | Application |
|:---|:---|
| Verilog | RTL design |
| DE1-SoC / Cyclone V | FPGA implementation |
| ModelSim | Hardware simulation |
| Icarus Verilog | Integration testing |
| Quartus Prime | Synthesis and programming |
| PS/2 & VGA | Peripheral integration |
| Git & GitHub | Version control |

## Contributors

**Sam Ghasemzadeh & Harish Suhirthan**

Bachelor of Applied Science in Computer Engineering  
University of Toronto  
ECE241 — Digital Systems | Fall 2026

## License

The [MIT License](LICENSE) covers Mini-TPU's original code and documentation.
Bundled third-party materials, including the course-supplied VGA adapter and
background, the DE1-SoC board templates, and the Altera-generated PLL, are
subject to their respective terms.
