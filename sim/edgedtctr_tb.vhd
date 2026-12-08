library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Banco de pruebas del detector de flanco. En el juego el pulso tiene que
-- llegar al pulsar (flanco de subida), dura un solo ciclo y no se repite
-- aunque el boton siga pulsado. Al soltar no debe salir nada.
entity edgedtctr_tb is
end edgedtctr_tb;

architecture BEHAVIORAL of edgedtctr_tb is
  component EDGEDTCTR
    port (
      CLK     : in  std_logic;
      SYNC_IN : in  std_logic;
      EDGE    : out std_logic
    );
  end component;

  constant CLK_PERIOD : time := 10 ns;

  signal clk     : std_logic := '0';
  signal entrada : std_logic := '0';
  signal edge    : std_logic;
  signal fin     : boolean := false;  -- a true para parar el reloj
begin
  uut: EDGEDTCTR
    port map (
      CLK     => clk,
      SYNC_IN => entrada,
      EDGE    => edge
    );

  -- El reloj se para cuando fin = true, y asi la simulacion termina sola
  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';

  -- Los estimulos cambian en el flanco de bajada
  tb: process
    -- Espera n ciclos y cuenta en cuantos de ellos EDGE vale '1'
    procedure contar_unos (constant n_ciclos : in  natural;
                           variable unos     : out natural) is
      variable cuenta : natural := 0;
    begin
      for i in 1 to n_ciclos loop
        wait until falling_edge(clk);
        if edge = '1' then
          cuenta := cuenta + 1;
        end if;
      end loop;
      unos := cuenta;
    end procedure;

    variable unos : natural;
  begin
    -- sin_cambio: con la entrada a 0 no sale ningun pulso
    entrada <= '0';
    contar_unos(5, unos);
    assert unos = 0
      report "sin_cambio: sale un pulso sin que cambie la entrada."
      severity failure;

    -- pulsar: la entrada sube y se queda a 1. EDGE vale 1 exactamente
    -- un ciclo (un pulso, sin repetirse mientras siga pulsado)
    entrada <= '1';
    contar_unos(10, unos);
    assert unos = 1
      report "pulsar: EDGE no vale 1 exactamente un ciclo al pulsar."
      severity failure;

    -- soltar: la entrada baja y se queda a 0. Al soltar no sale nada
    entrada <= '0';
    contar_unos(10, unos);
    assert unos = 0
      report "soltar: sale un pulso al soltar."
      severity failure;

    report "EDGEDTCTR: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
