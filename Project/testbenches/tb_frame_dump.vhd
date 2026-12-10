-- tb_frame_dump.vhd
-- Saves ONE simulated VGA frame as a picture (frame.ppm) for the report.
-- vga_timing gives the pixel position; a test pattern (below) gives the colour.
-- Only pixels where active='1' are written, so if the picture is exactly
-- 640x480 with clean edges, the active window of vga_timing is correct.
-- Later, swap the test pattern for the framebuffer_ram read data to dump a real game frame.
-- Written with AI help (declared in the report).
--
-- Run (Questa): do run_tb_frame_dump.do   -> creates frame.ppm in the sim folder
-- Simulated time: about 34 ms.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_frame_dump is
end entity;

architecture sim of tb_frame_dump is
  constant CLK_PERIOD : time := 40 ns;   -- 25 MHz
  signal clk, rst : std_logic := '0';
  signal hc, vc   : unsigned(9 downto 0);
  signal hs, vs, act, vb, fs : std_logic;
  signal done     : boolean := false;
  -- 4 bits per colour, like the Nexys A7 VGA port
  signal r, g, b  : unsigned(3 downto 0);
begin
  clk <= not clk after CLK_PERIOD/2 when not done;

  dut : entity work.vga_timing
    port map (clk, rst, hc, vc, hs, vs, act, vb, fs);

  -- Test pattern: white border, 8 colour bars on top, grey ramp in the middle,
  -- red/blue checkerboard at the bottom.
  pattern : process (hc, vc)
    variable h, v, bar : natural;
  begin
    h := to_integer(hc); v := to_integer(vc);
    r <= x"0"; g <= x"0"; b <= x"0";
    if h > 639 or v > 479 then
      null;                                            -- blanking: stay black
    elsif h = 0 or h = 639 or v = 0 or v = 479 then
      r <= x"F"; g <= x"F"; b <= x"F";                 -- 1-pixel border
    elsif v < 240 then
      bar := h / 80;                                   -- 8 bars of 80 px
      if bar = 0 or bar = 1 or bar = 2 or bar = 3 then g <= x"F"; end if;
      if bar = 0 or bar = 1 or bar = 4 or bar = 5 then r <= x"F"; end if;
      if bar = 0 or bar = 2 or bar = 4 or bar = 6 then b <= x"F"; end if;
    elsif v < 360 then
      r <= to_unsigned(h / 40, 4);                     -- 16 grey steps
      g <= to_unsigned(h / 40, 4);
      b <= to_unsigned(h / 40, 4);
    else
      if ((h / 32) + (v / 32)) mod 2 = 0 then r <= x"F"; else b <= x"F"; end if;
    end if;
  end process;

  dump : process
    file     f      : text;
    variable l      : line;
    variable n_pix  : natural := 0;
    variable status : file_open_status;
  begin
    rst <= '1';
    wait until rising_edge(clk); wait until rising_edge(clk);
    rst <= '0';

    -- wait for the start of a frame
    loop
      wait until rising_edge(clk); wait for 1 ns;
      exit when fs = '1';
    end loop;

    file_open(status, f, "frame.ppm", write_mode);
    assert status = open_ok report "could not create frame.ppm" severity failure;
    -- PPM header: plain-text RGB, 640 x 480, max value 255
    write(l, string'("P3")); writeline(f, l);
    write(l, string'("# one frame from tb_frame_dump (Group B4)")); writeline(f, l);
    write(l, string'("640 480")); writeline(f, l);
    write(l, string'("255")); writeline(f, l);

    -- one whole frame, starting at the frame_start sample
    for i in 0 to 800*525 - 1 loop
      if i > 0 then
        wait until rising_edge(clk); wait for 1 ns;
      end if;
      if act = '1' then
        -- scale 4-bit colour (0..15) to 8-bit (0..255)
        write(l, to_integer(r) * 17); write(l, ' ');
        write(l, to_integer(g) * 17); write(l, ' ');
        write(l, to_integer(b) * 17);
        writeline(f, l);
        n_pix := n_pix + 1;
      end if;
    end loop;
    file_close(f);

    report "pixels written: " & integer'image(n_pix) & " (expect 307200)";
    if n_pix = 640*480 then
      report "RESULT: PASS, frame.ppm written";
    else
      report "RESULT: FAIL, wrong number of active pixels" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
