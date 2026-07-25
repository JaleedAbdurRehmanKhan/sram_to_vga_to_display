# SRAM to VGA Display Subsystem — Project Explained

> **Course:** RTL Lab — Week 4  
> **Project:** `sram_to_vga_to_display`  
> **Language:** SystemVerilog / Verilog

---

## Table of Contents

1. [What Does This Project Do?](#1-what-does-this-project-do)
2. [Big-Picture Architecture](#2-big-picture-architecture)
3. [Data Flow — Step by Step](#3-data-flow--step-by-step)
4. [Module-by-Module Breakdown](#4-module-by-module-breakdown)
   - [sram.sv](#41-sramsv--the-frame-buffer)
   - [sync_fifo.sv](#42-sync_fifosv--the-rate-matching-buffer)
   - [freq_divider.sv](#43-freq_dividersv--the-clock-tick-generator)
   - [sram_controller.sv](#44-sram_controllersv--the-traffic-cop)
   - [vga_controller.sv](#45-vga_controllersv--the-pixel-consumer)
   - [display_model.sv](#46-display_modelsv--the-virtual-monitor)
   - [top_display_subsystem.sv](#47-top_display_subsystemsv--the-master-wrapper)
5. [Testbench — How It Verifies Everything](#5-testbench--how-it-verifies-everything)
6. [Key Design Concepts Used](#6-key-design-concepts-used)
7. [Signal Glossary](#7-signal-glossary)

---

## 1. What Does This Project Do?

This project models a **complete pixel-streaming pipeline** — the kind of subsystem found inside real display chips and SoCs.

A **producer** (simulated by the testbench) pushes 16 RGB pixels into the system.  
Those pixels travel through:

```
Producer → SRAM → FIFO → VGA Controller → Display Model (virtual screen)
```

The system must handle the fact that the producer writes at **100 MHz** but the display consumes at an effective **25 MHz** (1 pixel every 4 clocks). This is the classic **clock-domain rate mismatch** problem, solved here with an SRAM frame buffer and a synchronous FIFO.

---

## 2. Big-Picture Architecture

```
                        ┌────────────────────────────────────────────────────────────┐
                        │              top_display_subsystem                          │
                        │                                                              │
  prod_wr_en ──────────►│                                                              │
  prod_din   ──────────►│  ┌──────────────────┐    ┌───────────────────┐             │
  prod_ready ◄──────────│  │  sram_controller  │───►│      sram         │             │
                        │  │  (traffic cop)    │◄───│  (frame buffer)   │             │
                        │  └──────────┬────────┘    └───────────────────┘             │
                        │             │ push pixels                                    │
                        │             ▼                                                │
                        │  ┌──────────────────┐                                       │
                        │  │    sync_fifo      │  ◄── bridges write speed / read speed │
                        │  └──────────┬────────┘                                       │
                        │             │ pixels ready                                   │
                        │             ▼                                                │
                        │  ┌──────────────────┐    ┌───────────────────┐             │
                        │  │  vga_controller   │◄───│  freq_divider     │             │
                        │  │  (pixel consumer) │    │  (25 MHz enable)  │             │
                        │  └──────────┬────────┘    └───────────────────┘             │
                        │             │ R, G, B, display_valid                        │
                        │             ▼                                                │
                        │  ┌──────────────────┐                                       │
                        │  │  display_model    │──► frame_done                        │
                        │  │  (virtual screen) │                                      │
                        │  └──────────────────┘                                       │
                        └────────────────────────────────────────────────────────────┘
```

---

## 3. Data Flow — Step by Step

| Step | What Happens |
|------|-------------|
| **1. Write** | Testbench asserts `prod_wr_en` with a 24-bit RGB pixel on `prod_din`. |
| **2. SRAM store** | `sram_controller` checks the SRAM isn't full, then writes the pixel into `sram` at the current `wr_ptr`. |
| **3. FIFO fill** | `sram_controller` simultaneously reads from SRAM at `rd_ptr` and pushes that pixel into `sync_fifo` (as long as FIFO isn't full). |
| **4. Rate limiting** | `freq_divider` pulses `vga_enable` for **one clock cycle every 4 cycles**, simulating a 25 MHz VGA pixel clock. |
| **5. Pixel consume** | On each `vga_enable` pulse, `vga_controller` pops a pixel from FIFO and splits it into `red[7:0]`, `green[7:0]`, `blue[7:0]`. It also pulses `display_valid` for one cycle. |
| **6. Screen paint** | `display_model` captures each pixel on `display_valid` and stores it in its internal `display_memory`. |
| **7. Frame done** | After 16 pixels are stored, `display_model` asserts `frame_done`, signalling the testbench to verify. |

---

## 4. Module-by-Module Breakdown

---

### 4.1 `sram.sv` — The Frame Buffer

**File:** `sources_1/new/sram.sv`

**Purpose:** A simple dual-port memory — one synchronous write port, one combinational (asynchronous) read port. It stores up to **16 pixels** of 24-bit RGB colour.

```
Memory size: 16 entries × 24 bits = 384 bits total
```

**Ports:**

| Port | Dir | Width | Description |
|------|-----|-------|-------------|
| `clk` | in | 1 | System clock |
| `we` | in | 1 | Write enable |
| `waddr` | in | 4 | Write address (0–15) |
| `din` | in | 24 | Pixel data to write |
| `raddr` | in | 4 | Read address (0–15) |
| `dout` | out | 24 | Pixel data read out |

**How it works:**

- **Write side:** On every rising clock edge, if `we = 1`, the pixel `din` is stored at `mem[waddr]`.
- **Read side:** Fully combinational — `dout` is always `mem[raddr]` with no clock delay. This means the SRAM controller gets data back in the same cycle it presents the address.

**Why a separate SRAM?**  
In real systems, a frame buffer holds an entire video frame. Here it's kept small (16 entries) for simulation, but the concept is identical.

---

### 4.2 `sync_fifo.sv` — The Rate-Matching Buffer

**File:** `sources_1/new/sync_fifo.sv`

**Purpose:** A synchronous **First-In First-Out** queue that decouples the fast write side (SRAM controller pushing at 100 MHz) from the slow read side (VGA controller consuming at 25 MHz).

```
FIFO depth: 16 entries × 24 bits
```

**Ports:**

| Port | Dir | Width | Description |
|------|-----|-------|-------------|
| `clk` | in | 1 | System clock |
| `rst_n` | in | 1 | Active-low reset |
| `wr_en` | in | 1 | Push a pixel |
| `din` | in | 24 | Pixel to push |
| `full` | out | 1 | FIFO is full — do not write |
| `rd_en` | in | 1 | Pop a pixel |
| `dout` | out | 24 | Pixel being read (combinational) |
| `empty` | out | 1 | FIFO is empty — do not read |

**Internal state:**

```
wr_ptr  [3:0]  — points to next empty slot
rd_ptr  [3:0]  — points to oldest unread slot
count   [4:0]  — how many entries are currently stored (0 to 16)
```

**Three operating scenarios (in priority order):**

| Scenario | Condition | Result |
|----------|-----------|--------|
| Simultaneous read & write | `wr_en && !full && rd_en && !empty` | Both pointers advance; `count` unchanged |
| Write only | `wr_en && !full` | `wr_ptr++`, `count++` |
| Read only | `rd_en && !empty` | `rd_ptr++`, `count--` |

**Status flags are purely combinational:**
- `empty = (count == 0)` 
- `full  = (count == 16)`

---

### 4.3 `freq_divider.sv` — The Clock Tick Generator

**File:** `sources_1/new/freq_divider.sv`

**Purpose:** Divides the 100 MHz system clock by 4 to produce a **single-cycle enable pulse every 4 clocks** — effectively giving the VGA controller a 25 MHz pixel rate without generating an actual new clock domain.

**How it works:**

```
Count:     0  1  2  3  0  1  2  3  0 ...
vga_enable: 0  0  0  1  0  0  0  1  0 ...
            ↑ single-cycle pulse!
```

A 2-bit counter `count` increments every clock. When it reaches `3`, `vga_enable` pulses high for exactly one cycle. Because it's a combinational `assign`, there's no extra register delay.

**Why a pulse and not a divided clock?**  
Using a single-cycle enable (a "clock enable") keeps everything in one clock domain. This avoids metastability problems and is standard RTL practice.

---

### 4.4 `sram_controller.sv` — The Traffic Cop

**File:** `sources_1/new/sram_controller.sv`

**Purpose:** The brain of the write path. It manages the SRAM's read/write pointers, enforces backpressure toward the producer, and pushes data from SRAM into the FIFO.

**Ports:**

| Group | Port | Dir | Description |
|-------|------|-----|-------------|
| Producer | `prod_wr_en` | in | Producer wants to write |
| Producer | `prod_din` | in | Pixel data from producer |
| Producer | `prod_ready` | out | 1 = system can accept a pixel |
| SRAM | `sram_we`, `sram_waddr`, `sram_din` | out | Control the SRAM write port |
| SRAM | `sram_raddr`, `sram_dout` | out/in | Control the SRAM read port |
| FIFO | `fifo_full` | in | FIFO is full — stop pushing |
| FIFO | `fifo_wr_en`, `fifo_din` | out | Push a pixel into FIFO |

**Key combinational logic:**

```systemverilog
assign prod_ready = (count != 5'd16);   // Ready unless SRAM is full
assign do_write   = prod_wr_en && prod_ready;   // Only write when both sides agree
assign do_read    = (count != 5'd0) && (!fifo_full); // Only read if data exists & FIFO has room
```

**Three scenarios (identical pattern to FIFO):**

| Scenario | What happens |
|----------|-------------|
| Simultaneous write + read | `wr_ptr++`, `rd_ptr++`, `count` unchanged |
| Write only | `wr_ptr++`, `count++` |
| Read only | `rd_ptr++`, `count--` |

**Backpressure:** If `count == 16` (SRAM is completely full), `prod_ready` goes low, telling the producer to **stall**. The testbench checks this before every write.

---

### 4.5 `vga_controller.sv` — The Pixel Consumer

**File:** `sources_1/new/vga_controller.sv`

**Purpose:** Reads 24-bit pixels from the FIFO (gated by the 25 MHz `vga_enable` pulse) and splits each pixel into three 8-bit colour channels: **Red, Green, Blue**.

**How it works:**

```systemverilog
// Only consume a pixel when both conditions are true:
assign fifo_rd_en = vga_enable && (!fifo_empty);
```

On the very next rising clock edge after `fifo_rd_en` is asserted:
- The 24-bit FIFO output is **sliced**: bits [23:16] → Red, [15:8] → Green, [7:0] → Blue.
- `display_valid` pulses high for **one clock cycle** to tell the display model "this RGB data is valid right now".
- On any cycle where `fifo_rd_en` is low, `display_valid` is dropped to 0 (prevents phantom pixels).

**Pixel format:**
```
fifo_dout[23:16] = Red   (8-bit intensity, 0x00–0xFF)
fifo_dout[15:8]  = Green
fifo_dout[7:0]   = Blue
```

---

### 4.6 `display_model.sv` — The Virtual Monitor

**File:** `sources_1/new/display_model.v`

**Purpose:** Simulates a real LCD/VGA monitor. It captures incoming pixels (one per `display_valid` pulse), reconstructs the 24-bit RGB value, stores them in internal `display_memory`, and raises `frame_done` once all 16 pixels are received.

**Internal state:**

```
display_memory [0:15]  — 16-entry × 24-bit screen array
pixel_index    [3:0]   — current write position in screen memory
pixel_count    [4:0]   — total pixels received (0 to 16)
```

**Frame done flag:**
```systemverilog
assign frame_done = (pixel_count == 5'd16);
```

Once `frame_done` is high, the module **stops accepting new pixels** — the `!frame_done` guard in the `always_ff` ensures it never writes past index 15.

**In a real system** this module would be replaced by actual VGA sync signal generation driving a physical monitor. Here it acts as an observable endpoint for verification.

---

### 4.7 `top_display_subsystem.sv` — The Master Wrapper

**File:** `sources_1/new/top_display_subsystem.sv`

**Purpose:** Ties all 6 sub-modules together with internal wires. This is the **top-level** module — the only one the testbench instantiates.

**What it does structurally:**
- Declares all internal interconnect wires (SRAM bus, FIFO bus, timing signals, colour channels).
- Instantiates all 6 modules (`u_sram`, `u_fifo`, `u_divider`, `u_sram_ctrl`, `u_vga_ctrl`, `u_display`) and connects them.
- Exposes only the minimal external interface to the testbench: `prod_wr_en`, `prod_din`, `prod_ready`, `frame_done`.

**Port summary (external-facing only):**

| Port | Dir | Description |
|------|-----|-------------|
| `clk` | in | 100 MHz system clock |
| `rst_n` | in | Active-low async reset |
| `prod_wr_en` | in | Producer write request |
| `prod_din[23:0]` | in | RGB pixel from producer |
| `prod_ready` | out | System ready to accept pixel |
| `frame_done` | out | All 16 pixels painted |

---

## 5. Testbench — How It Verifies Everything

**File:** `sim_1/new/tb_top_display_subsystem.sv`

The testbench has **4 distinct phases:**

### Phase 1 — Initialization & Reset
- All signals driven to 0.
- `rst_n` held low for 20 ns (2 full clock cycles at 100 MHz), then released.
- This propagates through all `always_ff` blocks and clears every pointer and counter.

### Phase 2 — Producer Phase (Write 16 pixels)
```systemverilog
for (int i = 0; i < 16; i++) begin
    while (prod_ready == 0) @(posedge clk);  // backpressure wait
    prod_wr_en <= 1;
    prod_din   <= 24'hC00000 + i;            // unique pixel per iteration
    @(posedge clk);
end
```
Pixels written: `0xC00000`, `0xC00001`, ..., `0xC0000F` (a reddish colour, incrementing).  
The `while (prod_ready == 0)` loop exercises the **backpressure mechanism**.

### Phase 3 — Consumer Phase (Wait for frame_done)
```systemverilog
while (frame_done == 0) @(posedge clk);
```
This stalls the testbench until the VGA controller has consumed all pixels and the display model has stored all 16. Because the VGA runs at 25 MHz (1/4 of system clock), this takes roughly **16 × 4 = 64 clock cycles** after the FIFO has been filled.

### Phase 4 — Verification (Hierarchical memory inspection)
```systemverilog
uut.u_display.display_memory[i]
```
Using **hierarchical path access**, the testbench directly reads into `display_model`'s internal memory and compares each stored pixel to the expected value. Any mismatch triggers a `$error`.

---

## 6. Key Design Concepts Used

| Concept | Where Used |
|---------|-----------|
| **Synchronous FIFO** | `sync_fifo.sv` — producer/consumer rate decoupling |
| **Frame buffer (SRAM)** | `sram.sv` — pixel storage before streaming |
| **Backpressure / Handshaking** | `sram_controller` ↔ producer via `prod_ready` |
| **Clock Enable (÷4)** | `freq_divider.sv` — safe single-domain rate control |
| **Hierarchical verification** | Testbench reads `uut.u_display.display_memory` directly |
| **Active-low async reset** | All sequential modules use `negedge rst_n` |
| **Combinational read port** | `sram.sv` — zero-latency reads for the controller |
| **`always_ff` / `assign` separation** | Clean RTL coding style throughout |

---

## 7. Signal Glossary

| Signal | Module | Meaning |
|--------|--------|---------|
| `clk` | all | 100 MHz master clock |
| `rst_n` | all | Active-low async reset |
| `prod_wr_en` | top / sram_ctrl | Producer requests a pixel write |
| `prod_din[23:0]` | top / sram_ctrl | 24-bit RGB pixel from producer |
| `prod_ready` | top / sram_ctrl | System can accept a pixel (SRAM not full) |
| `sram_we` | sram_ctrl → sram | SRAM write enable |
| `sram_waddr[3:0]` | sram_ctrl → sram | SRAM write address |
| `sram_din[23:0]` | sram_ctrl → sram | Pixel being written |
| `sram_raddr[3:0]` | sram_ctrl → sram | SRAM read address |
| `sram_dout[23:0]` | sram → sram_ctrl | Pixel read from SRAM |
| `fifo_wr_en` | sram_ctrl → sync_fifo | Push pixel into FIFO |
| `fifo_din[23:0]` | sram_ctrl → sync_fifo | Pixel data pushed |
| `fifo_full` | sync_fifo → sram_ctrl | FIFO is full |
| `fifo_rd_en` | vga_ctrl → sync_fifo | Pop pixel from FIFO |
| `fifo_dout[23:0]` | sync_fifo → vga_ctrl | Pixel data popped |
| `fifo_empty` | sync_fifo → vga_ctrl | FIFO is empty |
| `vga_enable` | freq_divider → vga_ctrl | 25 MHz single-cycle enable pulse |
| `red[7:0]` | vga_ctrl → display | Red channel |
| `green[7:0]` | vga_ctrl → display | Green channel |
| `blue[7:0]` | vga_ctrl → display | Blue channel |
| `display_valid` | vga_ctrl → display | RGB data is valid this cycle |
| `frame_done` | display → top | All 16 pixels received |

---

*End of Project Explanation*
