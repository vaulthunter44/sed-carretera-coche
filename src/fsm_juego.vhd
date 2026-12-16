library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Maquina de estados del juego con vidas (Moore, 3 procesos como en la practica 3):
--   ESPERA --P_INI--> JUEGO --CHOQUE y quedan vidas--> PAUSA --CICLOS_PAUSA--> JUEGO
--                     JUEGO --CHOQUE con la ultima vida--> FIN --P_INI--> ESPERA
-- Se empieza con 3 vidas y cada choque quita una. En PAUSA la carretera se
-- pone recta y el coche vuelve al centro (REAPARECER = '1'), pero los puntos
-- y la velocidad se mantienen. Un P_INI durante JUEGO o PAUSA se ignora.
-- LED_VIDAS muestra las vidas que quedan: "111", "011", "001" o "000".
entity FSM_JUEGO is
  generic ( CICLOS_PAUSA : positive := 100_000_000 );  -- 1 s a 100 MHz
  port (
    CLK         : in  std_logic;
    RESET_N     : in  std_logic;                     -- activo a nivel bajo, asincrono
    P_INI       : in  std_logic;                     -- pulso: BTNC, Enter o espacio
    CHOQUE      : in  std_logic;
    REINICIAR   : out std_logic;                     -- nivel: partida nueva (puntos y velocidad incluidos)
    REAPARECER  : out std_logic;                     -- nivel: carretera recta y coche al centro
    EN_JUEGO    : out std_logic;
    MODO_PUNTOS : out std_logic;
    LED_VIDAS   : out std_logic_vector(2 downto 0)   -- termometro: "111", "011", "001", "000"
  );
end FSM_JUEGO;

architecture behavioral of FSM_JUEGO is
  type ESTADOS is (ESPERA, JUEGO, PAUSA, FIN);
  signal current_state : ESTADOS := ESPERA;  -- valor inicial = valor de reset
  signal next_state    : ESTADOS;

  signal vidas        : unsigned(1 downto 0) := "11";                -- de 0 a 3
  signal cuenta_pausa : natural range 0 to CICLOS_PAUSA - 1 := 0;  -- ciclos en PAUSA

  -- Vidas en termometro para los LEDs: 3 -> "111", 2 -> "011", 1 -> "001"
  function termometro (v : unsigned(1 downto 0)) return std_logic_vector is
  begin
    case to_integer(v) is
      when 3      => return "111";
      when 2      => return "011";
      when 1      => return "001";
      when others => return "000";
    end case;
  end function;
begin
  -- Registro de estado con reset asincrono, activo a nivel bajo
  state_register: process (RESET_N, CLK)
  begin
    if RESET_N = '0' then
      current_state <= ESPERA;
    elsif rising_edge(CLK) then
      current_state <= next_state;
    end if;
  end process;

  -- Registros de las vidas y de la cuenta de la pausa
  vidas_y_pausa: process (RESET_N, CLK)
  begin
    if RESET_N = '0' then
      vidas        <= "11";
      cuenta_pausa <= 0;
    elsif rising_edge(CLK) then
      -- En ESPERA se recargan las 3 vidas; cada choque en JUEGO quita una
      if current_state = ESPERA then
        vidas <= "11";
      elsif current_state = JUEGO and CHOQUE = '1' then
        vidas <= vidas - 1;
      end if;

      -- Solo cuenta mientras se sigue en PAUSA; al salir vuelve a 0 (asi no
      -- se pasa del rango)
      if current_state = PAUSA and next_state = PAUSA then
        cuenta_pausa <= cuenta_pausa + 1;
      else
        cuenta_pausa <= 0;
      end if;
    end if;
  end process;

  -- Decodificador de estado siguiente
  nextstate_decod: process (P_INI, CHOQUE, current_state, vidas, cuenta_pausa)
  begin
    next_state <= current_state;
    case current_state is
      when ESPERA =>
        if P_INI = '1' then
          next_state <= JUEGO;
        end if;
      when JUEGO =>                    -- aqui P_INI no hace nada
        if CHOQUE = '1' then
          if vidas > 1 then
            next_state <= PAUSA;
          else
            next_state <= FIN;
          end if;
        end if;
      when PAUSA =>                    -- aqui ni P_INI ni CHOQUE hacen nada
        if cuenta_pausa = CICLOS_PAUSA - 1 then
          next_state <= JUEGO;
        end if;
      when FIN =>
        if P_INI = '1' then
          next_state <= ESPERA;
        end if;
      when others =>
        next_state <= ESPERA;
    end case;
  end process;

  -- Decodificador de salidas (solo depende de registros: Moore)
  output_decod: process (current_state, vidas)
  begin
    REINICIAR   <= '0';
    REAPARECER  <= '0';
    EN_JUEGO    <= '0';
    MODO_PUNTOS <= '0';
    LED_VIDAS   <= "000";
    case current_state is
      when ESPERA =>
        REINICIAR  <= '1';
        LED_VIDAS  <= "111";
      when JUEGO =>
        EN_JUEGO   <= '1';
        LED_VIDAS  <= termometro(vidas);
      when PAUSA =>
        REAPARECER <= '1';
        LED_VIDAS  <= termometro(vidas);
      when FIN =>
        MODO_PUNTOS <= '1';
      when others =>
        null;
    end case;
  end process;
end behavioral;
