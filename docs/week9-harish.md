
# Week 9 Matrix Presets and Input Timing

## Matrix Presets

For the initial 2×2 systolic array, we selected two matrices with known multiplication results.

$$
A = \begin{pmatrix}
1 & 2 \\
3 & 4
\end{pmatrix}
\qquad
B = \begin{pmatrix}
5 & 6 \\
7 & 8
\end{pmatrix}
$$

Expected result:

$$
C = AB = \begin{pmatrix}
19 & 22 \\
43 & 50
\end{pmatrix}
$$

These values allow us to verify each MAC's accumulated result independently.

## Input Timing

The systolic array receives matrix A from the left and matrix B from the top. Each MAC forwards A rightward and B downward through registers, introducing a one-cycle delay between neighbouring cells.

To ensure corresponding operands reach each MAC simultaneously, inputs must be staggered based on their row and column positions.

Using zero-based indexing, the input cycles are:

$$
t_A(i,k)=i+k,\qquad t_B(k,j)=j+k
$$

where `i` is the row, `j` is the column, and `k` is the multiplication term index.

This produces the following feeder schedule:

| Cycle | A top | A bottom | B left | B right |
|---|---|---|---|---|
| 0 | 1 | 0 | 5 | 0 |
| 1 | 2 | 3 | 7 | 6 |
| 2 | 0 | 4 | 0 | 8 |
| 3+ | 0 | 0 | 0 | 0 |

Zeros are used as padding when no useful operand is being injected.

## Expected Results

Each MAC accumulates the products corresponding to one output element.

| MAC | Calculation | Final Sum |
|---|---|---|
| 00 | 1 × 5 + 2 × 7 | 19 |
| 01 | 1 × 6 + 2 × 8 | 22 |
| 10 | 3 × 5 + 4 × 7 | 43 |
| 11 | 3 × 6 + 4 × 8 | 50 |

With registered forwarding and no additional pipeline delays, the final output is accumulated on cycle 3 (the fourth enabled clock edge).

This timing schedule will be implemented in the Week 10 matrix feeder and verified in ModelSim with the 2×2 MAC array.
