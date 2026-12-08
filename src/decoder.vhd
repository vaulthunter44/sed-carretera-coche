LIBRARY ieee;
USE ieee.std_logic_1164.ALL;

-- Decodificador BCD a 7 segmentos (de la practica 2). Salida activa a nivel
-- bajo, con el orden led(6)=a ... led(0)=g. Del 10 al 15 muestra un guion (g).
-- Unico cambio respecto a la P2: se quitan std_logic_arith y std_logic_unsigned,
-- que no se usaban y no son librerias estandar.
ENTITY decoder IS
	PORT (
		code : IN  std_logic_vector(3 DOWNTO 0);
		led  : OUT std_logic_vector(6 DOWNTO 0)
	);
END ENTITY decoder;

ARCHITECTURE dataflow OF decoder IS
BEGIN
	WITH code SELECT
		led <= "0000001" WHEN "0000",
		       "1001111" WHEN "0001",
		       "0010010" WHEN "0010",
		       "0000110" WHEN "0011",
		       "1001100" WHEN "0100",
		       "0100100" WHEN "0101",
		       "0100000" WHEN "0110",
		       "0001111" WHEN "0111",
		       "0000000" WHEN "1000",
		       "0000100" WHEN "1001",
		       "1111110" WHEN others;
END ARCHITECTURE dataflow;
