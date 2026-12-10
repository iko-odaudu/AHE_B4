-- tb_display_ip_top.vhd
-- Self-checking testbench for the WHOLE display IP (display_ip_top), Group B4.
-- It talks to the IP like the MicroBlaze would: over AXI4-Lite, with two procedures
--   axi_write(addr, data, strb)   and   axi_read(addr, data)
-- Checks (register map from display_ip_top.vhd / Register_Map_v1):
--   1. VERSION  (0x08) reads 0xB4C00001
--   2. VERSION is read-only: writing it changes nothing
--   3. CTRL     (0x00) reads 0x00000002 after reset (test pattern on)
--   4. STATUS   (0x04) bits 31:16 = FRAME_COUNT goes up by exactly 1 per frame
--   5. Frame buffer (0x20000): a word write reads back the same
--   6. Frame buffer byte write (wstrb = "0001"): only byte 0 changes
--   7. SCROLL_Y (0x0C): write 37, read back 37
-- Every AXI transfer also checks the response is OKAY ("00").
-- Written with AI help (declared in the report).
--
-- Run (Questa): from the sim folder:  do run_tb_display_ip_top.do
-- Simulated time: about 17 ms. Look for "RESULT: PASS" at the end.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_display_ip_top is
end entity;

architecture sim of tb_display_ip_top is
  constant AXI_PERIOD : time := 10 ns;              -- 100 MHz AXI clock
  constant PIX_PERIOD : time := 40 ns;              -- 25 MHz pixel clock
  constant FRAME_TIME : time := 800 * 525 * PIX_PERIOD;  -- one frame = 420000 pixel clocks = 16.8 ms

  -- register addresses (byte addresses inside the IP's 256 KB window)
  constant A_CTRL     : std_logic_vector(17 downto 0) := "00" & x"0000";
  constant A_STATUS   : std_logic_vector(17 downto 0) := "00" & x"0004";
  constant A_VERSION  : std_logic_vector(17 downto 0) := "00" & x"0008";
  constant A_SCROLL_Y : std_logic_vector(17 downto 0) := "00" & x"000C";
  constant A_FB       : std_logic_vector(17 downto 0) := "10" & x"0000";  -- 0x20000

  signal aclk      : std_logic := '0';
  signal pixel_clk : std_logic := '0';
  signal aresetn   : std_logic := '0';
  signal done      : boolean := false;

  -- AXI4-Lite bus
  signal awaddr  : std_logic_vector(17 downto 0) := (others => '0');
  signal awvalid : std_logic := '0';
  signal awready : std_logic;
  signal wdata   : std_logic_vector(31 downto 0) := (others => '0');
  signal wstrb   : std_logic_vector(3 downto 0) := "1111";
  signal wvalid  : std_logic := '0';
  signal wready  : std_logic;
  signal bresp   : std_logic_vector(1 downto 0);
  signal bvalid  : std_logic;
  signal bready  : std_logic := '1';                -- always ready for the write answer
  signal araddr  : std_logic_vector(17 downto 0) := (others => '0');
  signal arvalid : std_logic := '0';
  signal arready : std_logic;
  signal rdata   : std_logic_vector(31 downto 0);
  signal rresp   : std_logic_vector(1 downto 0);
  signal rvalid  : std_logic;
  signal rready  : std_logic := '1';                -- always ready for the read data

  -- VGA outputs (not checked here, see tb_display_ip_frame_dump)
  signal vga_hs, vga_vs, irq : std_logic;
  signal vga_r, vga_g, vga_b : std_logic_vector(3 downto 0);
begin
  aclk      <= not aclk      after AXI_PERIOD/2 when not done;
  pixel_clk <= not pixel_clk after PIX_PERIOD/2 when not done;

  dut : entity work.display_ip_top
    port map (
      pixel_clk => pixel_clk,
      vga_hs => vga_hs, vga_vs => vga_vs,
      vga_r => vga_r, vga_g => vga_g, vga_b => vga_b,
      irq_vblank => irq,
      s_axi_aclk => aclk, s_axi_aresetn => aresetn,
      s_axi_awaddr => awaddr, s_axi_awprot => "000",
      s_axi_awvalid => awvalid, s_axi_awready => awready,
      s_axi_wdata => wdata, s_axi_wstrb => wstrb,
      s_axi_wvalid => wvalid, s_axi_wready => wready,
      s_axi_bresp => bresp, s_axi_bvalid => bvalid, s_axi_bready => bready,
      s_axi_araddr => araddr, s_axi_arprot => "000",
      s_axi_arvalid => arvalid, s_axi_arready => arready,
      s_axi_rdata => rdata, s_axi_rresp => rresp,
      s_axi_rvalid => rvalid, s_axi_rready => rready
    );

  stim : process
    variable errors : natural := 0;
    variable d      : std_logic_vector(31 downto 0);
    variable fc1, fc2 : unsigned(15 downto 0);

    -- AXI write: address and data together (our IP only accepts both at once)
    procedure axi_write(addr : std_logic_vector(17 downto 0);
                        data : std_logic_vector(31 downto 0);
                        strb : std_logic_vector(3 downto 0) := "1111") is
      variable n : natural := 0;
    begin
      awaddr <= addr; wdata <= data; wstrb <= strb;
      awvalid <= '1'; wvalid <= '1';
      -- wait for the clock edge where the IP says "ready" on both
      loop
        wait until rising_edge(aclk);
        exit when awready = '1' and wready = '1';
        n := n + 1;
        assert n < 100 report "axi_write: no awready/wready (timeout)" severity failure;
      end loop;
      awvalid <= '0'; wvalid <= '0';
      -- wait for the write answer (bready is always '1')
      while bvalid /= '1' loop
        wait until rising_edge(aclk);
      end loop;
      if bresp /= "00" then
        report "axi_write: BRESP not OKAY" severity error; errors := errors + 1;
      end if;
    end procedure;

    -- AXI read: send address, then wait for the data
    procedure axi_read(addr : std_logic_vector(17 downto 0);
                       variable data : out std_logic_vector(31 downto 0)) is
      variable n : natural := 0;
    begin
      araddr <= addr; arvalid <= '1';
      loop
        wait until rising_edge(aclk);
        exit when arready = '1';
        n := n + 1;
        assert n < 100 report "axi_read: no arready (timeout)" severity failure;
      end loop;
      arvalid <= '0';
      -- wait for the data (rready is always '1')
      loop
        wait until rising_edge(aclk);
        exit when rvalid = '1';
      end loop;
      data := rdata;
      if rresp /= "00" then
        report "axi_read: RRESP not OKAY" severity error; errors := errors + 1;
      end if;
    end procedure;

    -- compare and report
    procedure check(name : string; got, expected : std_logic_vector(31 downto 0)) is
    begin
      if got = expected then
        report "OK   " & name & " = 0x" & to_hstring(got);
      else
        report "FAIL " & name & ": got 0x" & to_hstring(got) &
               ", expected 0x" & to_hstring(expected) severity error;
        errors := errors + 1;
      end if;
    end procedure;

  begin
    -- reset: 10 AXI clocks low (the pixel side gets it through its synchroniser)
    aresetn <= '0';
    for i in 1 to 10 loop wait until rising_edge(aclk); end loop;
    aresetn <= '1';
    for i in 1 to 10 loop wait until rising_edge(aclk); end loop;

    -- 1. VERSION
    axi_read(A_VERSION, d);
    check("VERSION", d, x"B4C00001");

    -- 2. VERSION is read-only
    axi_write(A_VERSION, x"12345678");
    axi_read(A_VERSION, d);
    check("VERSION after write (read-only)", d, x"B4C00001");

    -- 3. CTRL after reset
    axi_read(A_CTRL, d);
    check("CTRL after reset", d, x"00000002");

    -- 4. FRAME_COUNT goes up by exactly 1 in one frame time
    --    (wait exactly 16.8 ms = one frame, so it is always +1, never +2)
    axi_read(A_STATUS, d);
    fc1 := unsigned(d(31 downto 16));
    wait for FRAME_TIME;
    axi_read(A_STATUS, d);
    fc2 := unsigned(d(31 downto 16));
    report "FRAME_COUNT before = " & integer'image(to_integer(fc1)) &
           ", after one frame = " & integer'image(to_integer(fc2));
    if fc2 = fc1 + 1 then
      report "OK   FRAME_COUNT went up by 1";
    else
      report "FAIL FRAME_COUNT did not go up by exactly 1" severity error;
      errors := errors + 1;
    end if;

    -- 5. frame buffer: full word write + read back
    axi_write(A_FB, x"11223344");
    axi_read(A_FB, d);
    check("FB word 0 after word write", d, x"11223344");
    -- a second address, so we know the address really matters
    axi_write(std_logic_vector(unsigned(A_FB) + 4*100), x"CAFEF00D");
    axi_read(std_logic_vector(unsigned(A_FB) + 4*100), d);
    check("FB word 100", d, x"CAFEF00D");
    axi_read(A_FB, d);
    check("FB word 0 still the same", d, x"11223344");

    -- 6. byte write: only byte 0 (bits 7:0) may change
    axi_write(A_FB, x"AABBCCDD", "0001");
    axi_read(A_FB, d);
    check("FB word 0 after byte write (wstrb=0001)", d, x"112233DD");

    -- 7. SCROLL_Y
    axi_write(A_SCROLL_Y, std_logic_vector(to_unsigned(37, 32)));
    axi_read(A_SCROLL_Y, d);
    check("SCROLL_Y", d, std_logic_vector(to_unsigned(37, 32)));

    -- summary
    report "errors: " & integer'image(errors);
    if errors = 0 then
      report "RESULT: PASS, 0 errors";
    else
      report "RESULT: FAIL, " & integer'image(errors) & " errors" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
