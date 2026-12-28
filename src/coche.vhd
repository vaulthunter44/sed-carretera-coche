library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Coche: guarda el carril (0..7) y lo mueve con los pulsos de los botones.
-- CHOQUE vale '1' si el coche esta fuera del asfalto de la fila de cerca.
entity COCHE is
  generic ( ANCHO : positive := 3 );
  port (
    CLK       : in  std_logic;
    RESET_N   : in  std_logic;
    REINICIAR : in  std_logic;                      -- nivel: coche en el carril 3
    EN        : in  std_logic;                      -- solo se mueve si vale '1'
    P_IZQ     : in  std_logic;                      -- pulso: un carril a la izquierda
    P_DER     : in  std_logic;                      -- pulso: un carril a la derecha
    IZQ_CERCA : in  std_logic_vector(2 downto 0);
    CARRIL    : out std_logic_vector(2 downto 0);
    CHOQUE    : out std_logic
  );
end COCHE;

architecture behavioral of COCHE is
  constant CARRIL_MIN    : natural := 0;
  constant CARRIL_MAX    : natural := 7;
  constant CARRIL_INICIO : natural := 3;

  -- Valor inicial = valor de reset, para que funcione sin pulsar CPU_RESET
  signal carril_i : natural range 0 to 7 := CARRIL_INICIO;
  signal izq      : natural range 0 to 7;
begin

  -- Registro del carril. REINICIAR tiene prioridad sobre los botones.
  posicion: process (CLK, RESET_N)
  begin
    if RESET_N = '0' then
      carril_i <= CARRIL_INICIO;
    elsif rising_edge(CLK) then
      if REINICIAR = '1' then
        carril_i <= CARRIL_INICIO;
      elsif EN = '1' then
        -- Si llegan los dos pulsos a la vez, el coche no se mueve
        if P_IZQ = '1' and P_DER = '0' and carril_i > CARRIL_MIN then
          carril_i <= carril_i - 1;
        elsif P_DER = '1' and P_IZQ = '0' and carril_i < CARRIL_MAX then
          carril_i <= carril_i + 1;
        end if;
      end if;
    end if;
  end process;

  -- Choque (combinacional, no depende de EN). Se calcula con enteros para que
  -- izq + ANCHO - 1 no se desborde en 3 bits.
  izq    <= to_integer(unsigned(IZQ_CERCA));
  CHOQUE <= '1' when carril_i < izq or carril_i > izq + ANCHO - 1 else '0';

  CARRIL <= std_logic_vector(to_unsigned(carril_i, 3));

end behavioral;
