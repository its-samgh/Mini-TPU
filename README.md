# Mini-TPU

### FPGA-Based Matrix Multiplication Accelerator

A configurable matrix multiplication accelerator implemented in Verilog on the DE1-SoC FPGA, inspired by the systolic architectures used in modern AI accelerators.

Developed to investigate how parallel hardware architectures can optimize matrix operations fundamental to AI model training and inference, Mini-TPU provides a direct, interactive comparison between sequential and parallel computation.

![Verilog](https://img.shields.io/badge/HDL-Verilog-blue)
![FPGA](https://img.shields.io/badge/FPGA-DE1--SoC-red)
![Quartus](https://img.shields.io/badge/Synthesis-Quartus_Prime-purple)
![ModelSim](https://img.shields.io/badge/Simulation-ModelSim-green)

## Key Features

- **Parallel Computation:** 4×4 systolic array consisting of 16 interconnected multiply-accumulate (MAC) processing elements.
- **Configurable Matrix Dimensions:** Supports 2×2, 3×3, and 4×4 matrix multiplication.
- **Sequential Baseline:** Single-MAC architecture for direct computational performance comparison.
- **Dynamic Matrix Entry:** PS/2 keyboard integration with input validation.
- **Real-Time Visualization:** VGA interface displaying input matrices and computation results.
- **Adjustable Computation Speed:** Configurable execution speed and manual clock stepping.
- **Performance Tracking:** Independent computation cycle counters displayed on the FPGA's seven-segment displays.

## System Architecture

The system is organized into modular RTL components responsible for input handling, computation, synchronization, and visualization.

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
    J[Control Logic] --> D
    J --> F
    J --> E
```

### Systolic Array

The parallel architecture consists of 16 MAC processing elements arranged in a 4×4 grid. Matrix operands propagate horizontally and vertically through neighbouring processing elements, allowing multiple multiply-accumulate operations to execute simultaneously.

### Matrix Feeder

A staggered input schedule ensures that corresponding operands arrive at each processing element during the correct computation cycle. This synchronization enables continuous data propagation and accumulation throughout the array.

### Sequential MAC

A single-MAC implementation computes matrix products sequentially, providing a baseline against which the systolic architecture can be evaluated.

## Parallel vs. Sequential Computation

| Architecture | Systolic Array | Sequential MAC |
| :--- | :--- | :--- |
| Processing Elements | 16 | 1 |
| Execution | Parallel | Sequential |
| Data Flow | Between neighbouring PEs | Centralized |
| Hardware Utilization | Higher | Lower |
| Computational Latency | Lower for supported matrix sizes | Higher |
| Matrix Dimensions | 2×2, 3×3, 4×4 | 2×2, 3×3, 4×4 |

Both architectures process identical input matrices under a shared stepping configuration, enabling a direct comparison of computation cycle counts.

## Hardware Controls

| Input | Function |
| :--- | :--- |
| PS/2 Keyboard | Matrix entry |
| KEY0 | System reset |
| KEY1 | Start computation |
| SW3–SW2 | Matrix dimension selection |
| SW1–SW0 | Execution speed / manual stepping |
| HEX Displays | Computation cycle counts |
| VGA Output | Matrix and result visualization |

## Development & Verification

- Modular hardware design using Verilog RTL.
- Functional simulation and timing verification using ModelSim.
- Hardware synthesis and compilation using Intel Quartus Prime.
- Physical implementation and testing on the DE1-SoC FPGA.
- Validation of matrix multiplication results across sequential and parallel architectures.

## Technologies

| Technology | Application |
| :--- | :--- |
| Verilog | RTL hardware design |
| ModelSim | Simulation and debugging |
| Quartus Prime | Synthesis and FPGA programming |
| DE1-SoC | Physical hardware implementation |
| PS/2 | Keyboard communication |
| VGA | Real-time visualization |
| Git & GitHub | Version control and collaboration |

## Contributors

- **Sam Ghasemzadeh**
- **Harish Suhirthan**

University of Toronto — Computer Engineering  
ECE241: Digital Systems · Fall 2026
