library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Sincronizador (de la practica 2): pasa una entrada asincrona (un boton o
-- un interruptor) por varios biestables para evitar la metaestabilidad.
-- Unico cambio respecto a la P2: sreg tiene valor inicial, para que la
-- simulacion no empiece con 'U' y la FPGA arranque en un estado conocido.
entity SYNCHRNZR is
  port (
    CLK      : in  std_logic;
    ASYNC_IN : in  std_logic;
    SYNC_OUT : out std_logic
  );
end SYNCHRNZR;

architecture BEHAVIORAL of SYNCHRNZR is
  signal sreg : std_logic_vector(1 downto 0) := (others => '0');
begin
  process (CLK)
  begin
    if rising_edge(CLK) then
      sync_out <= sreg(1);
      sreg <= sreg(0) & async_in;
    end if;
  end process;
end BEHAVIORAL;
