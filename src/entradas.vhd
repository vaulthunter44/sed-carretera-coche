library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Entradas: limpia los tres botones del juego. Cada boton pasa por la misma
-- cadena que en la practica 3: SYNCHRNZR -> DEBOUNCER -> EDGEDTCTR, y sale
-- un pulso de un solo ciclo al pulsar.
-- Para no repetir codigo, los botones se juntan en un vector y un
-- for ... generate crea las tres cadenas iguales.
ENTITY ENTRADAS IS
  GENERIC ( N_ANTIRREBOTE : positive := 1_000_000 );  -- 10 ms a 100 MHz
  PORT (
    CLK     : IN  std_logic;
    BTN_IZQ : IN  std_logic;   -- BTNL, activo a nivel alto
    BTN_DER : IN  std_logic;   -- BTNR
    BTN_INI : IN  std_logic;   -- BTNC
    P_IZQ   : OUT std_logic;   -- pulso al pulsar BTNL
    P_DER   : OUT std_logic;   -- pulso al pulsar BTNR
    P_INI   : OUT std_logic    -- pulso al pulsar BTNC
  );
END ENTRADAS;

ARCHITECTURE structural OF ENTRADAS IS
  COMPONENT SYNCHRNZR
    PORT (
      CLK      : IN  std_logic;
      ASYNC_IN : IN  std_logic;
      SYNC_OUT : OUT std_logic
    );
  END COMPONENT;

  COMPONENT DEBOUNCER
    GENERIC ( N_CICLOS : positive );
    PORT (
      CLK     : IN  std_logic;
      SYNC_IN : IN  std_logic;
      DEB_OUT : OUT std_logic
    );
  END COMPONENT;

  COMPONENT EDGEDTCTR
    PORT (
      CLK     : IN  std_logic;
      SYNC_IN : IN  std_logic;
      EDGE    : OUT std_logic
    );
  END COMPONENT;

  -- Un bit por boton: (0) = izquierda, (1) = derecha, (2) = inicio
  SIGNAL btn      : std_logic_vector(2 DOWNTO 0);  -- botones tal cual llegan
  SIGNAL sync_out : std_logic_vector(2 DOWNTO 0);  -- botones sincronizados
  SIGNAL deb_out  : std_logic_vector(2 DOWNTO 0);  -- botones sin rebotes
  SIGNAL edge     : std_logic_vector(2 DOWNTO 0);  -- pulso de un ciclo al pulsar
BEGIN
  btn <= BTN_INI & BTN_DER & BTN_IZQ;

  -- Una cadena sincronizador -> antirrebote -> detector de flanco por boton
  cadenas: FOR i IN 0 TO 2 GENERATE
    Inst_synchrnzr: SYNCHRNZR PORT MAP (
      CLK      => CLK,
      ASYNC_IN => btn(i),
      SYNC_OUT => sync_out(i)
    );

    Inst_debouncer: DEBOUNCER
      GENERIC MAP ( N_CICLOS => N_ANTIRREBOTE )
      PORT MAP (
        CLK     => CLK,
        SYNC_IN => sync_out(i),
        DEB_OUT => deb_out(i)
      );

    Inst_edgedtctr: EDGEDTCTR PORT MAP (
      CLK     => CLK,
      SYNC_IN => deb_out(i),
      EDGE    => edge(i)
    );
  END GENERATE;

  P_IZQ <= edge(0);
  P_DER <= edge(1);
  P_INI <= edge(2);
END structural;
