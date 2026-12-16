library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Prueba de humo del juego completo. Usa genericos pequenos para que la
-- simulacion sea corta: N_ANTIRREBOTE = 4, CICLOS_MS = 2 (1 "ms" = 2 ciclos),
-- CICLOS_REFR = 3 (cada digito se enciende 3 ciclos) y CICLOS_PAUSA = 200.
-- Con SW = "11" el paso es de 250 "ms", es decir, 500 ciclos. Una vuelta de
-- los 8 digitos son 24 ciclos, asi que en la pausa da tiempo a ver la
-- reaparicion en los displays. El teclado se prueba con tramas PS/2 hechas
-- en el testbench, con un reloj PS/2 mas rapido que el real.
entity top_tb is
end top_tb;

architecture BEHAVIORAL of top_tb is
  component TOP
    generic (
      N_ANTIRREBOTE : positive;
      CICLOS_MS     : positive;
      CICLOS_REFR   : positive;
      CICLOS_PAUSA  : positive
    );
    port (
      CLK        : in  std_logic;
      CPU_RESETN : in  std_logic;
      BTNL       : in  std_logic;
      BTNR       : in  std_logic;
      BTNC       : in  std_logic;
      SW         : in  std_logic_vector(1 downto 0);
      PS2_CLK    : in  std_logic;
      PS2_DATA   : in  std_logic;
      LED        : out std_logic_vector(2 downto 0);
      AN         : out std_logic_vector(7 downto 0);
      SEG        : out std_logic_vector(6 downto 0);
      DP         : out std_logic
    );
  end component;

  constant CLK_PERIOD : time := 10 ns;

  -- LEDs segun las vidas que quedan (en ESPERA tambien "111", en FIN "000")
  constant LED_3V : std_logic_vector(2 downto 0) := "111";
  constant LED_2V : std_logic_vector(2 downto 0) := "011";
  constant LED_1V : std_logic_vector(2 downto 0) := "001";
  constant LED_0V : std_logic_vector(2 downto 0) := "000";

  -- Anodos (activos a nivel bajo) de los digitos que se miran.
  -- El digito d muestra el carril 7 - d.
  constant AN_CARRIL_3 : std_logic_vector(7 downto 0) := "11101111";  -- digito 4
  constant AN_CARRIL_2 : std_logic_vector(7 downto 0) := "11011111";  -- digito 5
  constant AN_CARRIL_5 : std_logic_vector(7 downto 0) := "11111011";  -- digito 2
  constant AN_UNIDADES : std_logic_vector(7 downto 0) := "11111110";  -- digito 0

  -- Borde en las tres filas (a, g y d encendidos, activos a nivel bajo)
  constant SEG_BORDE_3_FILAS : std_logic_vector(6 downto 0) := "0110110";

  -- Teclado: ciclos de cada mitad de un bit PS/2 y codigos que se usan
  constant MEDIO_BIT : positive := 40;  -- mas que el filtro de 20 de TECLADO
  constant E0        : std_logic_vector(7 downto 0) := x"E0";
  constant F0        : std_logic_vector(7 downto 0) := x"F0";
  constant DER       : std_logic_vector(7 downto 0) := x"74";  -- flecha derecha (con E0)
  constant ENTER     : std_logic_vector(7 downto 0) := x"5A";

  signal clk        : std_logic := '0';
  signal cpu_resetn : std_logic := '0';
  signal btnl       : std_logic := '0';
  signal btnr       : std_logic := '0';
  signal btnc       : std_logic := '0';
  signal sw         : std_logic_vector(1 downto 0) := "00";
  signal ps2_clk    : std_logic := '1';  -- lineas del teclado en reposo
  signal ps2_data   : std_logic := '1';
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
      CICLOS_REFR   => 3,
      CICLOS_PAUSA  => 200
    )
    port map (
      CLK        => clk,
      CPU_RESETN => cpu_resetn,
      BTNL       => btnl,
      BTNR       => btnr,
      BTNC       => btnc,
      SW         => sw,
      PS2_CLK    => ps2_clk,
      PS2_DATA   => ps2_data,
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

    -- Una trama PS/2 entera de "b": inicio, datos del bit 0 al 7, paridad
    -- impar y parada. Cada bit se lee al bajar PS2_CLK.
    procedure enviar_byte (constant b : in std_logic_vector(7 downto 0)) is
      variable trama : std_logic_vector(10 downto 0);
      variable p     : std_logic := '1';
    begin
      for i in b'range loop
        p := p xor b(i);
      end loop;
      trama := '1' & p & b & '0';
      for i in 0 to 10 loop
        ps2_data <= trama(i);
        esperar_ciclos(MEDIO_BIT);
        ps2_clk <= '0';
        esperar_ciclos(MEDIO_BIT);
        ps2_clk <= '1';
      end loop;
      ps2_data <= '1';
      esperar_ciclos(30);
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
    -- espera: despues del reset, las 3 vidas y el coche en el carril 3
    esperar_ciclos(5);
    cpu_resetn <= '1';
    esperar_ciclos(5);
    assert led = LED_3V
      report "espera: despues del reset no se ven las 3 vidas."
      severity failure;
    esperar_digito(AN_CARRIL_3, "espera: no se enciende el digito 4.");
    assert dp = '0'
      report "espera: el coche no se ve en el carril 3 (digito 4)."
      severity failure;

    -- empezar y mover: velocidad maxima, BTNC y BTNL. En ESPERA y en JUEGO
    -- los LEDs valen "111", pero el coche solo se mueve en JUEGO: si llega
    -- al carril 2, la partida ha empezado.
    sw <= "11";
    pulsar(btnc);
    pulsar(btnl);
    esperar_digito(AN_CARRIL_2, "mover: no se enciende el digito 5.");
    assert dp = '0'
      report "mover: el coche no se ve en el carril 2 (digito 5) despues de BTNC y BTNL."
      severity failure;

    -- mover_teclado: la flecha derecha (E0 74) devuelve el coche al carril 3.
    -- Solo se manda la pulsacion para que pasen pocos pasos de la carretera.
    enviar_byte(E0); enviar_byte(DER);
    assert led = LED_3V
      report "mover_teclado: el coche ha chocado antes de mirar la flecha."
      severity failure;
    esperar_digito(AN_CARRIL_3, "mover_teclado: no se enciende el digito 4.");
    assert dp = '0'
      report "mover_teclado: la flecha derecha no lleva el coche al carril 3."
      severity failure;
    -- BTNL otra vez: el coche choca en el carril 2, y asi en la pausa se
    -- nota que vuelve al 3. La flecha se suelta despues de la pausa: si se
    -- mandaran aqui sus tramas, la pausa podria pasar entera mientras tanto.
    assert led = LED_3V
      report "mover_teclado: el coche ha chocado antes de volver al carril 2."
      severity failure;
    pulsar(btnl);

    -- primer_choque: sin tocar nada, la carretera acaba girando y el coche
    -- choca antes de 200 pasos (100 000 ciclos). Se pierde una vida.
    esperar_led(LED_2V, 100_000, "primer_choque: no se pierde la primera vida.");

    -- reaparecer: durante la pausa el coche vuelve al centro (carril 3) y la
    -- carretera se pone recta (IZQ = 2 en las tres filas: borde derecho en el
    -- carril 5). El coche choco en el carril 2, asi que si se ve en el 3 es
    -- porque ha reaparecido.
    esperar_ciclos(30);
    esperar_digito(AN_CARRIL_3, "reaparecer: no se enciende el digito 4.");
    assert led = LED_2V
      report "reaparecer: la pausa ha terminado antes de mirar el coche."
      severity failure;
    assert dp = '0'
      report "reaparecer: durante la pausa el coche no vuelve al carril 3."
      severity failure;
    esperar_digito(AN_CARRIL_5, "reaparecer: no se enciende el digito 2.");
    assert led = LED_2V
      report "reaparecer: la pausa ha terminado antes de mirar la carretera."
      severity failure;
    assert seg = SEG_BORDE_3_FILAS
      report "reaparecer: durante la pausa la carretera no esta recta."
      severity failure;

    -- Se suelta la flecha derecha (E0 F0 74)
    enviar_byte(E0); enviar_byte(F0); enviar_byte(DER);

    -- sin_vidas: dos choques mas y se acaba la partida. Despues se ven los puntos.
    esperar_led(LED_1V, 100_000, "sin_vidas: no se pierde la segunda vida.");
    esperar_led(LED_0V, 100_000, "sin_vidas: no se pierde la ultima vida.");
    esperar_digito(AN_UNIDADES, "sin_vidas: no se enciende el digito 0.");
    assert seg /= "1111111"
      report "sin_vidas: en FIN el digito de las unidades esta apagado."
      severity failure;

    -- reiniciar: BTNC -> ESPERA con las 3 vidas, y Enter (5A) -> partida
    -- nueva. Si no empezara con 3 vidas, nunca se veria "011".
    pulsar(btnc);
    assert led = LED_3V
      report "reiniciar: BTNC en FIN no vuelve a ESPERA con las 3 vidas."
      severity failure;
    enviar_byte(ENTER);
    enviar_byte(F0); enviar_byte(ENTER);
    esperar_led(LED_2V, 100_000, "reiniciar: Enter no empieza una partida nueva con 3 vidas.");

    report "TOP: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
