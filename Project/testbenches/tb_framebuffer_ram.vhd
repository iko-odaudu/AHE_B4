-- tb_framebuffer_ram.vhd
-- Self-checking testbench for framebuffer_ram (Group B4, display IP).
-- Port A = AXI side at 100 MHz, port B = VGA side at 25 MHz (different clocks).
-- Tests:
--   1. memory starts all zero (black)
--   2. full 32-bit write, read back on port A and on port B
--   3. byte writes: each byte lane alone, two lanes, and we="0000" (no change)
--   4. read-first: during a write, dout_a shows the OLD value
--   5. read latency is exactly 1 clock on both ports
--   6. en_a='0' blocks writes, en_b='0' holds dout_b
--   7. first and last address (0 and 19199), and an address past the end is ignored
--   8. fill all 19200 words on port A, read all back on port B (crosses clock domains)
-- Written with AI help (declared in the report).
--
-- Run (Questa): do run_tb_framebuffer_ram.do   -> look for "RESULT: PASS"
-- Simulated time: about 1 ms.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_framebuffer_ram is
end entity;

architecture sim of tb_framebuffer_ram is
  constant DEPTH : natural := 19200;
  constant AB    : natural := 15;

  signal clk_a, clk_b : std_logic := '0';
  signal en_a, en_b   : std_logic := '0';
  signal we_a         : std_logic_vector(3 downto 0) := "0000";
  signal addr_a, addr_b : unsigned(AB-1 downto 0) := (others => '0');
  signal din_a        : std_logic_vector(31 downto 0) := (others => '0');
  signal dout_a, dout_b : std_logic_vector(31 downto 0);
  signal done         : boolean := false;

  function hex(v : std_logic_vector) return string is
  begin
    return to_hstring(v);
  end function;

  -- pattern for the full-memory test: different in every byte and every word
  function pat(i : natural) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(i, 16)) & std_logic_vector(to_unsigned((i * 7 + 3) mod 65536, 16));
  end function;
begin
  clk_a <= not clk_a after 5 ns  when not done;   -- 100 MHz
  -- 25 MHz, started 3 ns later so the two clock edges are not lined up
  clk_b_gen : process
  begin
    wait for 3 ns;
    while not done loop
      clk_b <= '1'; wait for 20 ns;
      clk_b <= '0'; wait for 20 ns;
    end loop;
    wait;
  end process;

  dut : entity work.framebuffer_ram
    generic map (DEPTH_WORDS => DEPTH, ADDR_BITS => AB)
    port map (clk_a, en_a, we_a, addr_a, din_a, dout_a, clk_b, en_b, addr_b, dout_b);

  test : process
    variable errs : natural := 0;
    variable v    : std_logic_vector(31 downto 0);

    procedure check(got, exp : std_logic_vector; msg : string) is
    begin
      if got /= exp then
        errs := errs + 1;
        if errs <= 20 then
          report msg & ": got " & hex(got) & ", expected " & hex(exp) severity error;
        end if;
      end if;
    end procedure;

    -- one write on port A (1 clock)
    procedure a_write(a : natural; d : std_logic_vector(31 downto 0); we : std_logic_vector(3 downto 0)) is
    begin
      addr_a <= to_unsigned(a, AB); din_a <= d; we_a <= we; en_a <= '1';
      wait until rising_edge(clk_a);
      en_a <= '0'; we_a <= "0000";
    end procedure;

    -- one read on port A: address in, data out 1 clock later
    procedure a_read(a : natural; d : out std_logic_vector(31 downto 0)) is
    begin
      addr_a <= to_unsigned(a, AB); we_a <= "0000"; en_a <= '1';
      wait until rising_edge(clk_a);
      en_a <= '0';
      wait for 1 ns;
      d := dout_a;
    end procedure;

    -- one read on port B
    procedure b_read(a : natural; d : out std_logic_vector(31 downto 0)) is
    begin
      wait until rising_edge(clk_b);   -- line up with the B clock
      wait for 1 ns;
      addr_b <= to_unsigned(a, AB); en_b <= '1';
      wait until rising_edge(clk_b);
      en_b <= '0';
      wait for 1 ns;
      d := dout_b;
    end procedure;

  begin
    wait until rising_edge(clk_a);
    wait for 1 ns;

    ---------------------------------------------------------------- 1
    report "Test 1: memory starts at zero";
    for i in 0 to 9 loop
      b_read(i * 1000, v);  check(v, x"00000000", "start value port B, word " & integer'image(i * 1000));
      a_read(i * 1000, v);  check(v, x"00000000", "start value port A, word " & integer'image(i * 1000));
    end loop;

    ---------------------------------------------------------------- 2
    report "Test 2: full word write and read back";
    a_write(100, x"11223344", "1111");
    a_read(100, v);  check(v, x"11223344", "full write, read on A");
    b_read(100, v);  check(v, x"11223344", "full write, read on B");

    ---------------------------------------------------------------- 3
    report "Test 3: byte writes";
    a_write(101, x"11223344", "1111");
    a_write(101, x"AABBCCDD", "0001");  a_read(101, v);  check(v, x"112233DD", "byte 0 only");
    a_write(101, x"AABBCCDD", "0010");  a_read(101, v);  check(v, x"1122CCDD", "byte 1 only");
    a_write(101, x"AABBCCDD", "0100");  a_read(101, v);  check(v, x"11BBCCDD", "byte 2 only");
    a_write(101, x"AABBCCDD", "1000");  a_read(101, v);  check(v, x"AABBCCDD", "byte 3 only");
    a_write(101, x"00000000", "1001");  a_read(101, v);  check(v, x"00BBCC00", "bytes 0 and 3");
    a_write(101, x"FFFFFFFF", "0000");  a_read(101, v);  check(v, x"00BBCC00", "we=0000 must not change anything");
    b_read(101, v);  check(v, x"00BBCC00", "byte writes seen on B");
    -- neighbour word must be untouched
    a_read(100, v);  check(v, x"11223344", "neighbour word changed by byte writes");

    ---------------------------------------------------------------- 4
    report "Test 4: read-first (dout_a shows old value during a write)";
    a_write(102, x"CAFE0001", "1111");
    addr_a <= to_unsigned(102, AB); din_a <= x"CAFE0002"; we_a <= "1111"; en_a <= '1';
    wait until rising_edge(clk_a);
    en_a <= '0'; we_a <= "0000";
    wait for 1 ns;
    check(dout_a, x"CAFE0001", "read-first: old value expected during write");
    a_read(102, v);  check(v, x"CAFE0002", "new value after the write");

    ---------------------------------------------------------------- 5
    report "Test 5: read latency is 1 clock";
    a_write(200, x"0000AAAA", "1111");
    a_write(201, x"0000BBBB", "1111");
    -- port A: two reads back to back
    addr_a <= to_unsigned(200, AB); en_a <= '1';
    wait until rising_edge(clk_a); wait for 1 ns;
    check(dout_a, x"0000AAAA", "port A data 1 clock after address 200");
    addr_a <= to_unsigned(201, AB);
    wait until rising_edge(clk_a); wait for 1 ns;
    check(dout_a, x"0000BBBB", "port A data 1 clock after address 201");
    en_a <= '0';
    -- port B: two reads back to back
    wait until rising_edge(clk_b); wait for 1 ns;
    addr_b <= to_unsigned(200, AB); en_b <= '1';
    wait for 10 ns;
    check(dout_b, x"00BBCC00", "port B data must not change before the clock edge");  -- still last read (word 101)
    wait until rising_edge(clk_b); wait for 1 ns;
    check(dout_b, x"0000AAAA", "port B data 1 clock after address 200");
    addr_b <= to_unsigned(201, AB);
    wait until rising_edge(clk_b); wait for 1 ns;
    check(dout_b, x"0000BBBB", "port B data 1 clock after address 201");
    en_b <= '0';

    ---------------------------------------------------------------- 6
    report "Test 6: enables";
    addr_a <= to_unsigned(300, AB); din_a <= x"DEADBEEF"; we_a <= "1111"; en_a <= '0';
    wait until rising_edge(clk_a);
    we_a <= "0000";
    a_read(300, v);  check(v, x"00000000", "write with en_a=0 must be ignored");
    -- dout_b must hold while en_b = 0
    b_read(201, v);                                    -- dout_b = 0000BBBB now
    addr_b <= to_unsigned(200, AB); en_b <= '0';
    wait until rising_edge(clk_b); wait until rising_edge(clk_b); wait for 1 ns;
    check(dout_b, x"0000BBBB", "dout_b must hold when en_b=0");

    ---------------------------------------------------------------- 7
    report "Test 7: first, last and out-of-range addresses";
    a_write(0, x"F0F0F0F0", "1111");
    a_write(DEPTH-1, x"0F0F0F0F", "1111");
    a_write(DEPTH, x"12345678", "1111");               -- past the end: must be ignored
    a_write(2**AB - 1, x"12345678", "1111");           -- highest address: must be ignored
    a_read(0, v);        check(v, x"F0F0F0F0", "word 0");
    a_read(DEPTH-1, v);  check(v, x"0F0F0F0F", "last word 19199");
    b_read(0, v);        check(v, x"F0F0F0F0", "word 0 on B");
    b_read(DEPTH-1, v);  check(v, x"0F0F0F0F", "last word 19199 on B");

    ---------------------------------------------------------------- 8
    report "Test 8: fill all 19200 words on A, read all back on B";
    for i in 0 to DEPTH-1 loop
      addr_a <= to_unsigned(i, AB); din_a <= pat(i); we_a <= "1111"; en_a <= '1';
      wait until rising_edge(clk_a);
    end loop;
    en_a <= '0'; we_a <= "0000";
    wait until rising_edge(clk_b); wait for 1 ns;
    en_b <= '1';
    addr_b <= to_unsigned(0, AB);
    for i in 1 to DEPTH loop
      wait until rising_edge(clk_b); wait for 1 ns;
      check(dout_b, pat(i-1), "full memory test, word " & integer'image(i-1));
      if i < DEPTH then addr_b <= to_unsigned(i, AB); end if;
    end loop;
    en_b <= '0';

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
