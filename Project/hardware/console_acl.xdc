## console_acl.xdc
## Onboard accelerometer (ADXL362) on the AXI Quad SPI (acl_spi).
## Pins from the Digilent Nexys-A7-100T master XDC.
## Clock, reset, UART, buttons, switches and LEDs come from the board files.

## SPI master: io0 = MOSI (FPGA to sensor), io1 = MISO (sensor to FPGA)
set_property -dict { PACKAGE_PIN F14 IOSTANDARD LVCMOS33 } [get_ports { acl_spi_io0_io }];    # ACL_MOSI
set_property -dict { PACKAGE_PIN E15 IOSTANDARD LVCMOS33 } [get_ports { acl_spi_io1_io }];    # ACL_MISO
set_property -dict { PACKAGE_PIN F15 IOSTANDARD LVCMOS33 } [get_ports { acl_spi_sck_io }];    # ACL_SCLK
set_property -dict { PACKAGE_PIN D15 IOSTANDARD LVCMOS33 } [get_ports { acl_spi_ss_io[0] }];  # ACL_CSN
