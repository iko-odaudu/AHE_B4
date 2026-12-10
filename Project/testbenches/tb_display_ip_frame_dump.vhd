-- tb_display_ip_frame_dump.vhd
-- Saves two frames from the REAL display IP (display_ip_top) as pictures:
--   ip_frame1_bars.ppm : right after reset (CTRL = 0x2): 10 colour bars of 64 px + white border
--   ip_frame2_fb.ppm   : after filling the frame buffer over AXI (top half red, bottom half blue)
--                        and writing CTRL = 0x1 (DISPLAY_EN on, test pattern off)
-- The colours come from the IP outputs vga_r, vga_g, vga_b (4 bits each).
-- The outputs are 2 pixel clocks behind vga_timing's "active" signal (RAM read + output register),
-- so we read the internal "active" with a VHDL-2008 external name, delay it by 2 clocks
-- here, and only save a pixel when the delayed copy is '1'. That gives exactly 640 x 480 = 307200 pixels.
-- Every pixel is also compared with the colour it should have, so the test is self-checking.
-- Written with AI help (declared in the report).
--
-- Run (Questa): from the sim folder:  do run_tb_display_ip_frame_dump.do
-- Simulated time: about 67 ms (the run takes a few minutes in Questa). Look for "RESULT: PASS" at the end.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_display_ip_frame_dump is
end entity;

architecture sim of tb_display_ip_frame_dump is
  constant AXI_PERIOD : time := 10 ns;              -- 100 MHz
  constant PIX_PERIOD : time := 40 ns;              -- 25 MHz
  constant FRAME_CLKS : natural := 800 * 525;       -- 420000 pixel clocks per frame
  constant FB_WORDS   : natural := 19200;           -- 320 x 240 pixels / 4 pixels per word

  constant A_CTRL : std_logic_vector(17 downto 0) := "00" & x"0000";
  constant A_FB   : std_logic_vector(17 downto 0) := "10" & x"0000";  -- 0x20000

  signal aclk, pixel_clk : std_logic := '0';
  signal aresetn : std_logic := '0';
  signal done    : boolean := false;

  signal awaddr  : std_logic_vector(17 downto 0) := (others => '0');
  signal awvalid : std_logic := '0';
  signal awready : std_logic;
  signal wdata   : std_logic_vector(31 downto 0) := (others => '0');
  signal wstrb   : std_logic_vector(3 downto 0) := "1111";
  signal wvalid  : std_logic := '0';
  signal wready  : std_logic;
  signal bresp   : std_logic_vector(1 downto 0);
  signal bvalid  : std_logic;
  signal bready  : std_logic := '1';
  signal araddr  : std_logic_vector(17 downto 0) := (others => '0');
  signal arvalid : std_logic := '0';
  signal arready : std_logic;
  signal rdata   : std_logic_vector(31 downto 0);
  signal rresp   : std_logic_vector(1 downto 0);
  signal rvalid  : std_logic;
  signal rready  : std_logic := '1';

  signal vga_hs, vga_vs, irq : std_logic;
  signal vga_r, vga_g, vga_b : std_logic_vector(3 downto 0);

  signal act_d1, act_d2 : std_logic := '0';         -- "active" delayed 1 and 2 pixel clocks

  -- RGB332 byte -> the 4-bit outputs the IP makes from it (same formula as stage2)
  function r4(p : std_logic_vector(7 downto 0)) return std_logic_vector is
  begin return p(7 downto 5) & p(7); end function;
  function g4(p : std_logic_vector(7 downto 0)) return std_logic_vector is
  begin return p(4 downto 2) & p(4); end function;
  function b4(p : std_logic_vector(7 downto 0)) return std_logic_vector is
  begin return p(1 downto 0) & p(1 downto 0); end function;

  -- expected colour of screen pixel (x, y) for picture 1: border + 10 bars of 64 px
  function bars_pixel(x, y : natural) return std_logic_vector is
    type bar_t is array (0 to 9) of std_logic_vector(7 downto 0);
    constant BARS : bar_t := (x"FF", x"FC", x"1F", x"1C", x"E3", x"E0", x"03", x"92", x"F0", x"00");
  begin
    if x = 0 or x = 639 or y = 0 or y = 479 then return x"FF"; end if;
    return BARS(x / 64);
  end function;

  -- expected colour for picture 2: top half red, bottom half blue
  function fb_pixel(x, y : natural) return std_logic_vector is
  begin
    if y < 240 then return x"E0"; else return x"03"; end if;
  end function;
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

  -- delay "active" by 2 pixel clocks, the same 2 stages the IP has (stage1, stage2)
  delay_active : process(pixel_clk)
    -- internal signal of the IP, read with a VHDL-2008 external name.
    -- It is declared inside the process (not at the top of the architecture) because an
    -- external name may only point to something that is already built ("elaborated"),
    -- and the dut is built before the processes below it.
    alias act_int is << signal .tb_display_ip_frame_dump.dut.active : std_logic >>;
  begin
    if rising_edge(pixel_clk) then
      act_d1 <= act_int;
      act_d2 <= act_d1;
    end if;
  end process;

  stim : process
    variable errors : natural := 0;
    -- frame_start of the IP's vga_timing (one-clock pulse at pixel 0, line 0)
    alias fs_int is << signal .tb_display_ip_frame_dump.dut.frame_start : std_logic >>;

    procedure axi_write(addr : std_logic_vector(17 downto 0);
                        data : std_logic_vector(31 downto 0);
                        strb : std_logic_vector(3 downto 0) := "1111") is
      variable n : natural := 0;
    begin
      awaddr <= addr; wdata <= data; wstrb <= strb;
      awvalid <= '1'; wvalid <= '1';
      loop
        wait until rising_edge(aclk);
        exit when awready = '1' and wready = '1';
        n := n + 1;
        assert n < 100 report "axi_write: no awready/wready (timeout)" severity failure;
      end loop;
      awvalid <= '0'; wvalid <= '0';
      while bvalid /= '1' loop
        wait until rising_edge(aclk);
      end loop;
    end procedure;

    -- save one frame of the IP outputs to a PPM file and compare with the expected picture
    -- pic = 1: colour bars, pic = 2: red/blue frame buffer
    procedure dump_frame(fname : string; pic : natural) is
      file     f      : text;
      variable l      : line;
      variable status : file_open_status;
      variable n_pix, n_bad, x, y : natural := 0;
      variable exp    : std_logic_vector(7 downto 0);
    begin
      -- start at the next frame_start (pixel 0, line 0)
      loop
        wait until rising_edge(pixel_clk); wait for 1 ns;
        exit when fs_int = '1';
      end loop;

      file_open(status, f, fname, write_mode);
      assert status = open_ok report "could not create " & fname severity failure;
      write(l, string'("P3")); writeline(f, l);
      write(l, string'("# ") & fname & string'(" from display_ip_top (Group B4)")); writeline(f, l);
      write(l, string'("640 480")); writeline(f, l);
      write(l, string'("255")); writeline(f, l);

      -- one frame plus the 2 clocks of delay. Pixel (0,0) is at clock 0, so its colour
      -- reaches the outputs at clock 2: ignore clocks 0 and 1 (they still belong to the
      -- frame before, or to the reset)
      for i in 0 to FRAME_CLKS + 1 loop
        if i > 0 then
          wait until rising_edge(pixel_clk); wait for 1 ns;
        end if;
        if i >= 2 and act_d2 = '1' then
          -- 4-bit colour (0..15) -> 8-bit (0..255)
          write(l, to_integer(unsigned(vga_r)) * 17); write(l, ' ');
          write(l, to_integer(unsigned(vga_g)) * 17); write(l, ' ');
          write(l, to_integer(unsigned(vga_b)) * 17);
          writeline(f, l);
          x := n_pix mod 640; y := (n_pix / 640) mod 480;
          if pic = 1 then exp := bars_pixel(x, y); else exp := fb_pixel(x, y); end if;
          if vga_r /= r4(exp) or vga_g /= g4(exp) or vga_b /= b4(exp) then
            if n_bad < 5 then
              report "wrong colour at x=" & integer'image(x) & " y=" & integer'image(y) &
                     ": got " & to_hstring(vga_r & vga_g & vga_b) &
                     ", expected " & to_hstring(r4(exp) & g4(exp) & b4(exp)) severity error;
            end if;
            n_bad := n_bad + 1;
          end if;
          n_pix := n_pix + 1;
        end if;
      end loop;
      file_close(f);

      report fname & ": pixels written " & integer'image(n_pix) & " (expect 307200), wrong colour " &
             integer'image(n_bad);
      if n_pix /= 640*480 then
        report fname & ": wrong number of pixels" severity error; errors := errors + 1;
      end if;
      if n_bad /= 0 then errors := errors + 1; end if;
    end procedure;

  begin
    -- reset: 10 AXI clocks low
    aresetn <= '0';
    for i in 1 to 10 loop wait until rising_edge(aclk); end loop;
    aresetn <= '1';

    -- picture 1: colour bars straight after reset (CTRL = 0x2)
    dump_frame("ip_frame1_bars.ppm", 1);

    -- fill the frame buffer: 19200 words, 4 pixels each
    -- words 0..9599 = rows 0..119 (top half) red, the rest blue
    report "filling the frame buffer (19200 AXI writes)...";
    for i in 0 to FB_WORDS - 1 loop
      if i < FB_WORDS / 2 then
        axi_write(std_logic_vector(unsigned(A_FB) + 4*i), x"E0E0E0E0");   -- red
      else
        axi_write(std_logic_vector(unsigned(A_FB) + 4*i), x"03030303");   -- blue
      end if;
    end loop;

    -- show the frame buffer instead of the test pattern
    axi_write(A_CTRL, x"00000001");
    -- CTRL needs a few pixel clocks to cross to the pixel side: wait one whole frame to be safe
    wait for FRAME_CLKS * PIX_PERIOD;

    -- picture 2: frame buffer contents
    dump_frame("ip_frame2_fb.ppm", 2);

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
