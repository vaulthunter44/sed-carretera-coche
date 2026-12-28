library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Banco de pruebas de COCHE con ANCHO = 3.
-- Con IZQ_CERCA = 2 el asfalto esta en los carriles 2..4.
entity coche_tb is
end coche_tb;

architecture BEHAVIORAL of coche_tb is
  component COCHE
    generic ( ANCHO : positive := 3 );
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

  constant CLK_PERIOD : time := 10 ns;

  signal clk       : std_logic := '0';
  signal reset_n   : std_logic := '0';
  signal reiniciar : std_logic := '0';
  signal en        : std_logic := '0';
  signal p_izq     : std_logic := '0';
  signal p_der     : std_logic := '0';
  signal izq_cerca : std_logic_vector(2 downto 0) := "010";  -- asfalto en 2..4
  signal carril    : std_logic_vector(2 downto 0);
  signal choque    : std_logic;
  signal fin       : boolean := false;  -- a true para parar el reloj
begin
  uut: COCHE
    generic map ( ANCHO => 3 )
    port map (
      CLK       => clk,
      RESET_N   => reset_n,
      REINICIAR => reiniciar,
      EN        => en,
      P_IZQ     => p_izq,
      P_DER     => p_der,
      IZQ_CERCA => izq_cerca,
      CARRIL    => carril,
      CHOQUE    => choque
    );

  -- El reloj se para cuando fin = true, y asi la simulacion termina sola
  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';

  -- Los estimulos cambian en el flanco de bajada, como en la P3
  tb: process
    procedure esperar_ciclos (constant n : in positive) is
    begin
      for i in 1 to n loop
        wait until falling_edge(clk);
      end loop;
    end procedure;

    -- Pulso de un ciclo en P_IZQ y/o P_DER, como los que da ENTRADAS, y
    -- despues un ciclo sin pulso. Al volver ya se puede comprobar CARRIL.
    procedure pulso (constant izq : in std_logic;
                     constant der : in std_logic) is
    begin
      p_izq <= izq;
      p_der <= der;
      esperar_ciclos(1);
      p_izq <= '0';
      p_der <= '0';
      esperar_ciclos(1);
    end procedure;

    procedure pulso_izq is
    begin
      pulso('1', '0');
    end procedure;

    procedure pulso_der is
    begin
      pulso('0', '1');
    end procedure;

    procedure comprobar_carril (constant esperado : in natural;
                                constant caso     : in string) is
    begin
      assert carril = std_logic_vector(to_unsigned(esperado, 3))
        report caso & ": se esperaba el carril " & integer'image(esperado) &
               " y esta en el " & integer'image(to_integer(unsigned(carril)))
        severity failure;
    end procedure;

    procedure comprobar_choque (constant esperado : in std_logic;
                                constant caso     : in string) is
    begin
      assert choque = esperado
        report caso & ": CHOQUE vale " & std_logic'image(choque) &
               " y deberia valer " & std_logic'image(esperado) &
               " (carril " & integer'image(to_integer(unsigned(carril))) &
               ", IZQ_CERCA " & integer'image(to_integer(unsigned(izq_cerca))) & ")"
        severity failure;
    end procedure;

    -- Cambia IZQ_CERCA y espera 1 ns para mirar CHOQUE (es combinacional).
    -- Despues de comprobarlo hay que volver al flanco de bajada con esperar_ciclos(1).
    procedure poner_izq_cerca (constant valor : in natural) is
    begin
      izq_cerca <= std_logic_vector(to_unsigned(valor, 3));
      wait for 1 ns;
    end procedure;
  begin
    -- reset: con RESET_N = '0' el coche esta en el carril 3, aunque llegue P_DER
    en    <= '1';
    p_der <= '1';
    esperar_ciclos(3);
    comprobar_carril(3, "reset");
    p_der   <= '0';
    en      <= '0';
    reset_n <= '1';
    esperar_ciclos(1);
    comprobar_carril(3, "reset (al soltarlo)");

    -- sin_en: con EN = '0' los botones no mueven el coche
    pulso_der;
    comprobar_carril(3, "sin_en");

    -- mover: con EN = '1', un carril por pulso
    en <= '1';
    pulso_der;
    comprobar_carril(4, "mover a la derecha");
    pulso_izq;
    comprobar_carril(3, "mover a la izquierda");

    -- dos_a_la_vez: si llegan los dos pulsos juntos, no se mueve
    pulso('1', '1');
    comprobar_carril(3, "dos_a_la_vez");

    -- tope_izquierda: no baja del carril 0
    pulso_izq;
    comprobar_carril(2, "tope_izquierda 1");
    pulso_izq;
    comprobar_carril(1, "tope_izquierda 2");
    pulso_izq;
    comprobar_carril(0, "tope_izquierda 3");
    pulso_izq;
    comprobar_carril(0, "tope_izquierda 4 (en el carril 0)");
    pulso_izq;
    comprobar_carril(0, "tope_izquierda 5 (en el carril 0)");

    -- tope_derecha: no pasa del carril 7
    for i in 1 to 7 loop
      pulso_der;
      comprobar_carril(i, "tope_derecha");
    end loop;
    pulso_der;
    comprobar_carril(7, "tope_derecha 8 (en el carril 7)");
    pulso_der;
    comprobar_carril(7, "tope_derecha 9 (en el carril 7)");

    -- choque_bordes: IZQ_CERCA = 2, asfalto 2..4. Desde el carril 7 hacia la izquierda.
    pulso_izq;                                -- carril 6
    pulso_izq;                                -- carril 5
    comprobar_carril(5, "choque_bordes");
    comprobar_choque('1', "choque_bordes, carril 5");
    pulso_izq;                                -- carril 4
    comprobar_choque('0', "choque_bordes, carril 4");
    pulso_izq;                                -- carril 3
    pulso_izq;                                -- carril 2
    comprobar_choque('0', "choque_bordes, carril 2");
    pulso_izq;                                -- carril 1
    comprobar_carril(1, "choque_bordes");
    comprobar_choque('1', "choque_bordes, carril 1");

    -- choque_derecha: IZQ_CERCA = 4, asfalto 4..6
    poner_izq_cerca(4);
    comprobar_choque('1', "choque_derecha, carril 1");
    esperar_ciclos(1);
    for i in 1 to 5 loop
      pulso_der;                              -- hasta el carril 6
    end loop;
    comprobar_carril(6, "choque_derecha");
    comprobar_choque('0', "choque_derecha, carril 6");
    pulso_der;                                -- carril 7
    comprobar_carril(7, "choque_derecha");
    comprobar_choque('1', "choque_derecha, carril 7");

    -- choque_sin_en: CHOQUE no depende de EN
    for i in 1 to 4 loop
      pulso_izq;                              -- hasta el carril 3
    end loop;
    comprobar_carril(3, "choque_sin_en");
    en <= '0';
    poner_izq_cerca(2);
    comprobar_choque('0', "choque_sin_en, IZQ_CERCA 2");
    poner_izq_cerca(4);
    comprobar_choque('1', "choque_sin_en, IZQ_CERCA 4");
    esperar_ciclos(1);

    -- reiniciar: lleva el coche al carril 5 y REINICIAR lo devuelve al 3,
    -- aunque en ese mismo ciclo llegue P_DER (REINICIAR tiene prioridad)
    en <= '1';
    pulso_der;
    pulso_der;
    comprobar_carril(5, "reiniciar (antes)");
    reiniciar <= '1';
    pulso_der;
    reiniciar <= '0';
    comprobar_carril(3, "reiniciar");

    report "COCHE: todas las pruebas OK" severity note;
    fin <= true;
    wait;
  end process;
end BEHAVIORAL;
