library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Detector de flanco (de la practica 2): convierte un nivel en un pulso de
-- un solo ciclo. sreg guarda las 3 ultimas muestras de la entrada, de la mas
-- antigua (sreg(2)) a la mas reciente (sreg(0)).
-- Cambios respecto a la P2:
--   * patron "011" en vez de "100": el pulso sale al PULSAR (la entrada pasa
--     de 0 a 1 y se mantiene), no al soltar. En el juego, el coche tiene que
--     moverse en cuanto se pulsa el boton.
--   * sreg tiene valor inicial, para que la simulacion no empiece con 'U'.
entity EDGEDTCTR is
  port (
    CLK     : in  std_logic;
    SYNC_IN : in  std_logic;
    EDGE    : out std_logic
  );
end EDGEDTCTR;

architecture BEHAVIORAL of EDGEDTCTR is
  signal sreg : std_logic_vector(2 downto 0) := (others => '0');
begin
  process (CLK)
  begin
    if rising_edge(CLK) then
      sreg <= sreg(1 downto 0) & SYNC_IN;
    end if;
  end process;

  with sreg select
    EDGE <= '1' when "011",
            '0' when others;
end BEHAVIORAL;
