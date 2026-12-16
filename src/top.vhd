library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- TOP del juego Carretera Coche. Es estructural: solo conecta los bloques
-- segun la tabla de la seccion 3 de docs/diseno.md.
--   ENTRADAS     -> pulsos de BTNL, BTNR y BTNC
--   TECLADO      -> pulsos de las flechas, Enter y espacio (teclado USB)
--   FSM_JUEGO    -> estado, vidas y pausa (ESPERA, JUEGO, PAUSA, FIN)
--   TEMPORIZADOR -> TICK_PASO (baja la carretera) y TICK_REFR (displays)
--   LFSR         -> giros al azar de la carretera
--   CARRETERA    -> las tres filas de la carretera
--   COCHE        -> carril del coche y choque
--   MARCADOR     -> puntos en BCD
--   PANTALLA     -> multiplexado de los 8 displays
entity TOP is
  generic (
    N_ANTIRREBOTE : positive := 1_000_000;  -- 10 ms a 100 MHz
    CICLOS_MS     : positive := 100_000;    -- ciclos de CLK en 1 ms
    CICLOS_REFR   : positive := 100_000;    -- 1 ms por digito
    CICLOS_PAUSA  : positive := 100_000_000 -- 1 s de pausa al perder una vida
  );
  port (
    CLK        : in  std_logic;
    CPU_RESETN : in  std_logic;                      -- activo a nivel bajo
    BTNL       : in  std_logic;
    BTNR       : in  std_logic;
    BTNC       : in  std_logic;
    SW         : in  std_logic_vector(1 downto 0);   -- velocidad
    PS2_CLK    : in  std_logic;                      -- teclado USB (convertido a PS/2)
    PS2_DATA   : in  std_logic;
    LED        : out std_logic_vector(2 downto 0);   -- vidas que quedan
    AN         : out std_logic_vector(7 downto 0);
    SEG        : out std_logic_vector(6 downto 0);
    DP         : out std_logic
  );
end TOP;

architecture structural of TOP is
  -- Ancho de la carretera, el mismo para CARRETERA, COCHE y PANTALLA
  constant ANCHO : positive := 3;

  component SYNCHRNZR
    port (
      CLK      : in  std_logic;
      ASYNC_IN : in  std_logic;
      SYNC_OUT : out std_logic
    );
  end component;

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

  component TECLADO
    generic ( TIMEOUT_CICLOS : positive := 200_000 );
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

  component TEMPORIZADOR
    generic (
      CICLOS_MS   : positive;
      CICLOS_REFR : positive
    );
    port (
      CLK       : in  std_logic;
      RESET_N   : in  std_logic;
      VELOCIDAD : in  std_logic_vector(1 downto 0);
      EN        : in  std_logic;
      TICK_PASO : out std_logic;
      TICK_REFR : out std_logic
    );
  end component;

  component LFSR
    port (
      CLK       : in  std_logic;
      RESET_N   : in  std_logic;
      ALEATORIO : out std_logic_vector(1 downto 0)
    );
  end component;

  component CARRETERA
    generic ( ANCHO : positive );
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

  component COCHE
    generic ( ANCHO : positive );
    port (
      CLK       : in  std_logic;
      RESET_N   : in  std_logic;
      REINICIAR : in  std_logic;
      EN        : in  std_logic;
      P_IZQ     : in  std_logic;
      P_DER     : in  std_logic;
      IZQ_CERCA : in  std_logic_vector(2 downto 0);
      CARRIL    : out std_logic_vector(2 downto 0);
      CHOQUE    : out std_logic
    );
  end component;

  component MARCADOR
    port (
      CLK       : in  std_logic;
      RESET_N   : in  std_logic;
      REINICIAR : in  std_logic;
      SUMAR     : in  std_logic;
      PUNTOS    : out std_logic_vector(15 downto 0)
    );
  end component;

  component PANTALLA
    generic ( ANCHO : positive );
    port (
      CLK         : in  std_logic;
      RESET_N     : in  std_logic;
      TICK_REFR   : in  std_logic;
      MODO_PUNTOS : in  std_logic;
      IZQ_LEJOS   : in  std_logic_vector(2 downto 0);
      IZQ_MEDIO   : in  std_logic_vector(2 downto 0);
      IZQ_CERCA   : in  std_logic_vector(2 downto 0);
      CARRIL      : in  std_logic_vector(2 downto 0);
      PUNTOS      : in  std_logic_vector(15 downto 0);
      AN          : out std_logic_vector(7 downto 0);
      SEG         : out std_logic_vector(6 downto 0);
      DP          : out std_logic
    );
  end component;

  -- Pulsos de los botones y del teclado, y los dos juntos
  signal p_izq, p_der, p_ini                   : std_logic;
  signal k_izq, k_der, k_ini                   : std_logic;
  signal p_izq_total, p_der_total, p_ini_total : std_logic;
  -- Interruptores sincronizados
  signal sw_sync : std_logic_vector(1 downto 0);
  -- Salidas de la FSM
  signal reiniciar, reaparecer, en_juego, modo_puntos : std_logic;
  -- Carretera recta y coche al centro: al empezar y al perder una vida
  signal reiniciar_pista : std_logic;
  -- Ticks del temporizador
  signal tick_paso, tick_refr : std_logic;
  -- Carretera y coche
  signal aleatorio                       : std_logic_vector(1 downto 0);
  signal izq_lejos, izq_medio, izq_cerca : std_logic_vector(2 downto 0);
  signal carril                          : std_logic_vector(2 downto 0);
  signal choque                          : std_logic;
  -- Puntos en BCD
  signal puntos : std_logic_vector(15 downto 0);
begin
  Inst_entradas: ENTRADAS
    generic map ( N_ANTIRREBOTE => N_ANTIRREBOTE )
    port map (
      CLK     => CLK,
      BTN_IZQ => BTNL,
      BTN_DER => BTNR,
      BTN_INI => BTNC,
      P_IZQ   => p_izq,
      P_DER   => p_der,
      P_INI   => p_ini
    );

  Inst_teclado: TECLADO port map (
    CLK      => CLK,
    RESET_N  => CPU_RESETN,
    PS2_CLK  => PS2_CLK,
    PS2_DATA => PS2_DATA,
    K_IZQ    => k_izq,
    K_DER    => k_der,
    K_INI    => k_ini
  );

  -- Los botones y el teclado funcionan a la vez
  p_izq_total <= p_izq or k_izq;
  p_der_total <= p_der or k_der;
  p_ini_total <= p_ini or k_ini;

  -- Los interruptores tambien son asincronos: un sincronizador para cada uno
  sincr_sw: for i in 0 to 1 generate
    Inst_synchrnzr: SYNCHRNZR port map (
      CLK      => CLK,
      ASYNC_IN => SW(i),
      SYNC_OUT => sw_sync(i)
    );
  end generate;

  Inst_fsm_juego: FSM_JUEGO
    generic map ( CICLOS_PAUSA => CICLOS_PAUSA )
    port map (
      CLK         => CLK,
      RESET_N     => CPU_RESETN,
      P_INI       => p_ini_total,
      CHOQUE      => choque,
      REINICIAR   => reiniciar,
      REAPARECER  => reaparecer,
      EN_JUEGO    => en_juego,
      MODO_PUNTOS => modo_puntos,
      LED_VIDAS   => LED
    );

  -- CARRETERA y COCHE vuelven a su posicion inicial al empezar (REINICIAR) y
  -- al perder una vida (REAPARECER). MARCADOR y TEMPORIZADOR solo reciben
  -- REINICIAR: asi los puntos y la velocidad se mantienen tras la pausa.
  -- En VHDL-93 un port map no admite expresiones, por eso va en una senal.
  reiniciar_pista <= reiniciar or reaparecer;

  Inst_temporizador: TEMPORIZADOR
    generic map (
      CICLOS_MS   => CICLOS_MS,
      CICLOS_REFR => CICLOS_REFR
    )
    port map (
      CLK       => CLK,
      RESET_N   => CPU_RESETN,
      VELOCIDAD => sw_sync,
      EN        => en_juego,
      TICK_PASO => tick_paso,
      TICK_REFR => tick_refr
    );

  Inst_lfsr: LFSR port map (
    CLK       => CLK,
    RESET_N   => CPU_RESETN,
    ALEATORIO => aleatorio
  );

  Inst_carretera: CARRETERA
    generic map ( ANCHO => ANCHO )
    port map (
      CLK       => CLK,
      RESET_N   => CPU_RESETN,
      REINICIAR => reiniciar_pista,
      TICK_PASO => tick_paso,
      ALEATORIO => aleatorio,
      IZQ_LEJOS => izq_lejos,
      IZQ_MEDIO => izq_medio,
      IZQ_CERCA => izq_cerca
    );

  Inst_coche: COCHE
    generic map ( ANCHO => ANCHO )
    port map (
      CLK       => CLK,
      RESET_N   => CPU_RESETN,
      REINICIAR => reiniciar_pista,
      EN        => en_juego,
      P_IZQ     => p_izq_total,
      P_DER     => p_der_total,
      IZQ_CERCA => izq_cerca,
      CARRIL    => carril,
      CHOQUE    => choque
    );

  -- TICK_PASO solo llega en JUEGO, asi que SUMAR va directo a tick_paso
  Inst_marcador: MARCADOR port map (
    CLK       => CLK,
    RESET_N   => CPU_RESETN,
    REINICIAR => reiniciar,
    SUMAR     => tick_paso,
    PUNTOS    => puntos
  );

  Inst_pantalla: PANTALLA
    generic map ( ANCHO => ANCHO )
    port map (
      CLK         => CLK,
      RESET_N     => CPU_RESETN,
      TICK_REFR   => tick_refr,
      MODO_PUNTOS => modo_puntos,
      IZQ_LEJOS   => izq_lejos,
      IZQ_MEDIO   => izq_medio,
      IZQ_CERCA   => izq_cerca,
      CARRIL      => carril,
      PUNTOS      => puntos,
      AN          => AN,
      SEG         => SEG,
      DP          => DP
    );
end structural;
