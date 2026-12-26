-- Testbench del LFSR de 16 bits
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity lfsr_tb is
end lfsr_tb;

architecture tb of lfsr_tb is

  component LFSR
    port (
      CLK       : in  std_logic;
      RESET_N   : in  std_logic;
      ALEATORIO : out std_logic_vector(1 downto 0)
    );
  end component;

  constant CLK_PERIOD : time := 10 ns;

  signal clk       : std_logic := '0';
  signal reset_n   : std_logic := '1';  -- sin reset desde el principio (caso arranque)
  signal aleatorio : std_logic_vector(1 downto 0);
  signal fin       : boolean := false;

  -- Valores esperados de ALEATORIO tras cada flanco de subida al soltar el reset
  type t_esperados is array (1 to 7) of std_logic_vector(1 downto 0);
  constant ESPERADOS : t_esperados := ("11", "11", "11", "10", "00", "01", "10");

begin

  uut : LFSR
    port map (
      CLK       => clk,
      RESET_N   => reset_n,
      ALEATORIO => aleatorio
    );

  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';

  estimulos : process
    variable visto00, visto01, visto10, visto11 : boolean := false;
  begin
    -- arranque: sin reset, r tiene que empezar en x"ACE1"
    wait for 1 ns;
    assert aleatorio = "01"
      report "arranque: ALEATORIO deberia valer 01 sin reset" severity failure;
    wait until rising_edge(clk);
    wait for 1 ns;
    assert aleatorio = "11"
      report "arranque: ALEATORIO deberia valer 11 tras el primer flanco" severity failure;

    -- reset: la semilla x"ACE1" acaba en 01
    wait until falling_edge(clk);
    reset_n <= '0';
    wait for 1 ns;
    assert aleatorio = "01"
      report "reset: ALEATORIO deberia valer 01" severity failure;

    -- secuencia: se suelta el reset en un flanco de bajada
    wait until falling_edge(clk);
    reset_n <= '1';
    for i in ESPERADOS'range loop
      wait until rising_edge(clk);
      wait for 1 ns;
      assert aleatorio = ESPERADOS(i)
        report "secuencia: valor incorrecto de ALEATORIO" severity failure;
    end loop;

    -- cubre_todo: en 200 ciclos salen los cuatro valores
    for i in 1 to 200 loop
      wait until rising_edge(clk);
      wait for 1 ns;
      case aleatorio is
        when "00"   => visto00 := true;
        when "01"   => visto01 := true;
        when "10"   => visto10 := true;
        when "11"   => visto11 := true;
        when others => null;
      end case;
    end loop;
    assert visto00 and visto01 and visto10 and visto11
      report "cubre_todo: no han salido los cuatro valores" severity failure;

    -- reset_otra_vez: el reset es asincrono, no espera al reloj
    -- se espera a un ciclo en el que ALEATORIO no valga 01, para que la prueba sirva
    loop
      wait until rising_edge(clk);
      wait for 2 ns;
      exit when aleatorio /= "01";
    end loop;
    reset_n <= '0';
    wait for 1 ns;
    assert aleatorio = "01"
      report "reset_otra_vez: el reset no es asincrono" severity failure;

    report "LFSR: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;

end tb;
