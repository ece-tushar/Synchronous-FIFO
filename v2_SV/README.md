# Synchronous FIFO v2: Class-Based SystemVerilog Testbench

A self-checking, constrained-random, class-based testbench for a parameterized
synchronous FIFO (phase-bit pointers, registered read data).

## Files

```
src/sync_fifo.sv   Interface (fifo_if) and FIFO design (Datapath, RAM, pointer counters, output register)
tb/sv_tb.sv        Class-based environment (fifo_pkg), test (fifo_test) and top module (tb_top)
```

## Testbench architecture

- **Interface** (`fifo_if`): clocking blocks (`cb` for driving, `mon_cb` for
  sampling) and modports (`tb`, `mon`).
- **Generator**: creates read or write transactions; the read/write mix is set
  with a weighted `dist` constraint, data is randomized.
- **Driver**: pulls transactions from a mailbox and drives the DUT through the
  `cb` clocking block.
- **Monitor**: samples every clock edge through `mon_cb` and attaches read data
  one cycle later, because the output register delays it.
- **Scoreboard**: queue-based reference model. Checks FULL/EMPTY flags every
  cycle and read data on every accepted read, including simultaneous
  read/write at full. Prints pass/fail counters and a final PASS/FAIL.
- **Environment**: connects the components with mailboxes and runs them.
- **Test** (`fifo_test`): runs two back-to-back tests (70% and 20% writes,
  100 transactions each) with a reset in between so the reference model starts
  from an empty FIFO.
- **Top** (`tb_top`): clock generation, DUT instantiation, VCD dump.

## Run

Compile in this order: `src/sync_fifo.sv`, then `tb/sv_tb.sv` (the interface
lives in the first file and the testbench uses it). Top module: `tb_top`.

## Sample output

Questa 2025.2 (EDA Playground), 0 errors:

```
# EF     pass=101 fail=0
# FF     pass=101 fail=0
# data   pass=31 fail=0
# RESULT: PASS
# EF     pass=101 fail=0
# FF     pass=101 fail=0
# data   pass=26 fail=0
# RESULT: PASS
```

The first block is the 70%-write test and the second is the 20%-write test.
Data checks are fewer than flag checks because reads on an empty FIFO are not
checked.


