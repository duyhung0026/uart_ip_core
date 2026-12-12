# AMBA APB UART IP Core (Verilog)

> **Project Status: Datapath & 16-Word FIFOs Verified (21/21 PASS).**

> **Full APB top-level (`apb_uart_top`) integration & final bus verification in progress.**

`This design is provided for educational and reference purposes only. It may contain design errors, functional limitations, or deviations from the intended specifications, and top-level APB verification is still ongoing.`

This project implements a full-duplex **UART IP Core** with an **AMBA APB Slave interface** and **16-word TX/RX FIFOs** using Verilog HDL, following the **Lattice UART IP User Guide** (`FPGA-IPUG-02105`, v1.5, IP v1.4.0) as a design reference.

The main objective is to understand and implement modular RTL design concepts, including multi-state FSMs, 16x oversampling, First-Word Fall-Through (FWFT) synchronous FIFOs, per-character error tracking, priority interrupt control, and AMBA APB bus integration.

---

## Hierarchical Architecture

```text
apb_uart_top
├── apb_slave           # 0-wait-state AMBA APB slave bus interface
├── uart_reg_file       # 16550/Lattice register map, FCR, timeout & priority interrupts
└── uart_top            # Complete UART serial datapath (TX + RX + Baud Gen)
    ├── baud_gen        # 16-bit programmable divisor & 16x oversampling tick generator
    ├── uart_tx         # UART transmitter FSM + 16x8-bit XMIT FIFO (sync_fifo)
    └── rx_top          # UART receiver subsystem
        ├── uart_rx     # 2-FF synchronizer, false-start filter & 16x oversampling FSM
        └── rx_buf      # 16x11-bit RCVR FIFO (sync_fifo) & per-character error logic
