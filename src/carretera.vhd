library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Carretera de tres filas (lejos, medio y cerca). Cada fila se guarda como IZQ,
-- el primer carril de asfalto por la izquierda. Con cada TICK_PASO la carretera
-- baja una fila y por arriba entra una fila nueva, que gira segun ALEATORIO.
entity CARRETERA is
  generic ( ANCHO : positive := 3 );
  port (
    CLK       : in  std_logic;
    RESET_N   : in  std_logic;
    REINICIAR : in  std_logic;                      -- nivel: carretera recta inicial
    TICK_PASO : in  std_logic;                      -- pulso: baja una fila
    ALEATORIO : in  std_logic_vector(1 downto 0);
    IZQ_LEJOS : out std_logic_vector(2 downto 0);
    IZQ_MEDIO : out std_logic_vector(2 downto 0);
    IZQ_CERCA : out std_logic_vector(2 downto 0)
  );
end CARRETERA;

architecture behavioral of CARRETERA is
  constant IZQ_MIN    : natural := 1;          -- el borde izquierdo queda en el carril 0
  constant IZQ_MAX    : natural := 7 - ANCHO;  -- el borde derecho queda en el carril 7
  constant IZQ_INICIO : natural := 2;          -- carretera recta del principio

  -- Valor inicial = valor de reset, para que funcione sin pulsar CPU_RESET
  signal lejos : natural range 0 to 7 := IZQ_INICIO;
  signal medio : natural range 0 to 7 := IZQ_INICIO;
  signal cerca : natural range 0 to 7 := IZQ_INICIO;
  signal nueva : natural range 0 to 7;
begin

  -- Fila nueva: "01" gira a la izquierda, "10" a la derecha y "00" o "11" sigue
  -- recta. Si se saldria de IZQ_MIN .. IZQ_MAX, se queda igual.
  fila_nueva: process (lejos, ALEATORIO)
  begin
    nueva <= lejos;
    if ALEATORIO = "01" and lejos > IZQ_MIN then
      nueva <= lejos - 1;
    elsif ALEATORIO = "10" and lejos < IZQ_MAX then
      nueva <= lejos + 1;
    end if;
  end process;

  -- Registro de las tres filas. REINICIAR tiene prioridad sobre TICK_PASO.
  filas: process (CLK, RESET_N)
  begin
    if RESET_N = '0' then
      lejos <= IZQ_INICIO;
      medio <= IZQ_INICIO;
      cerca <= IZQ_INICIO;
    elsif rising_edge(CLK) then
      if REINICIAR = '1' then
        lejos <= IZQ_INICIO;
        medio <= IZQ_INICIO;
        cerca <= IZQ_INICIO;
      elsif TICK_PASO = '1' then
        cerca <= medio;
        medio <= lejos;
        lejos <= nueva;
      end if;
    end if;
  end process;

  IZQ_LEJOS <= std_logic_vector(to_unsigned(lejos, 3));
  IZQ_MEDIO <= std_logic_vector(to_unsigned(medio, 3));
  IZQ_CERCA <= std_logic_vector(to_unsigned(cerca, 3));

end behavioral;
