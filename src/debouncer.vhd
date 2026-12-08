library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Antirrebote: la salida solo copia la entrada cuando esta lleva N_CICLOS
-- ciclos seguidos con un valor distinto de la salida. Un rebote mas corto
-- reinicia la cuenta y no llega a la salida.
-- Con el reloj de 100 MHz, 1_000_000 ciclos son 10 ms.
entity DEBOUNCER is
  generic (
    N_CICLOS : positive := 1_000_000
  );
  port (
    CLK     : in  std_logic;
    SYNC_IN : in  std_logic;
    DEB_OUT : out std_logic
  );
end DEBOUNCER;

architecture BEHAVIORAL of DEBOUNCER is
  signal estable : std_logic := '0';
  signal cuenta  : natural range 0 to N_CICLOS - 1 := 0;
begin
  process (CLK)
  begin
    if rising_edge(CLK) then
      if SYNC_IN = estable then
        cuenta <= 0;                -- igual que la salida: nada que filtrar
      elsif cuenta = N_CICLOS - 1 then
        estable <= SYNC_IN;         -- N_CICLOS seguidos con el valor nuevo: se acepta
        cuenta  <= 0;
      else
        cuenta <= cuenta + 1;       -- valor nuevo, pero aun no lleva bastante tiempo
      end if;
    end if;
  end process;

  DEB_OUT <= estable;
end BEHAVIORAL;
