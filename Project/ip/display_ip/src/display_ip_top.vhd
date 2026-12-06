-- display_ip_top.vhd
-- Group B4, Retro Game Console. Owner: Iko.
-- Status: PORTS ONLY (v1).
--
-- Top level of our own display IP, packaged as a custom AXI4-Lite IP
-- (same flow as the custom IP lab). Contains:
--   - AXI4-Lite slave: registers and memory windows (see Register_Map_v1.md)
--   - framebuffer_ram (dual-port block RAM)
--   - vga_timing
--   - pixel pipeline: 2x2 scaling, SCROLL_Y, test pattern, later sprites
--   - RGB332 to 4-bit-per-colour output
-- Port names follow the Xilinx AXI naming, so Vivado detects the interface.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display_ip_top is
  generic (
    C_S_AXI_DATA_WIDTH : integer := 32;
    C_S_AXI_ADDR_WIDTH : integer := 18      -- 256 KB window
  );
  port (
    -- Pixel clock from the Clocking Wizard
    pixel_clk     : in  std_logic;          -- 25 MHz

    -- VGA connector (Nexys A7)
    vga_hs        : out std_logic;
    vga_vs        : out std_logic;
    vga_r         : out std_logic_vector(3 downto 0);
    vga_g         : out std_logic_vector(3 downto 0);
    vga_b         : out std_logic_vector(3 downto 0);

    -- Optional interrupt, one pulse at the start of vblank (team to decide)
    irq_vblank    : out std_logic;

    -- AXI4-Lite slave (100 MHz)
    s_axi_aclk    : in  std_logic;
    s_axi_aresetn : in  std_logic;
    s_axi_awaddr  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
    s_axi_awprot  : in  std_logic_vector(2 downto 0);
    s_axi_awvalid : in  std_logic;
    s_axi_awready : out std_logic;
    s_axi_wdata   : in  std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
    s_axi_wstrb   : in  std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
    s_axi_wvalid  : in  std_logic;
    s_axi_wready  : out std_logic;
    s_axi_bresp   : out std_logic_vector(1 downto 0);
    s_axi_bvalid  : out std_logic;
    s_axi_bready  : in  std_logic;
    s_axi_araddr  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
    s_axi_arprot  : in  std_logic_vector(2 downto 0);
    s_axi_arvalid : in  std_logic;
    s_axi_arready : out std_logic;
    s_axi_rdata   : out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
    s_axi_rresp   : out std_logic_vector(1 downto 0);
    s_axi_rvalid  : out std_logic;
    s_axi_rready  : in  std_logic
  );
end entity display_ip_top;

architecture rtl of display_ip_top is
begin
  -- TODO (Iko): AXI4-Lite slave (start from the custom IP lab template),
  -- register decode, frame buffer window, pixel pipeline, colour output.
  -- CTRL and SCROLL_Y cross from 100 MHz to 25 MHz: register them twice
  -- in the pixel domain (they change rarely, so a 2-flop sync is enough).
  -- STATUS fields come from the pixel domain the same way in reverse.
end architecture rtl;
