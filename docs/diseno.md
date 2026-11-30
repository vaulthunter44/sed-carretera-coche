# Diseño · Carretera Coche (SED 2026-27, Grupo 05)

Trabajo de VHDL de la oferta 7.1 para la placa **Nexys 4 DDR** (Vivado 2024.1).
Integrantes: Erick Mollinedo Lara, Paula Verdejo Rodríguez e Iker Muñoz Arriero.

Este documento es **el contrato entre los tres**. Cada uno programa sus módulos con
estas entidades y puertos exactos, y así las piezas encajan en el `TOP` sin tocar
nada. Si alguien necesita cambiar un puerto, lo habla antes con el grupo y lo
cambia primero aquí.

El plan de cada uno está en `docs/plan_erick.md`, `docs/plan_iker.md` y `docs/plan_paula.md`.

---

## 1. Qué hace el juego

- Los 8 displays de 7 segmentos son la carretera vista desde arriba. Cada dígito
  es un **carril**, y los segmentos **a**, **g** y **d** de cada dígito forman tres
  **filas**: lejos (a), medio (g) y cerca (d).
- Los **bordes** de la carretera son segmentos encendidos. El **coche** es el punto
  decimal (DP) del dígito en el que está, en la fila de cerca.
- En cada **paso** del juego la carretera baja una fila. La fila nueva que entra
  por arriba gira al azar un carril a la izquierda, un carril a la derecha o
  sigue recta.
- **BTNL** y **BTNR** mueven el coche un carril. **BTNC** empieza la partida.
  **CPU_RESET** reinicia todo.
- Los interruptores **SW1–SW0** eligen la velocidad del juego.
- Si el coche no está sobre el asfalto de la fila de cerca, **choca** y la
  partida termina. Los displays muestran entonces los puntos: un punto por
  cada paso que ha bajado la carretera durante la partida, incluido el paso
  en el que se choca.
- Los LEDs **LD0–LD2** indican el estado del juego: ESPERA, JUEGO o FIN.

```
           carril:  0 1 2 3 4 5 6 7
           dígito:  7 6 5 4 3 2 1 0     (AN7 es el de la izquierda)
lejos  (segm. a)    # . . . # . . .
medio  (segm. g)    . # . . . # . .
cerca  (segm. d)    . . # . C . # .     C = coche (punto decimal)
```

En el ejemplo, la fila de cerca tiene el asfalto en los carriles 3, 4 y 5 y
los bordes en el 2 y el 6. El coche va por el carril 4, así que no choca.

## 2. Convenciones comunes (todos los módulos)

- **Reloj:** `CLK`, de 100 MHz. Todo es síncrono al flanco de subida.
- **Reset:** `RESET_N`, activo a nivel bajo y **asíncrono**, igual que en la FSM de la P3:
  `if RESET_N = '0' then ... elsif rising_edge(CLK) then ... end if;`
- **Valor inicial = valor de reset:** cada señal que sea un registro se declara con el
  mismo valor que le da el reset (por ejemplo, `signal r : std_logic_vector(15 downto 0) := x"ACE1";`).
  La FPGA arranca con esos valores, así que el juego funciona nada más programar la placa,
  sin pulsar CPU_RESET.
- **Pulso:** una señal que vale `'1'` durante **un único ciclo** de reloj.
- **Tipos en los puertos:** solo `std_logic` y `std_logic_vector`. Por dentro se usa
  `IEEE.NUMERIC_STD` (`unsigned`, `to_integer`). No se usan `std_logic_arith` ni
  `std_logic_unsigned`.
- **Carriles:** van del 0 al 7 y ocupan 3 bits. El carril 0 es el dígito de la
  izquierda (AN7) y el 7 el de la derecha (AN0). El dígito `d` muestra el carril `7 - d`.
- **Filas de la carretera:** cada fila se guarda como `IZQ`, el primer carril de asfalto
  empezando por la izquierda. El asfalto ocupa los carriles `IZQ .. IZQ+ANCHO-1`, y los
  **bordes** (lo que se enciende) están en los carriles `IZQ-1` e `IZQ+ANCHO`.
- **`ANCHO = 3`**: es un genérico con valor por defecto 3. `IZQ` siempre está entre
  `IZQ_MIN = 1` e `IZQ_MAX = 7 - ANCHO` (= 4), para que los dos bordes se vean siempre.
- **Posición inicial:** carretera recta con `IZQ = 2` en las tres filas (asfalto en los
  carriles 2, 3 y 4) y el coche en el **carril 3**.
- **Displays:** en la Nexys 4 DDR los ánodos y los segmentos son **activos a nivel bajo**
  (`'0'` = encendido). Se usa el mismo orden que el `decoder` de la P2:
  `SEG(6)=a, SEG(5)=b, SEG(4)=c, SEG(3)=d, SEG(2)=e, SEG(1)=f, SEG(0)=g`.
  Por tanto: fila de lejos = `SEG(6)`, de medio = `SEG(0)` y de cerca = `SEG(3)`.
- **Código:** comentarios en castellano y sin tildes dentro de los `.vhd` (como en las
  prácticas). Una entidad por fichero, y el fichero se llama como la entidad, en minúsculas.

## 3. Bloques y conexiones

```
 BTNL ─┐                    P_IZQ, P_DER                         CARRIL ─────────────┐
 BTNR ─┼─► ENTRADAS ───────────────────────────────► COCHE ──────► CHOQUE ──┐        │
 BTNC ─┘        │ P_INI                                ▲ IZQ_CERCA          │        │
                ▼                                      │                    ▼        │
          ┌──────────────┐  REINICIAR, EN_JUEGO   CARRETERA ◄── LFSR   (a FSM_JUEGO)  │
          │  FSM_JUEGO   │──────────────────────►   │  ▲ TICK_PASO                   │
          └──────────────┘  MODO_PUNTOS, LED        │  │                             │
     SW1..0 ─► (sincroniz.) ─► TEMPORIZADOR ── TICK_PASO ─► MARCADOR ─► PUNTOS       │
                                   │ TICK_REFR                           │           │
                                   ▼                                     ▼           ▼
                                PANTALLA ◄── IZQ_LEJOS/MEDIO/CERCA, PUNTOS, CARRIL ──► AN, SEG, DP
```

| Señal del TOP | Sale de | Entra en |
|---|---|---|
| `p_izq`, `p_der` | ENTRADAS | COCHE |
| `p_ini` | ENTRADAS | FSM_JUEGO |
| `sw_sync(1..0)` | 2 × SYNCHRNZR (en el TOP) | TEMPORIZADOR (`VELOCIDAD`) |
| `reiniciar` | FSM_JUEGO | CARRETERA, COCHE, MARCADOR |
| `en_juego` | FSM_JUEGO | TEMPORIZADOR (`EN`), COCHE (`EN`) |
| `modo_puntos` | FSM_JUEGO | PANTALLA |
| `tick_paso` | TEMPORIZADOR | CARRETERA, MARCADOR (`SUMAR`) |
| `tick_refr` | TEMPORIZADOR | PANTALLA |
| `aleatorio(1..0)` | LFSR | CARRETERA |
| `izq_lejos`, `izq_medio`, `izq_cerca` | CARRETERA | PANTALLA (y `izq_cerca` también a COCHE) |
| `carril` | COCHE | PANTALLA |
| `choque` | COCHE | FSM_JUEGO |
| `puntos(15..0)` | MARCADOR | PANTALLA |

`TICK_PASO` solo se genera mientras `EN_JUEGO = '1'`, así que `SUMAR` se conecta
directamente a `tick_paso`.

## 4. Módulos (el contrato)

### 4.0 Bloques de las prácticas (paso 0 · Erick)

Se copian de las prácticas a `src/` con **dos únicos cambios**: a los registros
internos se les da un valor inicial `(others => '0')`, para que la simulación no
arranque con `'U'`, y se cambia el patrón del detector de flanco.

| Entidad | Fichero | Origen | Cambio |
|---|---|---|---|
| `SYNCHRNZR` | `src/synchrnzr.vhd` | P2 | valor inicial de `sreg` |
| `DEBOUNCER` | `src/debouncer.vhd` | P3 | ninguno (ya tiene valores iniciales) |
| `EDGEDTCTR` | `src/edgedtctr.vhd` | P2 | patrón `"011"` en vez de `"100"` y valor inicial de `sreg` |
| `DECODER` | `src/decoder.vhd` | P2 | solo `IEEE.STD_LOGIC_1164` (se quitan `std_logic_arith` y `std_logic_unsigned`, que no usa) |

En las prácticas, `EDGEDTCTR` daba el pulso **al soltar** el botón (`"100"`). En el juego
el pulso tiene que llegar **al pulsar** (`"011"`); si no, el coche reacciona con retraso.

### 4.1 ENTRADAS (Erick) · `src/entradas.vhd`

```vhdl
entity ENTRADAS is
  generic ( N_ANTIRREBOTE : positive := 1_000_000 );  -- 10 ms a 100 MHz
  port (
    CLK     : in  std_logic;
    BTN_IZQ : in  std_logic;   -- BTNL, activo a nivel alto
    BTN_DER : in  std_logic;   -- BTNR
    BTN_INI : in  std_logic;   -- BTNC
    P_IZQ   : out std_logic;   -- pulso al pulsar BTNL
    P_DER   : out std_logic;   -- pulso al pulsar BTNR
    P_INI   : out std_logic    -- pulso al pulsar BTNC
  );
end ENTRADAS;
```
- Es estructural: cada botón pasa por `SYNCHRNZR → DEBOUNCER(N_CICLOS => N_ANTIRREBOTE) → EDGEDTCTR`.
- Cada pulsación da **un solo pulso**, aunque el botón se mantenga pulsado (no hay repetición automática).
- Un rebote más corto que `N_ANTIRREBOTE` ciclos no da pulso.

### 4.2 TEMPORIZADOR (Iker) · `src/temporizador.vhd`

```vhdl
entity TEMPORIZADOR is
  generic (
    CICLOS_MS   : positive := 100_000;  -- ciclos de CLK en 1 ms
    CICLOS_REFR : positive := 100_000   -- ciclos de CLK entre dos TICK_REFR (1 ms)
  );
  port (
    CLK       : in  std_logic;
    RESET_N   : in  std_logic;
    VELOCIDAD : in  std_logic_vector(1 downto 0);  -- SW1..SW0 (ya sincronizados)
    EN        : in  std_logic;                     -- '1' solo en JUEGO
    TICK_PASO : out std_logic;                     -- pulso cada periodo de juego
    TICK_REFR : out std_logic                      -- pulso de refresco de displays
  );
end TEMPORIZADOR;
```
- Periodo de `TICK_PASO` según `VELOCIDAD`: `"00"` → 800 ms, `"01"` → 600 ms, `"10"` → 400 ms, `"11"` → 250 ms.
- Con `EN = '1'` de forma continua, `TICK_PASO` da un pulso cada `periodo_ms × CICLOS_MS` ciclos.
- Con `EN = '0'`, `TICK_PASO = '0'` y los contadores del paso vuelven a 0. Así, el primer
  pulso después de que `EN` suba llega tras un periodo completo (con un margen de ±1 ciclo).
- `TICK_REFR` es independiente de `EN`: da un pulso cada `CICLOS_REFR` ciclos.
- Con `RESET_N = '0'`, todos los contadores se ponen a 0.

### 4.3 MARCADOR (Iker) · `src/marcador.vhd`

```vhdl
entity MARCADOR is
  port (
    CLK       : in  std_logic;
    RESET_N   : in  std_logic;
    REINICIAR : in  std_logic;                      -- nivel: mientras valga '1', PUNTOS = 0000
    SUMAR     : in  std_logic;                      -- pulso: +1
    PUNTOS    : out std_logic_vector(15 downto 0)   -- 4 cifras BCD
  );
end MARCADOR;
```
- `PUNTOS(15..12)` son los millares, `(11..8)` las centenas, `(7..4)` las decenas y `(3..0)` las unidades.
- Está basado en el `counter` de la P2 (cuenta de 0 a 9), con acarreo entre cifras.
- `REINICIAR` tiene prioridad sobre `SUMAR`. Al llegar a **9999 se queda en 9999** (satura).
- En el TOP, `SUMAR` es directamente `tick_paso`, así que el paso en el que se choca también
  suma. Es así a propósito (ver sección 7).
- Con `RESET_N = '0'`, `PUNTOS` vale 0000.

### 4.4 PANTALLA (Iker) · `src/pantalla.vhd`

```vhdl
entity PANTALLA is
  generic ( ANCHO : positive := 3 );
  port (
    CLK         : in  std_logic;
    RESET_N     : in  std_logic;
    TICK_REFR   : in  std_logic;                     -- pasa al siguiente digito
    MODO_PUNTOS : in  std_logic;                     -- '0' carretera, '1' puntos
    IZQ_LEJOS   : in  std_logic_vector(2 downto 0);
    IZQ_MEDIO   : in  std_logic_vector(2 downto 0);
    IZQ_CERCA   : in  std_logic_vector(2 downto 0);
    CARRIL      : in  std_logic_vector(2 downto 0);
    PUNTOS      : in  std_logic_vector(15 downto 0);
    AN          : out std_logic_vector(7 downto 0);  -- activo a nivel bajo
    SEG         : out std_logic_vector(6 downto 0);  -- activo a nivel bajo, SEG(6)=a ... SEG(0)=g
    DP          : out std_logic                      -- activo a nivel bajo
  );
end PANTALLA;
```
- Tiene un contador de dígito `dig` (0..7) que avanza con cada `TICK_REFR` y vuelve a 0 después del 7. `RESET_N` lo pone a 0.
- `AN(dig) = '0'` y el resto de ánodos a `'1'`. Las salidas `AN`, `SEG` y `DP` son **combinacionales**: dependen de `dig` y de las entradas.
- **Modo carretera** (`MODO_PUNTOS = '0'`), con `c = 7 - dig`:
  - `SEG(6)` (a) se enciende si `c = IZQ_LEJOS - 1` o `c = IZQ_LEJOS + ANCHO`;
  - `SEG(0)` (g), igual pero con `IZQ_MEDIO`;
  - `SEG(3)` (d), igual pero con `IZQ_CERCA`;
  - `SEG(5)`, `SEG(4)`, `SEG(2)` y `SEG(1)` siempre apagados (`'1'`);
  - `DP = '0'` si `c = CARRIL`, y `'1'` en otro caso.
- **Modo puntos** (`MODO_PUNTOS = '1'`): los dígitos 0 a 3 muestran `PUNTOS` a través de un
  `DECODER` (el dígito 0 las unidades, `PUNTOS(3..0)`; el 3 los millares, `PUNTOS(15..12)`).
  Los dígitos 4 a 7 se quedan apagados (`SEG = "1111111"`) y `DP = '1'`.

### 4.5 LFSR (Paula) · `src/lfsr.vhd`

```vhdl
entity LFSR is
  port (
    CLK       : in  std_logic;
    RESET_N   : in  std_logic;
    ALEATORIO : out std_logic_vector(1 downto 0)
  );
end LFSR;
```
- Registro de 16 bits `r` que se desplaza **en cada ciclo**:
  `r <= r(14 downto 0) & (r(15) xor r(13) xor r(12) xor r(10))` (taps 16, 14, 13 y 11, de longitud máxima).
- Semilla `x"ACE1"`, como valor de reset y también como **valor inicial** de `r`. Nunca
  llega a `x"0000"`. Esto es importante: un LFSR a cero se queda a cero para siempre, y la
  carretera no giraría.
- `ALEATORIO <= r(1 downto 0)`.
- Como corre en todos los ciclos, también durante la ESPERA, cada partida sale distinta: depende de cuándo se pulse BTNC.

### 4.6 CARRETERA (Paula) · `src/carretera.vhd`

```vhdl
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
```
- Con `RESET_N = '0'` (asíncrono) o con `REINICIAR = '1'` (síncrono), las tres filas valen 2.
- Con `TICK_PASO = '1'` (y `REINICIAR = '0'`): `cerca <= medio`, `medio <= lejos` y `lejos <= nueva`.
- La fila `nueva` se calcula a partir de `lejos` y de `ALEATORIO`:
  `"01"` → `lejos - 1` (gira a la izquierda), `"10"` → `lejos + 1` (gira a la derecha),
  `"00"` o `"11"` → `lejos` (sigue recta). Nunca baja de `IZQ_MIN = 1` ni sube de
  `IZQ_MAX = 7 - ANCHO`: si se saldría, se queda igual.
- `REINICIAR` tiene prioridad sobre `TICK_PASO`. El 2 inicial solo vale si `ANCHO ≤ 5`.

### 4.7 COCHE (Paula) · `src/coche.vhd`

```vhdl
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
```
- Con `RESET_N = '0'` (asíncrono) o con `REINICIAR = '1'` (síncrono), `CARRIL = 3`.
- Con `EN = '1'`: `P_IZQ` resta 1 sin bajar de 0 y `P_DER` suma 1 sin pasar de 7. Si llegan los dos a la vez, el coche no se mueve.
- `CHOQUE` es **combinacional**: vale `'1'` si `CARRIL < IZQ_CERCA` o `CARRIL > IZQ_CERCA + ANCHO - 1`, y no depende de `EN`.

### 4.8 FSM_JUEGO (Erick) · `src/fsm_juego.vhd`

```vhdl
entity FSM_JUEGO is
  port (
    CLK         : in  std_logic;
    RESET_N     : in  std_logic;
    P_INI       : in  std_logic;                     -- pulso de BTNC
    CHOQUE      : in  std_logic;
    REINICIAR   : out std_logic;
    EN_JUEGO    : out std_logic;
    MODO_PUNTOS : out std_logic;
    LED_ESTADO  : out std_logic_vector(2 downto 0)   -- (0)=ESPERA (1)=JUEGO (2)=FIN
  );
end FSM_JUEGO;
```
- Tiene tres estados, `ESPERA`, `JUEGO` y `FIN`, y sigue el estilo de la P3: registro de estado con reset asíncrono, decodificador de estado siguiente y decodificador de salidas.
- Transiciones: `ESPERA --P_INI--> JUEGO --CHOQUE--> FIN --P_INI--> ESPERA`. Un `P_INI` durante `JUEGO` se ignora.
- Es una máquina de **Moore**:

| Estado | REINICIAR | EN_JUEGO | MODO_PUNTOS | LED_ESTADO |
|---|---|---|---|---|
| ESPERA | 1 | 0 | 0 | `"001"` |
| JUEGO | 0 | 1 | 0 | `"010"` |
| FIN | 0 | 0 | 1 | `"100"` |

En ESPERA se ve la carretera recta con el coche en el centro. En FIN se ven los
puntos, que se mantienen porque `REINICIAR = '0'` y no llegan más pasos.

### 4.9 TOP (Erick) · `src/top.vhd` y `constraints/top.xdc`

```vhdl
entity TOP is
  generic (
    N_ANTIRREBOTE : positive := 1_000_000;
    CICLOS_MS     : positive := 100_000;
    CICLOS_REFR   : positive := 100_000
  );
  port (
    CLK        : in  std_logic;
    CPU_RESETN : in  std_logic;
    BTNL       : in  std_logic;
    BTNR       : in  std_logic;
    BTNC       : in  std_logic;
    SW         : in  std_logic_vector(1 downto 0);
    LED        : out std_logic_vector(2 downto 0);
    AN         : out std_logic_vector(7 downto 0);
    SEG        : out std_logic_vector(6 downto 0);
    DP         : out std_logic
  );
end TOP;
```
- Es estructural, con `component` + `port map` como en las prácticas 2 y 3, y sigue las conexiones de la tabla de la sección 3.
- `CPU_RESETN` va directamente a todos los `RESET_N`, como en la P3.
- `SW(0)` y `SW(1)` pasan cada uno por un `SYNCHRNZR` antes de entrar en `VELOCIDAD`.

**Pines** (comprobar contra el `Nexys4DDR_Master.xdc` de clase):

| Puerto | Pin | Puerto | Pin | Puerto | Pin |
|---|---|---|---|---|---|
| CLK | E3 | SEG[6] (CA) | T10 | AN[0] | J17 |
| CPU_RESETN | C12 | SEG[5] (CB) | R10 | AN[1] | J18 |
| BTNC | N17 | SEG[4] (CC) | K16 | AN[2] | T9 |
| BTNL | P17 | SEG[3] (CD) | K13 | AN[3] | J14 |
| BTNR | M17 | SEG[2] (CE) | P15 | AN[4] | P14 |
| SW[0] | J15 | SEG[1] (CF) | T11 | AN[5] | T14 |
| SW[1] | L16 | SEG[0] (CG) | L18 | AN[6] | K2 |
| LED[0] | H17 | DP | H15 | AN[7] | U13 |
| LED[1] | K15 | | | | |
| LED[2] | J13 | | | | |

Todos van con `IOSTANDARD LVCMOS33`. El reloj lleva además
`create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports { CLK }];`.

## 5. Cómo se prueba cada módulo

- Cada módulo tiene su testbench en `sim/<modulo>_tb.vhd`, con la entidad `<modulo>_tb`, sin
  puertos y con `assert ... severity failure`, como en las prácticas 1 y 3.
- Los estímulos cambian en el flanco de **bajada** del reloj (como en `fsm_tb` de la P3), y el reloj tiene un periodo de 10 ns.
- Se usan genéricos pequeños para que la simulación sea corta (por ejemplo, `N_ANTIRREBOTE = 4`, `CICLOS_MS = 2` o `CICLOS_REFR = 3`).
- Para que la simulación termine sola, el reloj se para con una señal `fin`. Esto vale en
  VHDL-93, y así un `severity failure` siempre significa un fallo de verdad:
  ```vhdl
  signal fin : boolean := false;
  ...
  clk <= not clk after CLK_PERIOD / 2 when not fin else '0';
  ...
  -- al final del proceso de estimulos:
  report "<MODULO>: todas las pruebas OK" severity note;
  fin <= true;
  wait;
  ```
- **Con nvc** (simulador libre; se instala una sola vez con `brew install nvc`):
  `bash sim/run.sh <modulo>`. El script compila en **VHDL-93**, igual que Vivado por
  defecto, así que lo que pasa aquí también lo acepta Vivado. Con `--ondas` guarda las
  formas de onda para verlas en GTKWave.
- **Sin nvc**, en **EDA Playground**:
  - En `testbench.vhd` va el testbench.
  - En `design.vhd` van el módulo y los bloques que usa, con los bloques usados primero.
  - Simulador GHDL o Aldec Riviera-PRO, *Top entity* = `<modulo>_tb`, *Run* y *Open EPWave after run*.
  - La prueba es buena si sale el `report` final y ningún `assert` falla.
- El TOP se prueba en la placa (paso de integración de Erick).

## 6. Ampliaciones (cuando la base funcione en la placa)

Son las de la propuesta. Se concretan al acabar la base:
- **Velocidad creciente** (Iker): el `TEMPORIZADOR` acorta el periodo cada cierto número de pasos.
- **Niveles de dificultad** (Paula): la anchura de la carretera se elige con interruptores.
- **Tipos de coche / vidas** (Erick): varias vidas en los LEDs antes del FIN, o coches que se comportan distinto.

## 7. Decisiones y alternativas

- **Cómo se ve la carretera.** Se valoraron dos opciones:
  - **A:** la carretera en los 16 LEDs y los puntos en los displays. Es más simple, pero solo se ve la fila actual y las curvas llegan sin aviso.
  - **B:** la carretera en los displays, en tres filas.

  Elegimos **B** porque es lo que dice la propuesta entregada ("La carretera y el coche se muestran en los displays de 7 segmentos") y porque deja ver la curva antes de que llegue.
- **LEDs:** indican el estado (ESPERA/JUEGO/FIN), como la FSM de la P3. Las vidas quedan como ampliación.
- **Choque:** la partida acaba en el primer choque (versión base de la propuesta).
- **Puntos:** el paso en el que la carretera se mueve bajo el coche y provoca el choque
  también suma un punto. Si se chocara en el primer paso, se verían 0001. Quitar ese punto
  obligaría a retrasar `SUMAR` un ciclo y a cruzarlo con `CHOQUE`, y no merece la pena.
- **Arranque sin reset:** todos los registros tienen como valor inicial su valor de reset
  (sección 2). Sin esa regla, un LFSR que empezara a cero dejaría la carretera recta para
  siempre, y los testbenches no lo detectarían porque todos empiezan con reset.
- **Bordes encendidos y asfalto apagado.** Si se encendiera todo el arcén, la pantalla quedaría muy cargada con solo 3 filas.
- **Reparto:** cada uno tiene módulos que no dependen de los de los otros (sección 4), y el TOP los junta al final.
