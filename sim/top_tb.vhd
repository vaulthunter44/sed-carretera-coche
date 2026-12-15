library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Prueba de humo del juego completo. Usa genericos pequenos para que la
-- simulacion sea corta: N_ANTIRREBOTE = 4, CICLOS_MS = 2 (1 "ms" = 2 ciclos)
-- y CICLOS_REFR = 3 (cada digito se enciende 3 ciclos).
-- Con SW = "11" el paso es de 250 "ms", es decir, 500 ciclos.
entity top_tb is
end top_tb;

architecture BEHAVIORAL of top_tb is
  component TOP
    generic (
      N_ANTIRREBOTE : positive;
      CICLOS_MS     : positive;
      CICLOS_REFR   : positive
    );
    port (
      CLK        : in  std_logic;
      CPU_RESETN : in  std_logic;
      BTNL       : in  std_logic;
      BTNR       : in  std_logic;
      BTNC       : in  std_logic;
      SW         : in  std_logic_vector(1 downto 0);
      LED        : out std_logic_vector(2 downto 0);
      AN         : out std_logic_vector(7 downto 0);
      SEG        : out std_logic_vector(6 downto 0);
      DP         : out std_logic
    );
  end component;

  constant CLK_PERIOD : time := 10 ns;

  -- LEDs de cada estado
  constant LED_ESPERA : std_logic_vector(2 downto 0) := "001";
  constant LED_JUEGO  : std_logic_vector(2 downto 0) := "010";
  constant LED_FIN    : std_logic_vector(2 downto 0) := "100";

  -- Anodos (activos a nivel bajo) de los digitos que se miran.
  -- El digito d muestra el carril 7 - d.
  constant AN_CARRIL_3 : std_logic_vector(7 downto 0) := "11101111";  -- digito 4
  constant AN_CARRIL_2 : std_logic_vector(7 downto 0) := "11011111";  -- digito 5
  constant AN_UNIDADES : std_logic_vector(7 downto 0) := "11111110";  -- digito 0

  signal clk        : std_logic := '0';
  signal cpu_resetn : std_logic := '0';
  signal btnl       : std_logic := '0';
  signal btnr       : std_logic := '0';
  signal btnc       : std_logic := '0';
  signal sw         : std_logic_vector(1 downto 0) := "00";
  signal led        : std_logic_vector(2 downto 0);
  signal an         : std_logic_vector(7 downto 0);
  signal seg        : std_logic_vector(6 downto 0);
  signal dp         : std_logic;
  signal fin        : boolean := false;  -- a true para parar el reloj
begin
  uut: TOP
    generic map (
      N_ANTIRREBOTE => 4,
      CICLOS_MS     => 2,
      CICLOS_REFR   => 3
    )
    port map (
      CLK        => clk,
      CPU_RESETN => cpu_resetn,
      BTNL       => btnl,
      BTNR       => btnr,
      BTNC       => btnc,
      SW         => sw,
      LED        => led,
      AN         => an,
      SEG        => seg,
      DP         => dp
    );

  -- El reloj se para cuando fin = true, y asi la simulacion termina sola
  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';

  -- Los estimulos cambian en el flanco de bajada
  tb: process
    procedure esperar_ciclos (constant n : in positive) is
    begin
      for i in 1 to n loop
        wait until falling_edge(clk);
      end loop;
    end procedure;

    -- Pulsacion de 30 ciclos y 20 ciclos suelto (mas que el antirrebote)
    procedure pulsar (signal btn : out std_logic) is
    begin
      btn <= '1';
      esperar_ciclos(30);
      btn <= '0';
      esperar_ciclos(20);
    end procedure;

    -- Espera a que se encienda el digito con esos anodos (una vuelta de
    -- los 8 digitos son 24 ciclos; se dan 100 de margen)
    procedure esperar_digito (constant an_buscado : in std_logic_vector(7 downto 0);
                              constant mensaje    : in string) is
    begin
      for i in 1 to 100 loop
        wait until falling_edge(clk);
        if an = an_buscado then
          return;
        end if;
      end loop;
      assert false report mensaje severity failure;
    end procedure;

    -- Espera como mucho max_ciclos a que los LEDs valgan "esperado"
    procedure esperar_led (constant esperado   : in std_logic_vector(2 downto 0);
                           constant max_ciclos : in positive;
                           constant mensaje    : in string) is
    begin
      for i in 1 to max_ciclos loop
        wait until falling_edge(clk);
        if led = esperado then
          return;
        end if;
      end loop;
      assert false report mensaje severity failure;
    end procedure;
  begin
    -- espera: despues del reset, LED0 y el coche en el carril 3
    esperar_ciclos(5);
    cpu_resetn <= '1';
    esperar_ciclos(5);
    assert led = LED_ESPERA
      report "espera: despues del reset los LEDs no indican ESPERA."
      severity failure;
    esperar_digito(AN_CARRIL_3, "espera: no se enciende el digito 4.");
    assert dp = '0'
      report "espera: el coche no se ve en el carril 3 (digito 4)."
      severity failure;

    -- empezar: velocidad maxima y BTNC -> JUEGO
    sw <= "11";
    pulsar(btnc);
    assert led = LED_JUEGO
      report "empezar: BTNC no lleva a JUEGO."
      severity failure;

    -- mover: BTNL lleva el coche al carril 2
    pulsar(btnl);
    esperar_digito(AN_CARRIL_2, "mover: no se enciende el digito 5.");
    assert dp = '0'
      report "mover: el coche no se ve en el carril 2 (digito 5) despues de BTNL."
      severity failure;

    -- chocar: sin tocar nada, la carretera acaba girando y el coche choca
    -- antes de 200 pasos (100 000 ciclos). Despues se ven los puntos.
    esperar_led(LED_FIN, 100_000, "chocar: el coche no choca en 200 pasos.");
    esperar_digito(AN_UNIDADES, "chocar: no se enciende el digito 0.");
    assert seg /= "1111111"
      report "chocar: en FIN el digito de las unidades esta apagado."
      severity failure;

    -- reiniciar: BTNC -> ESPERA, y otra vez BTNC -> JUEGO
    pulsar(btnc);
    assert led = LED_ESPERA
      report "reiniciar: BTNC en FIN no lleva a ESPERA."
      severity failure;
    pulsar(btnc);
    assert led = LED_JUEGO
      report "reiniciar: BTNC en ESPERA no lleva a JUEGO."
      severity failure;

    report "TOP: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
