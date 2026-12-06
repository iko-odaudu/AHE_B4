-- framebuffer_ram.vhd
-- Group B4, Retro Game Console. Owner: Iko.
-- 320 x 240 pixels, 1 byte per pixel (RGB332) = 76,800 bytes,
-- stored as 19,200 words of 32 bits (4 pixels per word).
-- True dual-port block RAM, one port per clock domain, so the two clocks
-- never touch the same register (this is our clock-crossing solution):
--   Port A: AXI side (100 MHz), write with byte enables, optional read
--   Port B: pixel side (25 MHz), read only
-- Written so Vivado infers block RAM (see UG901, "RAM HDL coding techniques").
-- Both ports have 1 clock of read latency (data comes out one clock after the address).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity framebuffer_ram is
  generic (
    DEPTH_WORDS : natural := 19200;   -- 76,800 bytes / 4
    ADDR_BITS   : natural := 15       -- 2^15 = 32768 >= 19200
  );
  port (
    -- Port A: AXI / MicroBlaze side
    clk_a  : in  std_logic;
    en_a   : in  std_logic;
    we_a   : in  std_logic_vector(3 downto 0);          -- one bit per byte (pixel)
    addr_a : in  unsigned(ADDR_BITS-1 downto 0);        -- word address = pixel index / 4
    din_a  : in  std_logic_vector(31 downto 0);
    dout_a : out std_logic_vector(31 downto 0);

    -- Port B: pixel / VGA side
    clk_b  : in  std_logic;
    en_b   : in  std_logic;
    addr_b : in  unsigned(ADDR_BITS-1 downto 0);
    dout_b : out std_logic_vector(31 downto 0)          -- caller picks the byte with pixel index mod 4
  );
end entity framebuffer_ram;

architecture rtl of framebuffer_ram is

  -- the memory itself: DEPTH_WORDS words of 32 bits, starts all black (0)
  type ram_t is array (0 to DEPTH_WORDS-1) of std_logic_vector(31 downto 0);
  signal ram : ram_t := (others => (others => '0'));

  -- tell Vivado we want block RAM, not LUTs
  attribute ram_style : string;
  attribute ram_style of ram : signal is "block";

  signal dout_a_reg : std_logic_vector(31 downto 0) := (others => '0');
  signal dout_b_reg : std_logic_vector(31 downto 0) := (others => '0');

begin

  -- Port A: MicroBlaze writes pixels here (100 MHz)
  port_a : process(clk_a)
    variable i : natural;
  begin
    if rising_edge(clk_a) then
      if en_a = '1' then
        i := to_integer(addr_a);
        if i < DEPTH_WORDS then               -- ignore addresses past the end
          dout_a_reg <= ram(i);               -- read old value (read-first)
          for b in 0 to 3 loop                -- only write the bytes that are enabled
            if we_a(b) = '1' then
              ram(i)(8*b+7 downto 8*b) <= din_a(8*b+7 downto 8*b);
            end if;
          end loop;
        end if;
      end if;
    end if;
  end process;

  -- Port B: the VGA side reads pixels here (25 MHz), never writes
  port_b : process(clk_b)
    variable i : natural;
  begin
    if rising_edge(clk_b) then
      if en_b = '1' then
        i := to_integer(addr_b);
        if i < DEPTH_WORDS then
          dout_b_reg <= ram(i);
        end if;
      end if;
    end if;
  end process;

  dout_a <= dout_a_reg;
  dout_b <= dout_b_reg;

end architecture rtl;