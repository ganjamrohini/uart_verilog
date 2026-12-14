# UART (8N1) transmitter and receiver in Verilog

- uart_tx.v: transmitter FSM (start bit, 8 data bits LSB first, stop bit)
- uart_rx.v: receiver with 2-flop synchroniser, mid-bit sampling,
  glitch rejection, framing-error flag and recovery after a line break
- tb_uart_tx.sv: transmitter test with an independent decoder
- tb_uart_loopback.sv: self-checking loopback, framing error, glitch
  and break tests

Simulated in Vivado 2025.2 (xsim). Run: set tb_uart_loopback as top,
then run all. Expected: 12 PASS lines.

Break tests (see screenshots): baud mismatch, sampling at the bit edge
and removing the recovery state each cause a specific failure.
