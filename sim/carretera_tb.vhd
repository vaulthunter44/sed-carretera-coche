library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Banco de pruebas de CARRETERA con ANCHO = 3 (IZQ_MIN = 1, IZQ_MAX = 4).
-- Las filas se escriben como (lejos, medio, cerca).
entity carretera_tb is
end carretera_tb;

architecture BEHAVIORAL of carretera_tb is
  component CARRETERA
    generic ( ANCHO : positive := 3 );
    port (
      CLK       : in  std_logic;
      RESET_N   : in  std_logic;
      REINICIAR : in  std_logic;
      TICK_PASO : in  std_logic;
      ALEATORIO : in  std_logic_vector(1 downto 0);
      IZQ_LEJOS : out std_logic_vector(2 downto 0);
      IZQ_MEDIO : out std_logic_vector(2 downto 0);
      IZQ_CERCA : out std_logic_vector(2 downto 0)
    );
  end component;

  constant CLK_PERIOD : time := 10 ns;

  -- Valores de ALEATORIO
  constant RECTA_0 : std_logic_vector(1 downto 0) := "00";
  constant IZQUIER : std_logic_vector(1 downto 0) := "01";
  constant DERECHA : std_logic_vector(1 downto 0) := "10";
  constant RECTA_1 : std_logic_vector(1 downto 0) := "11";

  signal clk       : std_logic := '0';
  signal reset_n   : std_logic := '0';
  signal reiniciar : std_logic := '0';
  signal tick_paso : std_logic := '0';
  signal aleatorio : std_logic_vector(1 downto 0) := RECTA_0;
  signal izq_lejos : std_logic_vector(2 downto 0);
  signal izq_medio : std_logic_vector(2 downto 0);
  signal izq_cerca : std_logic_vector(2 downto 0);
  signal fin       : boolean := false;  -- a true para parar el reloj
begin
  uut: CARRETERA
    generic map ( ANCHO => 3 )
    port map (
      CLK       => clk,
      RESET_N   => reset_n,
      REINICIAR => reiniciar,
      TICK_PASO => tick_paso,
      ALEATORIO => aleatorio,
      IZQ_LEJOS => izq_lejos,
      IZQ_MEDIO => izq_medio,
      IZQ_CERCA => izq_cerca
    );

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

    -- Pulso de TICK_PASO de un ciclo con el valor de ALEATORIO indicado, y
    -- despues un ciclo sin paso, para que dos pulsos seguidos no se junten.
    -- Al volver ya ha pasado el flanco de subida, y se puede comprobar.
    procedure pulso_paso (constant valor : in std_logic_vector(1 downto 0)) is
    begin
      aleatorio <= valor;
      tick_paso <= '1';
      esperar_ciclos(1);
      tick_paso <= '0';
      esperar_ciclos(1);
    end procedure;

    -- Compara las tres filas con (lejos, medio, cerca)
    procedure comprobar (constant lejos  : in natural;
                         constant medio  : in natural;
                         constant cerca  : in natural;
                         constant caso   : in string) is
    begin
      assert izq_lejos = std_logic_vector(to_unsigned(lejos, 3)) and
             izq_medio = std_logic_vector(to_unsigned(medio, 3)) and
             izq_cerca = std_logic_vector(to_unsigned(cerca, 3))
        report caso & ": se esperaba (" &
               integer'image(lejos) & ", " &
               integer'image(medio) & ", " &
               integer'image(cerca) & ") y sale (" &
               integer'image(to_integer(unsigned(izq_lejos))) & ", " &
               integer'image(to_integer(unsigned(izq_medio))) & ", " &
               integer'image(to_integer(unsigned(izq_cerca))) & ")"
        severity failure;
    end procedure;
  begin
    -- reset: con RESET_N = '0' la carretera esta recta en 2, aunque llegue TICK_PASO
    aleatorio <= DERECHA;
    tick_paso <= '1';
    esperar_ciclos(3);
    comprobar(2, 2, 2, "reset");
    tick_paso <= '0';
    reset_n   <= '1';
    esperar_ciclos(1);
    comprobar(2, 2, 2, "reset (al soltarlo)");

    -- sin_paso: sin TICK_PASO no se mueve, aunque ALEATORIO pida girar
    aleatorio <= DERECHA;
    esperar_ciclos(10);
    comprobar(2, 2, 2, "sin_paso");

    -- derecha: lejos no pasa de IZQ_MAX = 4
    pulso_paso(DERECHA);
    comprobar(3, 2, 2, "derecha 1");
    pulso_paso(DERECHA);
    comprobar(4, 3, 2, "derecha 2");
    pulso_paso(DERECHA);
    comprobar(4, 4, 3, "derecha 3 (tope IZQ_MAX)");

    -- recta: con "00" y con "11" la fila nueva repite lejos
    pulso_paso(RECTA_0);
    comprobar(4, 4, 4, "recta con 00");
    pulso_paso(RECTA_1);
    comprobar(4, 4, 4, "recta con 11");

    -- izquierda: lejos no baja de IZQ_MIN = 1
    pulso_paso(IZQUIER);
    comprobar(3, 4, 4, "izquierda 1");
    pulso_paso(IZQUIER);
    comprobar(2, 3, 4, "izquierda 2");
    pulso_paso(IZQUIER);
    comprobar(1, 2, 3, "izquierda 3");
    pulso_paso(IZQUIER);
    comprobar(1, 1, 2, "izquierda 4 (tope IZQ_MIN)");

    -- reiniciar_gana: REINICIAR y TICK_PASO en el mismo ciclo, gana REINICIAR
    reiniciar <= '1';
    pulso_paso(DERECHA);
    reiniciar <= '0';
    comprobar(2, 2, 2, "reiniciar_gana");

    -- reiniciar_nivel: mientras REINICIAR = '1', los pasos no mueven la carretera
    reiniciar <= '1';
    for i in 1 to 3 loop
      pulso_paso(DERECHA);
      comprobar(2, 2, 2, "reiniciar_nivel");
    end loop;
    reiniciar <= '0';

    report "CARRETERA: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
