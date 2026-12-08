library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Banco de pruebas del antirrebote. Usa N_CICLOS = 4 (40 ns) en vez de los
-- 1_000_000 de la placa, para que la simulacion sea corta.
entity debouncer_tb is
end debouncer_tb;

architecture BEHAVIORAL of debouncer_tb is
  component DEBOUNCER
    generic ( N_CICLOS : positive );
    port (
      CLK     : in  std_logic;
      SYNC_IN : in  std_logic;
      DEB_OUT : out std_logic
    );
  end component;

  constant CLK_PERIOD : time := 10 ns;
  constant N          : positive := 4;

  signal clk     : std_logic := '0';
  signal entrada : std_logic := '0';
  signal salida  : std_logic;
  signal fin     : boolean := false;  -- a true para parar el reloj
begin
  uut: DEBOUNCER
    generic map ( N_CICLOS => N )
    port map (
      CLK     => clk,
      SYNC_IN => entrada,
      DEB_OUT => salida
    );

  -- El reloj se para cuando fin = true, y asi la simulacion termina sola
  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';

  -- Los estimulos cambian en el flanco de bajada
  tb: process
    procedure esperar_ciclos (constant n_ciclos : in natural) is
    begin
      for i in 1 to n_ciclos loop
        wait until falling_edge(clk);
      end loop;
    end procedure;
  begin
    -- 1) En reposo la salida vale 0
    esperar_ciclos(3);
    assert salida = '0'
      report "La salida no empieza a 0."
      severity failure;

    -- 2) Un 1 de N-1 ciclos es un rebote: no pasa
    entrada <= '1';
    esperar_ciclos(N - 1);
    entrada <= '0';
    esperar_ciclos(2);
    assert salida = '0'
      report "Un 1 de N-1 ciclos llega a la salida."
      severity failure;

    -- 3) Un 1 estable pasa justo al cumplir N ciclos
    entrada <= '1';
    esperar_ciclos(N - 1);
    assert salida = '0'
      report "La salida sube antes de N ciclos."
      severity failure;
    esperar_ciclos(1);
    assert salida = '1'
      report "La salida no sube tras N ciclos."
      severity failure;

    -- 4) Un 0 de N-1 ciclos es un rebote: no pasa
    entrada <= '0';
    esperar_ciclos(N - 1);
    entrada <= '1';
    esperar_ciclos(2);
    assert salida = '1'
      report "Un 0 de N-1 ciclos llega a la salida."
      severity failure;

    -- 5) Rebotes seguidos (un ciclo a 0, otro a 1) tampoco pasan,
    --    aunque en total duren mas de N ciclos
    for i in 1 to 4 loop
      entrada <= '0';
      esperar_ciclos(1);
      entrada <= '1';
      esperar_ciclos(1);
    end loop;
    assert salida = '1'
      report "Los rebotes seguidos llegan a la salida."
      severity failure;

    -- 6) Un 0 estable pasa justo al cumplir N ciclos
    entrada <= '0';
    esperar_ciclos(N - 1);
    assert salida = '1'
      report "La salida baja antes de N ciclos."
      severity failure;
    esperar_ciclos(1);
    assert salida = '0'
      report "La salida no baja tras N ciclos."
      severity failure;
    esperar_ciclos(2);

    report "DEBOUNCER: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
