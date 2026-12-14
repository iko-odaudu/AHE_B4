## Pmod ESP32 plugged into Pmod port JA (top row is its UART)
## ESP32 pin 2 = its RX, pin 3 = its TX, so our TX goes to pin 2 and our RX to pin 3
set_property -dict { PACKAGE_PIN D18 IOSTANDARD LVCMOS33 } [get_ports { esp32_uart_txd }]; # JA2 -> ESP32 RX
set_property -dict { PACKAGE_PIN E18 IOSTANDARD LVCMOS33 } [get_ports { esp32_uart_rxd }]; # JA3 <- ESP32 TX