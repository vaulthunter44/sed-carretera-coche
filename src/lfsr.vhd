-- LFSR de 16 bits (taps 16, 14, 13 y 11, de longitud maxima)
-- Se desplaza en cada ciclo y da 2 bits pseudoaleatorios para la carretera.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity LFSR is
  port (
    CLK       : in  std_logic;
    RESET_N   : in  std_logic;
    ALEATORIO : out std_logic_vector(1 downto 0)
  );
end LFSR;

architecture behavioral of LFSR is
  constant SEMILLA : std_logic_vector(15 downto 0) := x"ACE1";
  -- Valor inicial = semilla, para que no arranque a cero sin pulsar el reset
  signal r : std_logic_vector(15 downto 0) := SEMILLA;
begin

  process (CLK, RESET_N)
  begin
    if RESET_N = '0' then
      r <= SEMILLA;
    elsif rising_edge(CLK) then
      r <= r(14 downto 0) & (r(15) xor r(13) xor r(12) xor r(10));
    end if;
  end process;

  ALEATORIO <= r(1 downto 0);

end behavioral;
