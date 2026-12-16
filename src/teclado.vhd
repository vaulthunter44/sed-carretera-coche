library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Teclado USB. La placa lleva un microcontrolador que convierte el teclado
-- USB a protocolo PS/2, asi que aqui solo llegan dos lineas: PS2_CLK y
-- PS2_DATA. Cada tecla manda tramas de 11 bits que se leen al bajar PS2_CLK:
--   inicio ('0') | 8 datos, del bit 0 al 7 | paridad impar | parada ('1')
-- Codigos (set 2): flecha izquierda E0 6B, flecha derecha E0 74, Enter 5A y
-- espacio 29. Al soltar llega F0 delante del codigo (E0 F0 6B en las flechas).
-- Da un pulso de un ciclo por pulsacion, como los botones: si la tecla se
-- mantiene, el teclado repite el codigo, pero no sale otro pulso hasta soltarla.
-- PS2_CLK pasa por un filtro: un pico mas corto que CICLOS_FILTRO no cuenta
-- como flanco, porque un bit de mas desalinearia todas las tramas siguientes.
entity TECLADO is
  generic ( TIMEOUT_CICLOS : positive := 200_000 );  -- 2 ms sin bits: se descarta la trama
  port (
    CLK      : in  std_logic;
    RESET_N  : in  std_logic;   -- activo a nivel bajo, asincrono
    PS2_CLK  : in  std_logic;   -- del conversor USB a PS/2 de la placa
    PS2_DATA : in  std_logic;
    K_IZQ    : out std_logic;   -- pulso al pulsar la flecha izquierda
    K_DER    : out std_logic;   -- pulso al pulsar la flecha derecha
    K_INI    : out std_logic    -- pulso al pulsar Enter o espacio
  );
end TECLADO;

architecture behavioral of TECLADO is
  component SYNCHRNZR
    port (
      CLK      : in  std_logic;
      ASYNC_IN : in  std_logic;
      SYNC_OUT : out std_logic
    );
  end component;

  -- Ciclos que tiene que durar un nivel de PS2_CLK para aceptarlo (200 ns,
  -- como el ejemplo de teclado de Digilent). Un bit PS/2 dura 60-100 us.
  constant CICLOS_FILTRO : positive := 20;

  -- Lineas PS/2 sincronizadas
  signal clk_sync, data_sync : std_logic;

  -- Filtro de PS2_CLK. clk_filt empieza a '1' (reposo) para que el arranque
  -- no parezca un flanco de bajada.
  signal clk_filt      : std_logic := '1';
  signal cuenta_filtro : natural range 0 to CICLOS_FILTRO - 1 := 0;
  signal bajada        : std_logic := '0';  -- pulso: flanco de bajada de clk_filt

  -- Receptor de tramas
  signal trama      : std_logic_vector(10 downto 0) := (others => '0');
  signal n_bits     : natural range 0 to 10 := 0;                  -- bits ya leidos
  signal espera     : natural range 0 to TIMEOUT_CICLOS - 1 := 0;  -- ciclos sin bit
  signal byte_listo : std_logic := '0';                            -- pulso: byte_rx nuevo
  signal byte_rx    : std_logic_vector(7 downto 0) := (others => '0');

  -- Decodificador de teclas
  signal extendido   : std_logic := '0';  -- ha llegado un E0
  signal soltando    : std_logic := '0';  -- ha llegado un F0
  signal izq_pulsada : std_logic := '0';
  signal der_pulsada : std_logic := '0';
  signal ini_pulsada : std_logic := '0';
  signal k_izq_r, k_der_r, k_ini_r : std_logic := '0';

  -- '1' si el numero de unos es impar (en VHDL-93 no hay xor de un vector)
  function impar (v : std_logic_vector) return boolean is
    variable p : std_logic := '0';
  begin
    for i in v'range loop
      p := p xor v(i);
    end loop;
    return p = '1';
  end function;
begin
  sincr_clk: SYNCHRNZR port map (
    CLK      => CLK,
    ASYNC_IN => PS2_CLK,
    SYNC_OUT => clk_sync
  );

  sincr_data: SYNCHRNZR port map (
    CLK      => CLK,
    ASYNC_IN => PS2_DATA,
    SYNC_OUT => data_sync
  );

  -- Filtro: clk_filt solo cambia cuando clk_sync lleva CICLOS_FILTRO ciclos
  -- seguidos con el otro valor. Al cambiar de '1' a '0' sale el pulso bajada.
  -- PS2_DATA no hace falta filtrarlo: no cambia mientras PS2_CLK esta a '0'.
  filtro: process (RESET_N, CLK)
  begin
    if RESET_N = '0' then
      clk_filt      <= '1';
      cuenta_filtro <= 0;
      bajada        <= '0';
    elsif rising_edge(CLK) then
      bajada <= '0';
      if clk_sync = clk_filt then
        cuenta_filtro <= 0;
      elsif cuenta_filtro = CICLOS_FILTRO - 1 then
        cuenta_filtro <= 0;
        clk_filt      <= clk_sync;
        if clk_sync = '0' then
          bajada <= '1';
        end if;
      else
        cuenta_filtro <= cuenta_filtro + 1;
      end if;
    end if;
  end process;

  -- Receptor: en cada flanco de bajada de PS2_CLK entra un bit por arriba del
  -- registro, asi que al llegar el bit 11 el de inicio queda en trama(0) y el
  -- de parada en trama(10). Si una trama se queda a medias durante
  -- TIMEOUT_CICLOS, se descarta y se espera otra desde el principio.
  receptor: process (RESET_N, CLK)
    variable t : std_logic_vector(10 downto 0);
  begin
    if RESET_N = '0' then
      trama      <= (others => '0');
      n_bits     <= 0;
      espera     <= 0;
      byte_listo <= '0';
      byte_rx    <= (others => '0');
    elsif rising_edge(CLK) then
      byte_listo <= '0';
      if bajada = '1' then                           -- flanco de bajada de PS2_CLK
        espera <= 0;
        t      := data_sync & trama(10 downto 1);
        trama  <= t;
        if n_bits = 10 then                          -- era el bit 11
          n_bits <= 0;
          -- inicio = '0', parada = '1' y datos + paridad con un numero impar de unos
          if t(0) = '0' and t(10) = '1' and impar(t(9 downto 1)) then
            byte_rx    <= t(8 downto 1);
            byte_listo <= '1';
          end if;
        else
          n_bits <= n_bits + 1;
        end if;
      elsif n_bits /= 0 then                         -- trama a medias
        if espera = TIMEOUT_CICLOS - 1 then
          n_bits <= 0;
          espera <= 0;
        else
          espera <= espera + 1;
        end if;
      end if;
    end if;
  end process;

  -- Decodificador: E0 y F0 se guardan para el byte siguiente. Con cualquier
  -- otro byte se mira si es una tecla del juego y se olvidan los dos.
  decodificador: process (RESET_N, CLK)
    -- Una tecla del juego: al pulsarla da un pulso solo si no estaba ya
    -- pulsada (asi la repeticion no cuenta); al soltarla se borra
    procedure tecla (signal pulsada : inout std_logic;
                     signal pulso   : out   std_logic) is
    begin
      if soltando = '1' then
        pulsada <= '0';
      elsif pulsada = '0' then
        pulsada <= '1';
        pulso   <= '1';
      end if;
    end procedure;
  begin
    if RESET_N = '0' then
      extendido   <= '0';
      soltando    <= '0';
      izq_pulsada <= '0';
      der_pulsada <= '0';
      ini_pulsada <= '0';
      k_izq_r     <= '0';
      k_der_r     <= '0';
      k_ini_r     <= '0';
    elsif rising_edge(CLK) then
      k_izq_r <= '0';
      k_der_r <= '0';
      k_ini_r <= '0';
      if byte_listo = '1' then
        if byte_rx = x"E0" then
          extendido <= '1';
        elsif byte_rx = x"F0" then
          soltando <= '1';
        else
          extendido <= '0';
          soltando  <= '0';
          if extendido = '1' and byte_rx = x"6B" then        -- flecha izquierda
            tecla(izq_pulsada, k_izq_r);
          elsif extendido = '1' and byte_rx = x"74" then     -- flecha derecha
            tecla(der_pulsada, k_der_r);
          elsif byte_rx = x"5A" or byte_rx = x"29" then      -- Enter o espacio
            tecla(ini_pulsada, k_ini_r);
          end if;
        end if;
      end if;
    end if;
  end process;

  K_IZQ <= k_izq_r;
  K_DER <= k_der_r;
  K_INI <= k_ini_r;
end behavioral;
