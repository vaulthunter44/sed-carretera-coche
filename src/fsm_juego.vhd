library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Maquina de estados del juego (Moore, 3 procesos como en la practica 3):
--   ESPERA --P_INI--> JUEGO --CHOQUE--> FIN --P_INI--> ESPERA
-- En ESPERA la carretera y el coche estan en su posicion inicial
-- (REINICIAR = '1'). En JUEGO corre el tiempo y el coche se mueve. En FIN la
-- pantalla muestra los puntos. Un P_INI durante JUEGO se ignora.
entity FSM_JUEGO is
  port (
    CLK         : in  std_logic;
    RESET_N     : in  std_logic;                     -- activo a nivel bajo, asincrono
    P_INI       : in  std_logic;                     -- pulso de BTNC
    CHOQUE      : in  std_logic;
    REINICIAR   : out std_logic;
    EN_JUEGO    : out std_logic;
    MODO_PUNTOS : out std_logic;
    LED_ESTADO  : out std_logic_vector(2 downto 0)   -- (0)=ESPERA (1)=JUEGO (2)=FIN
  );
end FSM_JUEGO;

architecture behavioral of FSM_JUEGO is
  type ESTADOS is (ESPERA, JUEGO, FIN);
  signal current_state : ESTADOS := ESPERA;  -- valor inicial = valor de reset
  signal next_state    : ESTADOS;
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

  -- Decodificador de estado siguiente
  nextstate_decod: process (P_INI, CHOQUE, current_state)
  begin
    next_state <= current_state;
    case current_state is
      when ESPERA =>
        if P_INI = '1' then
          next_state <= JUEGO;
        end if;
      when JUEGO =>                    -- aqui P_INI no hace nada
        if CHOQUE = '1' then
          next_state <= FIN;
        end if;
      when FIN =>
        if P_INI = '1' then
          next_state <= ESPERA;
        end if;
      when others =>
        next_state <= ESPERA;
    end case;
  end process;

  -- Decodificador de salidas (solo depende del estado: Moore)
  output_decod: process (current_state)
  begin
    REINICIAR   <= '0';
    EN_JUEGO    <= '0';
    MODO_PUNTOS <= '0';
    LED_ESTADO  <= (others => '0');
    case current_state is
      when ESPERA =>
        REINICIAR     <= '1';
        LED_ESTADO(0) <= '1';
      when JUEGO =>
        EN_JUEGO      <= '1';
        LED_ESTADO(1) <= '1';
      when FIN =>
        MODO_PUNTOS   <= '1';
        LED_ESTADO(2) <= '1';
      when others =>
        null;
    end case;
  end process;
end behavioral;
