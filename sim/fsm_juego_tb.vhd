library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Banco de pruebas de FSM_JUEGO con vidas, pausa y reaparicion. Las cinco
-- salidas se juntan en un vector (REINICIAR, REAPARECER, EN_JUEGO,
-- MODO_PUNTOS, LED_VIDAS) para comparar cada estado de una vez con su valor
-- de la tabla de docs/ampliaciones.md (seccion 4.1).
entity fsm_juego_tb is
end fsm_juego_tb;

architecture BEHAVIORAL of fsm_juego_tb is
  component FSM_JUEGO
    generic ( CICLOS_PAUSA : positive );
    port (
      CLK         : in  std_logic;
      RESET_N     : in  std_logic;
      P_INI       : in  std_logic;
      CHOQUE      : in  std_logic;
      REINICIAR   : out std_logic;
      REAPARECER  : out std_logic;
      EN_JUEGO    : out std_logic;
      MODO_PUNTOS : out std_logic;
      LED_VIDAS   : out std_logic_vector(2 downto 0)
    );
  end component;

  constant CLK_PERIOD   : time     := 10 ns;
  constant CICLOS_PAUSA : positive := 8;  -- pausa corta para la simulacion

  -- Salidas de cada estado: REINICIAR, REAPARECER, EN_JUEGO, MODO_PUNTOS, LED_VIDAS(2..0)
  constant S_ESPERA : std_logic_vector(6 downto 0) := "1000" & "111";
  constant S_JUEGO3 : std_logic_vector(6 downto 0) := "0010" & "111";
  constant S_JUEGO2 : std_logic_vector(6 downto 0) := "0010" & "011";
  constant S_JUEGO1 : std_logic_vector(6 downto 0) := "0010" & "001";
  constant S_PAUSA2 : std_logic_vector(6 downto 0) := "0100" & "011";
  constant S_PAUSA1 : std_logic_vector(6 downto 0) := "0100" & "001";
  constant S_FIN    : std_logic_vector(6 downto 0) := "0001" & "000";

  signal clk         : std_logic := '0';
  signal reset_n     : std_logic := '0';
  signal p_ini       : std_logic := '0';
  signal choque      : std_logic := '0';
  signal reiniciar   : std_logic;
  signal reaparecer  : std_logic;
  signal en_juego    : std_logic;
  signal modo_puntos : std_logic;
  signal led_vidas   : std_logic_vector(2 downto 0);
  signal salidas     : std_logic_vector(6 downto 0);
  signal fin         : boolean := false;  -- a true para parar el reloj
begin
  uut: FSM_JUEGO
    generic map ( CICLOS_PAUSA => CICLOS_PAUSA )
    port map (
      CLK         => clk,
      RESET_N     => reset_n,
      P_INI       => p_ini,
      CHOQUE      => choque,
      REINICIAR   => reiniciar,
      REAPARECER  => reaparecer,
      EN_JUEGO    => en_juego,
      MODO_PUNTOS => modo_puntos,
      LED_VIDAS   => led_vidas
    );

  salidas <= reiniciar & reaparecer & en_juego & modo_puntos & led_vidas;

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

    procedure comprobar (constant esperado : in std_logic_vector(6 downto 0);
                         constant mensaje  : in string) is
    begin
      assert salidas = esperado
        report mensaje
        severity failure;
    end procedure;

    -- Espera como mucho max_ciclos a que las salidas valgan "esperado"
    procedure esperar_salidas (constant esperado   : in std_logic_vector(6 downto 0);
                               constant max_ciclos : in positive;
                               constant mensaje    : in string) is
    begin
      for i in 1 to max_ciclos loop
        wait until falling_edge(clk);
        if salidas = esperado then
          return;
        end if;
      end loop;
      assert false report mensaje severity failure;
    end procedure;

    -- Se llama con las salidas ya en "pausa" (ese es el ciclo 1). Cuenta los
    -- ciclos hasta que cambian y comprueba que son CICLOS_PAUSA y que despues
    -- las salidas valen "despues".
    procedure medir_pausa (constant pausa   : in std_logic_vector(6 downto 0);
                           constant despues : in std_logic_vector(6 downto 0);
                           constant mensaje : in string) is
      variable n : natural := 1;
    begin
      for i in 1 to 100 loop
        wait until falling_edge(clk);
        exit when salidas /= pausa;
        n := n + 1;
      end loop;
      assert n = CICLOS_PAUSA
        report mensaje & " La pausa no dura CICLOS_PAUSA ciclos."
        severity failure;
      assert salidas = despues
        report mensaje & " Despues de la pausa no vuelve a JUEGO con las vidas que tocan."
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

    -- empezar: P_INI lleva a JUEGO con 3 vidas. Es Moore: la salida no
    -- cambia al subir P_INI, sino justo despues del flanco de subida
    p_ini <= '1';
    wait for 1 ns;
    comprobar(S_ESPERA, "empezar: la salida cambia sin esperar al flanco de reloj.");
    wait until rising_edge(clk);
    wait for 1 ns;
    comprobar(S_JUEGO3, "empezar: P_INI no lleva de ESPERA a JUEGO con 3 vidas.");
    wait until falling_edge(clk);
    p_ini <= '0';
    esperar_ciclos(2);
    comprobar(S_JUEGO3, "empezar: no se queda en JUEGO.");

    -- ini_en_juego: BTNC durante la partida se ignora
    pulso_ini;
    esperar_ciclos(2);
    comprobar(S_JUEGO3, "ini_en_juego: P_INI durante la partida cambia el estado.");

    -- chocar_1: con 3 vidas, un choque lleva a PAUSA con 2
    choque <= '1';
    esperar_ciclos(1);
    choque <= '0';
    comprobar(S_PAUSA2, "chocar_1: el primer choque no lleva a PAUSA con 2 vidas.");

    -- pausa_1: la pausa dura CICLOS_PAUSA ciclos y vuelve a JUEGO con 2 vidas
    medir_pausa(S_PAUSA2, S_JUEGO2, "pausa_1:");

    -- choque_largo: un CHOQUE de 3 ciclos quita una sola vida
    choque <= '1';
    for i in 1 to 3 loop
      esperar_ciclos(1);
      comprobar(S_PAUSA1, "choque_largo: un choque largo no deja PAUSA con 1 vida.");
    end loop;
    choque <= '0';

    -- ini_en_pausa: BTNC durante la pausa se ignora
    pulso_ini;
    comprobar(S_PAUSA1, "ini_en_pausa: P_INI durante la pausa cambia el estado.");
    esperar_salidas(S_JUEGO1, CICLOS_PAUSA, "ini_en_pausa: no vuelve a JUEGO con 1 vida.");

    -- chocar_3: con la ultima vida, el choque lleva a FIN
    choque <= '1';
    esperar_ciclos(1);
    choque <= '0';
    comprobar(S_FIN, "chocar_3: el choque con la ultima vida no lleva a FIN.");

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

    -- segunda_partida: la partida nueva empieza otra vez con 3 vidas
    pulso_ini;
    comprobar(S_JUEGO3, "segunda_partida: la partida nueva no empieza con 3 vidas.");

    -- reset_en_pausa: el reset es asincrono, vuelve a ESPERA sin flanco
    choque <= '1';
    esperar_ciclos(1);
    choque <= '0';
    comprobar(S_PAUSA2, "reset_en_pausa: el choque no lleva a PAUSA.");
    reset_n <= '0';            -- ahora es flanco de bajada: no hay subida
    wait for 1 ns;
    comprobar(S_ESPERA, "reset_en_pausa: el reset no es asincrono o no lleva a ESPERA.");
    wait until falling_edge(clk);
    reset_n <= '1';
    pulso_ini;
    comprobar(S_JUEGO3, "reset_en_pausa: despues del reset no empieza con 3 vidas.");

    report "FSM_JUEGO: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
