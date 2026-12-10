-- tb_vga_timing.vhd
-- Official self-checking testbench for vga_timing (Group B4, display IP).
-- Based on Habib's quick check (tb_vga_timing_check.vhd), extended with:
--   * a counter-step check (h/v counters must count 0..799 / 0..524 without jumps)
--   * a reset in the MIDDLE of a frame (line 200, pixel 300)
--   * checks that everything is at 0 and the syncs are idle during reset
--   * checks that after reset the timing restarts cleanly (frame_start spacing 420000)
-- Written with AI help (declared in the report).
--
-- How to run (Questa / ModelSim):
--   vlib work
--   vcom -2008 ../src/vga_timing.vhd tb_vga_timing.vhd
--   vsim -c tb_vga_timing -do "run -all; quit"
-- Simulated time: about 60 ms. Look for "RESULT: PASS" at the end.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_vga_timing is
end entity;

architecture sim of tb_vga_timing is
  -- 640x480 @ 60 Hz, 25 MHz pixel clock
  constant H_TOTAL      : natural := 800;
  constant V_TOTAL      : natural := 525;
  constant FRAME_CLKS   : natural := H_TOTAL * V_TOTAL;   -- 420000
  constant CLK_PERIOD   : time    := 40 ns;               -- 25 MHz
  constant RST_AT_V     : natural := 200;                 -- where the mid-frame reset happens
  constant RST_AT_H     : natural := 300;
  constant RST_CYCLES   : natural := 5;                   -- how long reset is held

  signal clk, rst  : std_logic := '0';
  signal hc, vc    : unsigned(9 downto 0);
  signal hs, vs, act, vb, fs : std_logic;
  signal done      : boolean := false;
begin
  clk <= not clk after CLK_PERIOD/2 when not done;

  -- positional map, same order as the quick testbench:
  -- clk, rst, h_count, v_count, hsync, vsync, active, in_vblank, frame_start
  dut : entity work.vga_timing
    port map (clk, rst, hc, vc, hs, vs, act, vb, fs);

  stim_check : process
    variable errs        : natural := 0;
    variable n_act, n_hs_lo, n_vs_lo, n_fs : natural := 0;
    variable prev_h, prev_v : integer := -1;   -- -1 = skip step check this cycle
    variable cyc_since_rst  : natural := 0;
    variable first_fs, second_fs, third_fs : integer := -1;

    procedure err(msg : string) is
    begin
      errs := errs + 1;
      if errs <= 20 then  -- do not flood the transcript
        report msg & " (h=" & integer'image(to_integer(hc)) &
               ", v=" & integer'image(to_integer(vc)) & ")" severity error;
      end if;
    end procedure;

    -- checks every output against the current counter values
    procedure check_outputs is
      variable h, v : natural;
    begin
      h := to_integer(hc); v := to_integer(vc);
      if h > H_TOTAL-1 or v > V_TOTAL-1 then err("counter out of range"); end if;
      if (h >= 656 and h <= 751) /= (hs = '0') then err("hsync wrong"); end if;
      if (v >= 490 and v <= 491) /= (vs = '0') then err("vsync wrong"); end if;
      if (h < 640 and v < 480)   /= (act = '1') then err("active wrong"); end if;
      if (v >= 480)              /= (vb = '1')  then err("in_vblank wrong"); end if;
      if fs = '1' and not (h = 0 and v = 0) then err("frame_start not at 0,0"); end if;
      -- counters must step by exactly one pixel every clock
      if prev_h >= 0 then
        if prev_h = H_TOTAL-1 then
          if h /= 0 then err("h did not wrap to 0"); end if;
          if v /= (prev_v + 1) mod V_TOTAL then err("v did not step at end of line"); end if;
        else
          if h /= prev_h + 1 then err("h did not count up by 1"); end if;
          if v /= prev_v then err("v changed in the middle of a line"); end if;
        end if;
      end if;
      prev_h := h; prev_v := v;
    end procedure;

    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;   -- sample a bit after the edge
    end procedure;

  begin
    ----------------------------------------------------------------
    -- Phase 1: power-up reset, then one full frame with all checks
    ----------------------------------------------------------------
    report "Phase 1: normal frame after power-up reset";
    rst <= '1'; tick; tick;
    rst <= '0';
    prev_h := -1;
    for i in 0 to FRAME_CLKS-1 loop
      tick;
      check_outputs;
      if act = '1' then n_act := n_act + 1; end if;
      if hs = '0' and vc = 0 then n_hs_lo := n_hs_lo + 1; end if;
      if vs = '0' then n_vs_lo := n_vs_lo + 1; end if;
    end loop;
    if n_act   /= 307200 then err("active pixel count is " & integer'image(n_act) & ", expected 307200"); end if;
    if n_hs_lo /= 96     then err("hsync low count is " & integer'image(n_hs_lo) & ", expected 96"); end if;
    if n_vs_lo /= 1600   then err("vsync low count is " & integer'image(n_vs_lo) & ", expected 1600"); end if;
    report "  active pixels: " & integer'image(n_act) & " (expect 307200)";
    report "  hsync low in line 0: " & integer'image(n_hs_lo) & " (expect 96)";
    report "  vsync low in frame: " & integer'image(n_vs_lo) & " (expect 1600)";

    ----------------------------------------------------------------
    -- Phase 2: run into the middle of the next frame, then reset
    ----------------------------------------------------------------
    report "Phase 2: reset in the middle of a frame (line " &
           integer'image(RST_AT_V) & ", pixel " & integer'image(RST_AT_H) & ")";
    while not (to_integer(vc) = RST_AT_V and to_integer(hc) = RST_AT_H) loop
      tick;
      check_outputs;
    end loop;

    rst <= '1';
    for i in 1 to RST_CYCLES loop
      tick;
      -- after the first edge in reset everything must be back at the start
      if hc /= 0 or vc /= 0 then err("counters not 0 during reset"); end if;
      if hs /= '1' then err("hsync not idle (high) during reset"); end if;
      if vs /= '1' then err("vsync not idle (high) during reset"); end if;
    end loop;
    rst <= '0';

    ----------------------------------------------------------------
    -- Phase 3: after reset, two full frames must look exactly normal
    ----------------------------------------------------------------
    report "Phase 3: clean restart after reset";
    tick;
    -- first clock after release: counters are 0,0 (async-style) or already 1,0 (sync reset)
    if not (vc = 0 and (hc = 0 or hc = 1)) then err("counters did not restart from 0,0"); end if;
    prev_h := -1;                 -- start the step check from this sample
    check_outputs;
    if fs = '1' then first_fs := 0; n_fs := 1; end if;

    for i in 1 to 2*FRAME_CLKS + 10 loop
      tick;
      check_outputs;
      if fs = '1' then
        n_fs := n_fs + 1;
        if first_fs < 0 then first_fs := i;
        elsif second_fs < 0 then second_fs := i;
        elsif third_fs < 0 then third_fs := i;
        end if;
      end if;
    end loop;

    report "  frame_start pulses after reset: " & integer'image(n_fs) &
           ", first one " & integer'image(first_fs) & " clocks after release";
    -- the first frame_start must come within one frame after the release
    if first_fs < 0 or first_fs > FRAME_CLKS then
      err("no frame_start within one frame after reset");
    end if;
    if second_fs - first_fs /= FRAME_CLKS then
      err("frame_start distance after reset is " & integer'image(second_fs - first_fs) & ", expected 420000");
    else
      report "  frame_start distance: " & integer'image(second_fs - first_fs) & " (expect 420000)";
    end if;
    if third_fs >= 0 and third_fs - second_fs /= FRAME_CLKS then
      err("second frame_start distance after reset is wrong");
    end if;

    ----------------------------------------------------------------
    report "errors: " & integer'image(errs);
    if errs = 0 then
      report "RESULT: PASS";
    else
      report "RESULT: FAIL" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
