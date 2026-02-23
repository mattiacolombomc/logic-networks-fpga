# Logic Networks — VHDL Hardware Component on Artix-7 FPGA

> **Grade: 30L/30 (top honors)** — Politecnico di Milano, A.Y. 2023/2024

## What it does

A synthesizable VHDL component that processes a memory sequence of **K words** (8-bit, up to 1024 entries) stored at a configurable base address:

- Replaces every zero-valued word with the **last non-zero word** seen in the sequence
- Computes a **credibility score** (starts at 31, decrements on each zero, resets to 31 on each non-zero) and writes it back to memory alongside each word
- Handles edge cases: leading zeros, C clamped at 0, multi-run support without reset

## Architecture

Clean **FSM + Datapath** split — control logic and data routing are fully decoupled:

```
FSM states: S0 → toReadW → Swait → decide → {StoreWnotZero | SwriteW} → SwriteC → SpostWriteC → stopState
```

The datapath manages address generation, word/credibility registers, a 10-bit counter, and memory read/write routing. All signals are synchronous on the rising edge; reset is asynchronous.

## Synthesis results

| FPGA | Tool | Max frequency |
|---|---|---|
| Artix-7 XC7A200T | Xilinx Vivado | **~262 MHz** |

## Interface

```vhdl
entity project_reti_logiche is
  Port (
    i_clk      : in  std_logic;
    i_rst      : in  std_logic;                      -- async reset
    i_start    : in  std_logic;
    i_add      : in  std_logic_vector(15 downto 0);  -- base address
    i_k        : in  std_logic_vector(9 downto 0);   -- sequence length
    o_done     : out std_logic;
    o_mem_addr : out std_logic_vector(15 downto 0);
    i_mem_data : in  std_logic_vector(7 downto 0);
    o_mem_data : out std_logic_vector(7 downto 0);
    o_mem_we   : out std_logic;
    o_mem_en   : out std_logic
  );
end project_reti_logiche;
```

Memory is a single-port synchronous Block RAM (write-first mode) provided by the test bench — not synthesized as part of the design.

## Files

| File | Description |
|---|---|
| `project_reti_logiche.vhd` | Full RTL source (FSM + Datapath) |
| `relazione.pdf` | Project report |
