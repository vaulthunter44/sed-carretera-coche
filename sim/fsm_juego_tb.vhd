library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Banco de pruebas de FSM_JUEGO. Las cuatro salidas se juntan en un vector
-- (REINICIAR, EN_JUEGO, MODO_PUNTOS, LED_ESTADO) para comparar cada estado
-- de una vez con su valor de la tabla del diseno (seccion 4.8).
entity fsm_juego_tb is
end fsm_juego_tb;

architecture BEHAVIORAL of fsm_juego_tb is
  component FSM_JUEGO
    port (
      CLK         : in  std_logic;
      RESET_N     : in  std_logic;
      P_INI       : in  std_logic;
      CHOQUE      : in  std_logic;
      REINICIAR   : out std_logic;
      EN_JUEGO    : out std_logic;
      MODO_PUNTOS : out std_logic;
      LED_ESTADO  : out std_logic_vector(2 downto 0)
    );
  end component;

  constant CLK_PERIOD : time := 10 ns;

  -- Salidas de cada estado: REINICIAR, EN_JUEGO, MODO_PUNTOS, LED_ESTADO(2..0)
  constant S_ESPERA : std_logic_vector(5 downto 0) := "100" & "001";
  constant S_JUEGO  : std_logic_vector(5 downto 0) := "010" & "010";
  constant S_FIN    : std_logic_vector(5 downto 0) := "001" & "100";

  signal clk         : std_logic := '0';
  signal reset_n     : std_logic := '0';
  signal p_ini       : std_logic := '0';
  signal choque      : std_logic := '0';
  signal reiniciar   : std_logic;
  signal en_juego    : std_logic;
  signal modo_puntos : std_logic;
  signal led_estado  : std_logic_vector(2 downto 0);
  signal salidas     : std_logic_vector(5 downto 0);
  signal fin         : boolean := false;  -- a true para parar el reloj
begin
  uut: FSM_JUEGO port map (
    CLK         => clk,
    RESET_N     => reset_n,
    P_INI       => p_ini,
    CHOQUE      => choque,
    REINICIAR   => reiniciar,
    EN_JUEGO    => en_juego,
    MODO_PUNTOS => modo_puntos,
    LED_ESTADO  => led_estado
  );

  salidas <= reiniciar & en_juego & modo_puntos & led_estado;

  -- El reloj se para cuando fin = true, y asi la simulacion termina sola
  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';

  -- Los estimulos cambian en el flanco de bajada, como en la P3
  tb: process
    procedure esperar_ciclos (constant n : in positive) is
    begin
      for i in 1 to n loop
        wait until falling_edge(clk);
      end loop;
    end procedure;

    -- Pulso de P_INI de un ciclo, igual que el que da ENTRADAS
    procedure pulso_ini is
    begin
      p_ini <= '1';
      esperar_ciclos(1);
      p_ini <= '0';
    end procedure;

    procedure comprobar (constant esperado : in std_logic_vector(5 downto 0);
                         constant mensaje  : in string) is
    begin
      assert salidas = esperado
        report mensaje
        severity failure;
    end procedure;
  begin
    -- reset: con RESET_N = '0' esta en ESPERA, aunque llegue P_INI
    p_ini <= '1';
    esperar_ciclos(3);
    comprobar(S_ESPERA, "reset: con RESET_N a 0 no esta en ESPERA.");
    p_ini   <= '0';
    reset_n <= '1';
    esperar_ciclos(2);
    comprobar(S_ESPERA, "reset: al soltar el reset no sigue en ESPERA.");

    -- choque_en_espera: CHOQUE no hace nada fuera de JUEGO
    choque <= '1';
    esperar_ciclos(3);
    comprobar(S_ESPERA, "choque_en_espera: CHOQUE cambia el estado en ESPERA.");
    choque <= '0';

    -- empezar: P_INI lleva a JUEGO. Es Moore: la salida no cambia al
    -- subir P_INI, sino justo despues del flanco de subida del reloj
    p_ini <= '1';
    wait for 1 ns;
    comprobar(S_ESPERA, "empezar: la salida cambia sin esperar al flanco de reloj.");
    wait until rising_edge(clk);
    wait for 1 ns;
    comprobar(S_JUEGO, "empezar: P_INI no lleva de ESPERA a JUEGO.");
    wait until falling_edge(clk);
    p_ini <= '0';
    esperar_ciclos(2);
    comprobar(S_JUEGO, "empezar: no se queda en JUEGO.");

    -- ini_en_juego: BTNC durante la partida se ignora
    pulso_ini;
    esperar_ciclos(2);
    comprobar(S_JUEGO, "ini_en_juego: P_INI durante la partida cambia el estado.");

    -- chocar: un ciclo de CHOQUE lleva a FIN
    choque <= '1';
    esperar_ciclos(1);
    choque <= '0';
    comprobar(S_FIN, "chocar: CHOQUE no lleva de JUEGO a FIN.");

    -- quedarse_en_fin: sin BTNC se queda en FIN, aunque vuelva a chocar
    esperar_ciclos(5);
    comprobar(S_FIN, "quedarse_en_fin: sale de FIN sin pulsar BTNC.");
    choque <= '1';
    esperar_ciclos(3);
    choque <= '0';
    comprobar(S_FIN, "quedarse_en_fin: CHOQUE cambia el estado en FIN.");

    -- volver: P_INI lleva de FIN a ESPERA (y no sigue hasta JUEGO)
    pulso_ini;
    comprobar(S_ESPERA, "volver: P_INI no lleva de FIN a ESPERA.");
    esperar_ciclos(2);
    comprobar(S_ESPERA, "volver: no se queda en ESPERA.");

    -- reset_en_juego: el reset es asincrono, vuelve a ESPERA sin flanco
    pulso_ini;
    comprobar(S_JUEGO, "reset_en_juego: P_INI no lleva a JUEGO.");
    reset_n <= '0';            -- ahora es flanco de bajada: no hay subida
    wait for 1 ns;
    comprobar(S_ESPERA, "reset_en_juego: el reset no es asincrono o no lleva a ESPERA.");
    wait until falling_edge(clk);
    reset_n <= '1';
    pulso_ini;
    comprobar(S_JUEGO, "reset_en_juego: despues del reset la FSM no vuelve a funcionar.");

    report "FSM_JUEGO: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
