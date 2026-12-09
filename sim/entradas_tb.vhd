library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Banco de pruebas de ENTRADAS. Usa N_ANTIRREBOTE = 4 en vez de 1_000_000,
-- para que la simulacion sea corta. Un proceso aparte cuenta los pulsos de
-- cada salida y comprueba que cada pulso dura un solo ciclo.
entity entradas_tb is
end entradas_tb;

architecture BEHAVIORAL of entradas_tb is
  component ENTRADAS
    generic ( N_ANTIRREBOTE : positive );
    port (
      CLK     : in  std_logic;
      BTN_IZQ : in  std_logic;
      BTN_DER : in  std_logic;
      BTN_INI : in  std_logic;
      P_IZQ   : out std_logic;
      P_DER   : out std_logic;
      P_INI   : out std_logic
    );
  end component;

  constant CLK_PERIOD : time := 10 ns;
  constant N          : positive := 4;

  signal clk     : std_logic := '0';
  signal btn_izq : std_logic := '0';
  signal btn_der : std_logic := '0';
  signal btn_ini : std_logic := '0';
  signal p_izq   : std_logic;
  signal p_der   : std_logic;
  signal p_ini   : std_logic;
  signal fin     : boolean := false;  -- a true para parar el reloj

  -- Pulsos contados en cada salida desde el principio
  signal n_izq : natural := 0;
  signal n_der : natural := 0;
  signal n_ini : natural := 0;
begin
  uut: ENTRADAS
    generic map ( N_ANTIRREBOTE => N )
    port map (
      CLK     => clk,
      BTN_IZQ => btn_izq,
      BTN_DER => btn_der,
      BTN_INI => btn_ini,
      P_IZQ   => p_izq,
      P_DER   => p_der,
      P_INI   => p_ini
    );

  -- El reloj se para cuando fin = true, y asi la simulacion termina sola
  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';

  -- Contador de pulsos. Mira las salidas en el flanco de bajada, cuando ya
  -- son estables. Un pulso empieza cuando la salida pasa de 0 a 1.
  contar: process
    variable ant_izq : std_logic := '0';  -- valor en el ciclo anterior
    variable ant_der : std_logic := '0';
    variable ant_ini : std_logic := '0';
  begin
    wait until falling_edge(clk);

    -- ancho: un pulso no puede seguir a 1 en el ciclo siguiente
    assert not (p_izq = '1' and ant_izq = '1')
      report "ancho: un pulso de P_IZQ dura mas de un ciclo."
      severity failure;
    assert not (p_der = '1' and ant_der = '1')
      report "ancho: un pulso de P_DER dura mas de un ciclo."
      severity failure;
    assert not (p_ini = '1' and ant_ini = '1')
      report "ancho: un pulso de P_INI dura mas de un ciclo."
      severity failure;

    if p_izq = '1' and ant_izq = '0' then
      n_izq <= n_izq + 1;
    end if;
    if p_der = '1' and ant_der = '0' then
      n_der <= n_der + 1;
    end if;
    if p_ini = '1' and ant_ini = '0' then
      n_ini <= n_ini + 1;
    end if;

    ant_izq := p_izq;
    ant_der := p_der;
    ant_ini := p_ini;
  end process;

  -- Los estimulos cambian en el flanco de bajada
  tb: process
    procedure esperar_ciclos (constant n_ciclos : in natural) is
    begin
      for i in 1 to n_ciclos loop
        wait until falling_edge(clk);
      end loop;
    end procedure;

    -- Pone un boton a 1 durante n_alto ciclos y despues a 0 durante n_bajo
    procedure pulsar (signal   btn    : out std_logic;
                      constant n_alto : in  natural;
                      constant n_bajo : in  natural) is
    begin
      btn <= '1';
      esperar_ciclos(n_alto);
      btn <= '0';
      esperar_ciclos(n_bajo);
    end procedure;
  begin
    -- reposo: sin pulsar nada no sale ningun pulso
    esperar_ciclos(50);
    assert n_izq = 0 and n_der = 0 and n_ini = 0
      report "reposo: sale un pulso sin pulsar ningun boton."
      severity failure;

    -- pulsar_izq: una pulsacion larga de BTN_IZQ da un solo pulso, y solo
    -- en P_IZQ (mantenerlo pulsado no repite el pulso). El pulso tiene que
    -- llegar mientras el boton sigue pulsado, no al soltarlo.
    btn_izq <= '1';
    esperar_ciclos(30);
    assert n_izq = 1
      report "pulsar_izq: el pulso no llega mientras el boton sigue pulsado."
      severity failure;
    btn_izq <= '0';
    esperar_ciclos(20);
    assert n_izq = 1
      report "pulsar_izq: P_IZQ no da exactamente 1 pulso."
      severity failure;
    assert n_der = 0 and n_ini = 0
      report "pulsar_izq: BTN_IZQ da pulsos en otra salida."
      severity failure;

    -- otra_vez: una segunda pulsacion da un segundo pulso
    pulsar(btn_izq, 30, 20);
    assert n_izq = 2
      report "otra_vez: la segunda pulsacion de BTN_IZQ no da su pulso."
      severity failure;

    -- rebote: un 1 de 2 ciclos (menos que N_ANTIRREBOTE) no da pulso
    pulsar(btn_der, 2, 20);
    assert n_der = 0
      report "rebote: un rebote corto de BTN_DER da pulso."
      severity failure;

    -- pulsar_der: una pulsacion de BTN_DER da un pulso en P_DER
    pulsar(btn_der, 30, 20);
    assert n_der = 1
      report "pulsar_der: P_DER no da exactamente 1 pulso."
      severity failure;
    assert n_izq = 2 and n_ini = 0
      report "pulsar_der: BTN_DER da pulsos en otra salida."
      severity failure;

    -- pulsar_ini: una pulsacion de BTN_INI da un pulso en P_INI
    pulsar(btn_ini, 30, 20);
    assert n_ini = 1
      report "pulsar_ini: P_INI no da exactamente 1 pulso."
      severity failure;
    assert n_izq = 2 and n_der = 1
      report "pulsar_ini: BTN_INI da pulsos en otra salida."
      severity failure;

    report "ENTRADAS: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
