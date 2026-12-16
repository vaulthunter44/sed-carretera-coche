library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Banco de pruebas de TECLADO. El testbench hace de teclado: genera tramas
-- PS/2 de 11 bits (inicio, 8 datos empezando por el bit 0, paridad impar y
-- parada) con un reloj PS/2 mucho mas rapido que el real para acortar la
-- simulacion. Un proceso aparte cuenta los pulsos de cada salida.
entity teclado_tb is
end teclado_tb;

architecture BEHAVIORAL of teclado_tb is
  component TECLADO
    generic ( TIMEOUT_CICLOS : positive );
    port (
      CLK      : in  std_logic;
      RESET_N  : in  std_logic;
      PS2_CLK  : in  std_logic;
      PS2_DATA : in  std_logic;
      K_IZQ    : out std_logic;
      K_DER    : out std_logic;
      K_INI    : out std_logic
    );
  end component;

  constant CLK_PERIOD : time     := 10 ns;
  constant TIMEOUT    : positive := 200;  -- ciclos sin bit para descartar una trama
  constant MEDIO_BIT  : positive := 40;   -- ciclos con PS2_CLK a 1 y luego a 0
                                          -- (mas que el filtro de 20 de TECLADO)

  -- Codigos del set 2 que se usan
  constant E0      : std_logic_vector(7 downto 0) := x"E0";  -- tecla extendida
  constant F0      : std_logic_vector(7 downto 0) := x"F0";  -- se suelta la tecla
  constant IZQ     : std_logic_vector(7 downto 0) := x"6B";  -- flecha izquierda (con E0)
  constant DER     : std_logic_vector(7 downto 0) := x"74";  -- flecha derecha (con E0)
  constant ENTER   : std_logic_vector(7 downto 0) := x"5A";
  constant ESPACIO : std_logic_vector(7 downto 0) := x"29";
  constant LETRA   : std_logic_vector(7 downto 0) := x"1C";  -- la A

  signal clk      : std_logic := '0';
  signal reset_n  : std_logic := '0';
  signal ps2_clk  : std_logic := '1';  -- lineas en reposo
  signal ps2_data : std_logic := '1';
  signal k_izq    : std_logic;
  signal k_der    : std_logic;
  signal k_ini    : std_logic;
  signal fin      : boolean := false;  -- a true para parar el reloj

  -- Pulsos contados en cada salida desde el principio
  signal n_izq : natural := 0;
  signal n_der : natural := 0;
  signal n_ini : natural := 0;

  -- Bit de paridad impar: con el, el numero de unos de los 9 bits es impar
  function paridad_impar (b : std_logic_vector(7 downto 0)) return std_logic is
    variable p : std_logic := '1';
  begin
    for i in b'range loop
      p := p xor b(i);
    end loop;
    return p;
  end function;
begin
  uut: TECLADO
    generic map ( TIMEOUT_CICLOS => TIMEOUT )
    port map (
      CLK      => clk,
      RESET_N  => reset_n,
      PS2_CLK  => ps2_clk,
      PS2_DATA => ps2_data,
      K_IZQ    => k_izq,
      K_DER    => k_der,
      K_INI    => k_ini
    );

  -- El reloj se para cuando fin = true, y asi la simulacion termina sola
  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';

  -- Contador de pulsos, como en entradas_tb. Mira las salidas en el flanco
  -- de bajada y comprueba que cada pulso dura un solo ciclo.
  contar: process
    variable ant_izq : std_logic := '0';  -- valor en el ciclo anterior
    variable ant_der : std_logic := '0';
    variable ant_ini : std_logic := '0';
  begin
    wait until falling_edge(clk);

    assert not (k_izq = '1' and ant_izq = '1')
      report "ancho: un pulso de K_IZQ dura mas de un ciclo."
      severity failure;
    assert not (k_der = '1' and ant_der = '1')
      report "ancho: un pulso de K_DER dura mas de un ciclo."
      severity failure;
    assert not (k_ini = '1' and ant_ini = '1')
      report "ancho: un pulso de K_INI dura mas de un ciclo."
      severity failure;

    if k_izq = '1' and ant_izq = '0' then
      n_izq <= n_izq + 1;
    end if;
    if k_der = '1' and ant_der = '0' then
      n_der <= n_der + 1;
    end if;
    if k_ini = '1' and ant_ini = '0' then
      n_ini <= n_ini + 1;
    end if;

    ant_izq := k_izq;
    ant_der := k_der;
    ant_ini := k_ini;
  end process;

  -- Los estimulos cambian en el flanco de bajada
  tb: process
    procedure esperar_ciclos (constant n : in positive) is
    begin
      for i in 1 to n loop
        wait until falling_edge(clk);
      end loop;
    end procedure;

    -- Un bit: el dato cambia con PS2_CLK a 1 y se lee al bajar PS2_CLK
    procedure enviar_bit (constant b : in std_logic) is
    begin
      ps2_data <= b;
      esperar_ciclos(MEDIO_BIT);
      ps2_clk <= '0';
      esperar_ciclos(MEDIO_BIT);
      ps2_clk <= '1';
    end procedure;

    -- Los n primeros bits de la trama de "b" (11 bits es la trama entera)
    procedure enviar_bits (constant b           : in std_logic_vector(7 downto 0);
                           constant paridad_bien : in boolean;
                           constant n           : in positive) is
      variable trama : std_logic_vector(10 downto 0);
    begin
      trama(0)          := '0';               -- inicio
      trama(8 downto 1) := b;                 -- datos, del bit 0 al 7
      if paridad_bien then
        trama(9) := paridad_impar(b);
      else
        trama(9) := not paridad_impar(b);
      end if;
      trama(10)         := '1';               -- parada
      for i in 0 to n - 1 loop
        enviar_bit(trama(i));
      end loop;
      ps2_data <= '1';                        -- lineas en reposo
      esperar_ciclos(30);
    end procedure;

    -- Un pico de n ciclos a '0' en PS2_CLK, como el que podria dar el ruido
    procedure pico_reloj (constant n : in positive) is
    begin
      ps2_clk <= '0';
      esperar_ciclos(n);
      ps2_clk <= '1';
      esperar_ciclos(5);
    end procedure;

    -- Una trama entera
    procedure enviar_byte (constant b            : in std_logic_vector(7 downto 0);
                           constant paridad_bien : in boolean := true) is
    begin
      enviar_bits(b, paridad_bien, 11);
    end procedure;

    procedure comprobar (constant izq, der, ini : in natural;
                         constant mensaje       : in string) is
    begin
      assert n_izq = izq and n_der = der and n_ini = ini
        report mensaje & " Pulsos (izq, der, ini) = (" & integer'image(n_izq) & ", "
               & integer'image(n_der) & ", " & integer'image(n_ini) & ")."
        severity failure;
    end procedure;
  begin
    -- reposo: sin teclado no sale ningun pulso
    esperar_ciclos(5);
    reset_n <= '1';
    esperar_ciclos(100);
    comprobar(0, 0, 0, "reposo: hay pulsos sin pulsar nada.");

    -- flecha_izq: E0 6B
    enviar_byte(E0); enviar_byte(IZQ);
    comprobar(1, 0, 0, "flecha_izq: la flecha izquierda no da un pulso en K_IZQ.");

    -- soltar_izq: E0 F0 6B no da pulso
    enviar_byte(E0); enviar_byte(F0); enviar_byte(IZQ);
    comprobar(1, 0, 0, "soltar_izq: soltar la flecha da un pulso.");

    -- flecha_der: E0 74 y al soltar E0 F0 74
    enviar_byte(E0); enviar_byte(DER);
    enviar_byte(E0); enviar_byte(F0); enviar_byte(DER);
    comprobar(1, 1, 0, "flecha_der: la flecha derecha no da un pulso en K_DER.");

    -- enter: 5A y al soltar F0 5A
    enviar_byte(ENTER);
    enviar_byte(F0); enviar_byte(ENTER);
    comprobar(1, 1, 1, "enter: Enter no da un pulso en K_INI.");

    -- espacio: 29 y al soltar F0 29
    enviar_byte(ESPACIO);
    enviar_byte(F0); enviar_byte(ESPACIO);
    comprobar(1, 1, 2, "espacio: el espacio no da un pulso en K_INI.");

    -- mantener: la tecla mantenida repite E0 6B, pero sale un solo pulso
    for i in 1 to 3 loop
      enviar_byte(E0); enviar_byte(IZQ);
    end loop;
    enviar_byte(E0); enviar_byte(F0); enviar_byte(IZQ);
    comprobar(2, 1, 2, "mantener: la repeticion de una tecla mantenida da mas de un pulso.");
    enviar_byte(E0); enviar_byte(IZQ);
    enviar_byte(E0); enviar_byte(F0); enviar_byte(IZQ);
    comprobar(3, 1, 2, "mantener: despues de soltarla, otra pulsacion no da pulso.");

    -- otra_tecla: una letra y el 4 del teclado numerico (6B sin E0) no hacen nada
    enviar_byte(LETRA);
    enviar_byte(F0); enviar_byte(LETRA);
    enviar_byte(IZQ);
    enviar_byte(F0); enviar_byte(IZQ);
    comprobar(3, 1, 2, "otra_tecla: una tecla que no es del juego da un pulso.");

    -- paridad_mal: la trama con la paridad mal se descarta, y la siguiente se lee
    enviar_byte(ENTER, false);
    comprobar(3, 1, 2, "paridad_mal: una trama con la paridad mal da un pulso.");
    enviar_byte(ENTER);
    enviar_byte(F0); enviar_byte(ENTER);
    comprobar(3, 1, 3, "paridad_mal: despues de una trama mala no se lee la siguiente.");

    -- timeout: una trama cortada a los 4 bits se descarta al pasar TIMEOUT
    -- ciclos, y la siguiente trama buena se lee bien
    enviar_bits(ENTER, true, 4);
    esperar_ciclos(2 * TIMEOUT);
    enviar_byte(ENTER);
    enviar_byte(F0); enviar_byte(ENTER);
    comprobar(3, 1, 4, "timeout: despues de una trama cortada no se lee la siguiente.");

    -- pico: un pico de 2 ciclos en PS2_CLK entre E0 y 74 no cuenta como bit,
    -- asi que la flecha derecha se lee bien
    enviar_byte(E0); pico_reloj(2); enviar_byte(DER);
    enviar_byte(E0); enviar_byte(F0); enviar_byte(DER);
    comprobar(3, 2, 4, "pico: un pico en PS2_CLK desalinea las tramas.");

    report "TECLADO: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
