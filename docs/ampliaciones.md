# Ampliaciones · Carretera Coche

> **Estado:** propuesta de Erick (15-12-2026). Tenemos que aceptarla los tres antes de programar nada.
> **Entrega del trabajo: 15-01-2027.**
> Cada uno termina primero su parte de la base. Después puede programar y probar sus mejoras, cada
> una en su rama (sección 6). Lo que va **de una en una** es el paso al `TOP` y a la placa. En
> `main`, el contrato sigue siendo `docs/diseno.md` hasta que se fusiona cada mejora.

## 0. Por qué

- El tutor (Alberto Brunete) vio la propuesta y dijo que el trabajo de VHDL le parecía más sencillo.
  Sugirió tres cosas: **controlar el coche con un teclado USB**, **usar los LED RGB para indicar
  victoria o fracaso** y **usar el acelerómetro de la placa para controlar el coche** (inclinándola).
- Estas tres se suman a las tres mejoras que ya estaban en la propuesta: **velocidad creciente**,
  **niveles de dificultad** y **vidas** (en vez de tipos de coche). Son 6 en total, dos por persona.
- La rúbrica valora las "mejoras realizadas", y con estas el trabajo deja de ser sencillo.

## 1. Objetivos, lo que queda fuera y lo que sería un fracaso

**Objetivos**
- Las 6 mejoras funcionando en la placa, cada módulo nuevo o cambiado con su testbench en verde.
- Integrarlas **de una en una**, en el orden de la sección 6. Cada una se prueba en la placa
  antes de empezar la siguiente.

**Fuera de este trabajo**
- VGA, sonido o dos jugadores a la vez.
- Tipos de coche (las vidas los sustituyen).
- Un acelerómetro externo: se usa el integrado de la placa.
- El eje de cabeceo (pitch). Solo se usa la inclinación lateral (roll) para izquierda y derecha.

**Sería un fracaso, aunque "funcione"**
- Que una mejora rompa lo que ya funciona. Si una mejora no se termina, su rama no se fusiona y
  `main` sigue funcionando.
- Que el coche se mueva solo porque la placa está algo inclinada (por eso el acelerómetro se activa con SW15).
- Entregar una mejora que solo funciona en simulación, sin probarla en la placa.
- Cambiar un puerto de la base sin que lo sepan los demás.

## 2. Reparto

| Persona | Mejora de la propuesta | Sugerencia del tutor | Ficheros |
|---|---|---|---|
| Erick | Vidas (con pausa y reaparición) | Teclado USB | `fsm_juego`, `teclado` (nuevo), `top`, `constraints/top.xdc` |
| Iker | Velocidad creciente | LED RGB (récord) | `temporizador`, `marcador`, `pantalla` (solo `ANCHO`), `led_rgb` (nuevo) |
| Paula | Niveles de dificultad (ancho) | Acelerómetro | `carretera`, `coche`, `acelerometro` (nuevo) |

El reparto es una propuesta. Si alguien prefiere cambiar, se habla.

## 3. Cómo queda el juego

- **Velocidad creciente.** SW1–SW0 eligen la velocidad **inicial**. Durante la partida, la
  carretera va cada vez más rápida, hasta que es prácticamente imposible no chocar. No hay meta:
  **gana quien aguanta más**. Los puntos siguen siendo los pasos que ha bajado la carretera.
- **Vidas.** Se empieza con 3. Los LED LD0–LD2 ya no muestran el estado: muestran **las vidas
  que quedan** (`111`, `011`, `001`). En ESPERA están los 3 encendidos y en FIN, los 3 apagados.
- **Pausa y reaparición.** Al chocar con vidas de sobra, se apaga un LED de vida, el juego se para
  **1 s**, la carretera se pone recta y el coche vuelve al centro. **Los puntos y la velocidad se
  mantienen.** Al chocar con la última vida, la partida termina (FIN).
- **Récord y LED RGB.** Se guarda la mejor puntuación. En FIN, los dos LED RGB (LD16 y LD17) se
  encienden en **verde si la partida supera el récord** (y pasa a ser el nuevo récord) o en **rojo
  si no**. En ESPERA, JUEGO y PAUSA están apagados. En FIN, los 4 dígitos de la derecha muestran
  los puntos de la partida y **los 4 de la izquierda, el récord**. El récord **no se borra con
  CPU_RESET**: solo al programar la placa. Así se puede competir entre varias personas.
- **Dificultad.** SW3–SW2 eligen el ancho de la carretera: `00` → 3 carriles (como la base),
  `01` → 4 (fácil), `10` o `11` → 2 (difícil). El ancho se lee en ESPERA y no cambia durante la partida.
- **Mandos.** Hay tres, y funcionan a la vez:
  - **Botones:** BTNL y BTNR mueven el coche, y BTNC empieza o vuelve.
  - **Teclado USB:** ← y → mueven el coche, y Enter o espacio hacen lo mismo que BTNC.
  - **Acelerómetro:** solo con **SW15 subido**. Mientras la placa está inclinada a un lado, el
    coche se mueve un carril hacia ese lado nada más inclinarla y después uno cada 0,2 s.

## 4. Cambios en el contrato

Las reglas de la sección 2 de `diseno.md` siguen valiendo: reset asíncrono activo a nivel bajo,
valor inicial igual al de reset, puertos `std_logic`/`std_logic_vector`, VHDL-93 y un testbench
con la señal `fin`. **Solo hay una excepción:** el registro del récord (4.3).

### 4.1 FSM_JUEGO (Erick) · vidas, pausa y reaparición

```vhdl
entity FSM_JUEGO is
  generic ( CICLOS_PAUSA : positive := 100_000_000 );  -- 1 s a 100 MHz
  port (
    CLK         : in  std_logic;
    RESET_N     : in  std_logic;
    P_INI       : in  std_logic;                     -- pulso: BTNC, Enter o espacio
    CHOQUE      : in  std_logic;
    REINICIAR   : out std_logic;                     -- nivel: partida nueva (puntos y velocidad incluidos)
    REAPARECER  : out std_logic;                     -- nivel: carretera recta y coche al centro
    EN_JUEGO    : out std_logic;
    MODO_PUNTOS : out std_logic;
    LED_VIDAS   : out std_logic_vector(2 downto 0)   -- termometro: "111", "011", "001", "000"
  );
end FSM_JUEGO;
```

- Tiene cuatro estados (`ESPERA`, `JUEGO`, `PAUSA`, `FIN`), un registro `vidas` (de 0 a 3) y
  un contador para la pausa.
- Transiciones:
  - `ESPERA --P_INI--> JUEGO`, con `vidas = 3`.
  - `JUEGO --CHOQUE y vidas > 1--> PAUSA`: `vidas` baja en 1.
  - `JUEGO --CHOQUE y vidas = 1--> FIN`: `vidas` pasa a 0.
  - `PAUSA --CICLOS_PAUSA ciclos--> JUEGO`.
  - `FIN --P_INI--> ESPERA`.
  - `P_INI` en JUEGO o en PAUSA se ignora.

| Estado | REINICIAR | REAPARECER | EN_JUEGO | MODO_PUNTOS | LED_VIDAS |
|---|---|---|---|---|---|
| ESPERA | 1 | 0 | 0 | 0 | `"111"` |
| JUEGO  | 0 | 0 | 1 | 0 | según `vidas` |
| PAUSA  | 0 | 1 | 0 | 0 | según `vidas` (ya con una menos) |
| FIN    | 0 | 0 | 0 | 1 | `"000"` |

- Las salidas dependen solo de registros (el estado, `vidas`): sigue siendo de Moore.

### 4.2 TEMPORIZADOR (Iker) · velocidad creciente

Se le añaden un puerto y tres genéricos. El resto queda como en `diseno.md`, sección 4.2.

```vhdl
  generic (
    CICLOS_MS      : positive := 100_000;
    CICLOS_REFR    : positive := 100_000;
    PASOS_ACELERAR : positive := 10;     -- cada cuantos pasos se acorta el periodo
    DECREMENTO_MS  : positive := 25;     -- cuanto se acorta cada vez
    PERIODO_MIN_MS : positive := 100     -- periodo minimo
  );
  port (
    ...                                  -- los de diseno.md, seccion 4.2
    REINICIAR : in std_logic             -- nivel: vuelve al periodo inicial de VELOCIDAD
  );
```

- Hay un registro con el periodo actual, en ms.
  - Con `REINICIAR = '1'`, el periodo vale el de `VELOCIDAD` (800, 600, 400 o 250 ms). Como
    REINICIAR está a 1 en ESPERA, los interruptores se leen ahí; durante la partida ya no cuentan.
  - Cada `PASOS_ACELERAR` pulsos de `TICK_PASO`, el periodo baja `DECREMENTO_MS`, sin pasar de `PERIODO_MIN_MS`.
- Con `EN = '0'` (PAUSA, FIN) el periodo **se mantiene**: la reaparición no frena el juego. La
  cuenta de pasos para la siguiente aceleración también se mantiene; solo `REINICIAR` la pone a 0.
- Con los valores por defecto: desde 800 ms se llega al mínimo en 280 pasos, y desde 250 ms, en 60.
  Iker puede ajustar los números después de probarlo en la placa.

### 4.3 MARCADOR (Iker) · récord

```vhdl
entity MARCADOR is
  port (
    CLK       : in  std_logic;
    RESET_N   : in  std_logic;
    REINICIAR : in  std_logic;
    SUMAR     : in  std_logic;
    TERMINAR  : in  std_logic;                      -- nivel: '1' en FIN (va a MODO_PUNTOS)
    PUNTOS    : out std_logic_vector(15 downto 0);
    MEJOR     : out std_logic_vector(15 downto 0);  -- mejor puntuacion, en BCD (va a PANTALLA)
    BATIDO    : out std_logic                       -- '1' si la partida que termino supera el record
  );
end MARCADOR;
```

- Hay un registro `mejor` de 16 bits en BCD, con valor inicial `x"0000"`. **Excepción a la
  sección 2:** ni `RESET_N` ni `REINICIAR` lo borran, para que CPU_RESET no pierda el récord.
- En el primer ciclo con `TERMINAR = '1'` (hay que detectar el flanco de subida):
  - si `PUNTOS > mejor`, `BATIDO <= '1'` y `mejor <= PUNTOS`;
  - si no, `BATIDO <= '0'`.
- Comparar los 16 bits como `unsigned` vale con BCD, porque las cifras están ordenadas. Un empate
  no bate el récord.
- `BATIDO` se mantiene hasta `REINICIAR` o `RESET_N`, que lo ponen a 0.
- `MEJOR` es el registro `mejor`. No se puede llamar `RECORD`, porque es una palabra reservada de
  VHDL. Cuando una partida lo bate, en FIN vale lo mismo que `PUNTOS` y el RGB se enciende en verde.
- **PANTALLA (Iker)** recibe un puerto nuevo `MEJOR : in std_logic_vector(15 downto 0)`. En modo
  puntos, los dígitos 4 a 7 muestran `MEJOR` a través de un `DECODER`, igual que `PUNTOS` en los
  dígitos 0 a 3: el dígito 4 lleva las unidades y el 7 los millares. El punto decimal sigue apagado.

### 4.4 LED_RGB (Iker) · nuevo, `src/led_rgb.vhd`

```vhdl
entity LED_RGB is
  generic ( BRILLO : natural := 32 );               -- ciclo de trabajo: BRILLO / 256
  port (
    CLK     : in  std_logic;
    RESET_N : in  std_logic;
    MOSTRAR : in  std_logic;                        -- '1' en FIN (va a MODO_PUNTOS)
    BATIDO  : in  std_logic;
    RGB16   : out std_logic_vector(2 downto 0);     -- (2)=R (1)=G (0)=B
    RGB17   : out std_logic_vector(2 downto 0)
  );
end LED_RGB;
```

- Con `MOSTRAR = '0'`, todo apagado. Con `MOSTRAR = '1'`, los dos LED se encienden en verde si
  `BATIDO = '1'` y en rojo si no.
- **PWM:** a plena potencia deslumbran. Se usa un contador de 8 bits, y el color elegido se
  enciende mientras el contador sea menor que `BRILLO`.
- Hay que comprobar en el manual de la Nexys 4 DDR si los RGB son activos a nivel alto. Creemos que sí.

### 4.5 CARRETERA, COCHE y PANTALLA (Paula e Iker) · dificultad

- En los tres, el genérico `ANCHO` pasa a ser un **puerto**: `ANCHO : in std_logic_vector(2 downto 0)`.
  Toma los valores 2, 3 o 4, y `IZQ_MAX = 7 - ANCHO` se calcula con el valor del puerto.
- **Paula** cambia CARRETERA y COCHE. **Iker** cambia solo eso en PANTALLA.
- La posición inicial (`IZQ = 2` y el coche en el carril 3) vale para los tres anchos.
- El `TOP` le da a los tres un `ancho` que solo cambia en ESPERA (4.8), así que los módulos no
  tienen que preocuparse de que cambie a mitad de partida.

### 4.6 TECLADO (Erick) · nuevo, `src/teclado.vhd`

```vhdl
entity TECLADO is
  generic ( TIMEOUT_CICLOS : positive := 200_000 );  -- 2 ms sin bits: se descarta la trama
  port (
    CLK      : in  std_logic;
    RESET_N  : in  std_logic;
    PS2_CLK  : in  std_logic;   -- del conversor USB a PS/2 de la placa
    PS2_DATA : in  std_logic;
    K_IZQ    : out std_logic;   -- pulso al pulsar la flecha izquierda
    K_DER    : out std_logic;   -- pulso al pulsar la flecha derecha
    K_INI    : out std_logic    -- pulso al pulsar Enter o espacio
  );
end TECLADO;
```

- La placa lleva un microcontrolador que convierte el teclado USB a protocolo PS/2, así que en la
  FPGA solo llegan dos líneas. El teclado tiene que ser **con cable y sin hub** (sección 7).
- `PS2_CLK` y `PS2_DATA` pasan por un `SYNCHRNZR` cada uno. Los datos se leen en el flanco de bajada de `PS2_CLK`.
- **Trama de 11 bits:**
  - bit de inicio (`'0'`);
  - 8 bits de datos, empezando por el menos significativo;
  - paridad impar;
  - bit de parada (`'1'`).

  Si el inicio, la paridad o la parada no cuadran, se descarta la trama. Si pasan
  `TIMEOUT_CICLOS` sin bit nuevo, se empieza otra.
- **Códigos (set 2):**
  - ← es `E0 6B` y → es `E0 74`;
  - Enter es `5A` y espacio es `29`;
  - al soltar una tecla, llega `F0` delante de su código. Al soltar una flecha, `F0` va entre el
    `E0` y el código: `E0 F0 6B` y `E0 F0 74`.
- **Un pulso por pulsación, como los botones.** Si la tecla se mantiene, el teclado repite el
  código, pero no sale otro pulso hasta que llegue el de soltarla.

### 4.7 ACELEROMETRO (Paula) · nuevo, `src/acelerometro.vhd`

```vhdl
entity ACELEROMETRO is
  generic (
    CICLOS_SCLK    : positive := 50;          -- medio periodo de SCLK: SCLK a 1 MHz
    CICLOS_LECTURA : positive := 1_000_000;   -- una lectura cada 10 ms
    CICLOS_REPETIR : positive := 20_000_000;  -- inclinada: un pulso cada 200 ms
    UMBRAL         : natural  := 20           -- inclinacion minima, en cuentas (ver abajo)
  );
  port (
    CLK      : in  std_logic;
    RESET_N  : in  std_logic;
    EN       : in  std_logic;   -- SW15: con '0' no sale ningun pulso
    ACL_MISO : in  std_logic;
    ACL_MOSI : out std_logic;
    ACL_SCLK : out std_logic;
    ACL_CSN  : out std_logic;
    A_IZQ    : out std_logic;   -- pulso: placa inclinada a la izquierda
    A_DER    : out std_logic    -- pulso: placa inclinada a la derecha
  );
end ACELEROMETRO;
```

- El acelerómetro de la placa es un **ADXL362** y se habla con él por **SPI en modo 0**.
- **Al arrancar:** se escribe `0x02` en `POWER_CTL` (`0x2D`) para ponerlo en modo medida. La
  escritura es el comando `0x0A`, la dirección y el dato.
- **Cada `CICLOS_LECTURA`:** se lee el registro de 8 bits del eje lateral, con el comando `0x0B` y
  la dirección. Es `XDATA` (`0x08`) o `YDATA` (`0x09`), según cómo se coja la placa. El valor es
  con signo: en el rango de ±2 g, una cuenta son unos 16 mg, así que `UMBRAL = 20` son unos 19°.
- **Pulsos:**
  - Si el valor pasa de `+UMBRAL` o baja de `-UMBRAL`, la placa está inclinada hacia un lado.
  - Al empezar a estar inclinada sale un pulso hacia ese lado, y después uno cada
    `CICLOS_REPETIR` mientras siga inclinada.
  - Con `EN = '0'`, no sale nada.
- **Se comprueban en la placa:** qué eje usar, qué signo es la izquierda y el umbral. Las
  direcciones y los comandos, en la hoja de datos del ADXL362.

### 4.8 TOP (Erick)

- **Puertos nuevos:**
  - `SW` pasa a `std_logic_vector(3 downto 0)`, y se añade `SW15`;
  - `PS2_CLK` y `PS2_DATA`;
  - `ACL_MISO`, `ACL_MOSI`, `ACL_SCLK` y `ACL_CSN`;
  - `RGB16` y `RGB17`, de 3 bits cada uno.
- **Genérico nuevo:** `CICLOS_PAUSA`, para la simulación.
- Los 5 interruptores pasan por un `SYNCHRNZR` cada uno, con un `generate`.
- **Mandos:** los tres se juntan con una OR antes de llegar a COCHE y a la FSM:
  - `p_izq_total = p_izq or k_izq or a_izq`;
  - `p_der_total = p_der or k_der or a_der`;
  - `p_ini_total = p_ini or k_ini`.
- **Reaparecer:** CARRETERA y COCHE reciben `reiniciar or reaparecer` en su `REINICIAR`, así que
  no necesitan un puerto nuevo para eso. MARCADOR y TEMPORIZADOR reciben solo `reiniciar`.
- **Ancho:** un registro `ancho` que solo se carga mientras `reiniciar = '1'`, a partir de
  `sw_sync(3 downto 2)`, con la tabla de la sección 3.
- **Conexiones nuevas:**
  - `MODO_PUNTOS` va a `MARCADOR.TERMINAR` y a `LED_RGB.MOSTRAR`;
  - `BATIDO` va a `LED_RGB`, y `MEJOR` a `PANTALLA`;
  - `SW15` sincronizado va a `ACELEROMETRO.EN`;
  - `LED_VIDAS` va a `LED`.

**Pines nuevos** (comprobados contra el `Nexys4DDR_Master.xdc` de clase):

| Puerto | Pin | Puerto | Pin | Puerto | Pin |
|---|---|---|---|---|---|
| SW[2] | M13 | RGB16[2] (LED16_R) | N15 | ACL_MISO | E15 |
| SW[3] | R15 | RGB16[1] (LED16_G) | M16 | ACL_MOSI | F14 |
| SW15 | V10 | RGB16[0] (LED16_B) | R12 | ACL_SCLK | F15 |
| PS2_CLK | F4 | RGB17[2] (LED17_R) | N16 | ACL_CSN | D15 |
| PS2_DATA | B2 | RGB17[1] (LED17_G) | R11 | | |
| | | RGB17[0] (LED17_B) | G14 | | |

Todos con `IOSTANDARD LVCMOS33`. Hay que mirar en el ejemplo de teclado de Digilent si
`PS2_CLK` y `PS2_DATA` llevan `PULLUP true`.

## 5. Pruebas

Cada módulo nuevo o cambiado tiene su testbench, como en la base. Estos son los casos que no pueden faltar:

| Módulo | Casos |
|---|---|
| FSM_JUEGO | 3 choques seguidos: `111` → PAUSA `011` → JUEGO → PAUSA `001` → JUEGO → FIN `000`. La pausa dura `CICLOS_PAUSA` ciclos. `P_INI` en PAUSA se ignora. `REAPARECER` solo en PAUSA. Reset en PAUSA |
| TEMPORIZADOR | El periodo baja cada `PASOS_ACELERAR` pasos y se queda en el mínimo. `EN = '0'` no lo cambia. `REINICIAR` vuelve al de `VELOCIDAD` |
| MARCADOR | El primer FIN bate el récord (0000). Un FIN con menos puntos no lo bate. Un empate no lo bate. `RESET_N` no borra el récord. `MEJOR` sale bien |
| LED_RGB | Apagado sin `MOSTRAR`. Verde o rojo según `BATIDO`. El ciclo de trabajo es `BRILLO`/256 |
| CARRETERA, COCHE | Lo de la base con `ANCHO` = 2, 3 y 4: límites de giro y choque en los bordes |
| PANTALLA | Bordes en el sitio correcto con `ANCHO` = 2 y 4. En modo puntos, `MEJOR` en los dígitos 4 a 7 |
| TECLADO | Tramas generadas en el testbench: ← y → con `E0`, Enter y espacio, una tecla mantenida (repetida) da un solo pulso, paridad mal descartada y una trama cortada por el timeout |
| ACELEROMETRO | Un modelo del ADXL362 en el testbench: la escritura de `POWER_CTL` llega bien, y con un valor de eje por encima o por debajo del umbral salen pulsos, que se repiten. Con `EN = '0'` no sale nada |
| TOP | `top_tb` se actualiza en cada mejora que cambia lo que se ve. Con las vidas: `LED = "111"` en ESPERA, el primer choque lleva a PAUSA y el tercero a FIN (`"000"`). Con el récord: el RGB en FIN |

## 6. Orden de integración

Se empieza cuando la base funcione en la placa.

- **Ramas.** Cada mejora va en su propia rama (`mejora-vidas`, `mejora-velocidad`, etc.). Ahí su
  autor sube sus módulos y su testbench, y Erick el cambio del `TOP` y del `.xdc`.
- **Fusión.** Erick la fusiona con `main` cuando funciona en la placa. Así `main` siempre tiene un
  juego que funciona, y un puerto cambiado nunca rompe el `TOP` de los demás.
- **Una cada vez:** su testbench, después el `TOP`, después la placa y después la fusión.

1. **Vidas, pausa y reaparición** (Erick). Solo toca la FSM y el `TOP`.
2. **Velocidad creciente** (Iker). Al TEMPORIZADOR se le añade el puerto `REINICIAR`.
3. **Récord y LED RGB** (Iker). MARCADOR, PANTALLA (`MEJOR`) y LED_RGB.
4. **Teclado** (Erick).
5. **Dificultad** (Paula e Iker). `ANCHO` pasa a puerto en CARRETERA, COCHE y PANTALLA, todo en el mismo paso.
6. **Acelerómetro** (Paula). Es lo más difícil, así que conviene empezar a programarlo pronto en
   su rama, con su testbench, aunque se integre el último.

Así, dos de las tres sugerencias del tutor (RGB y teclado) entran pronto. Si se acaba el tiempo,
lo que esté integrado funciona y lo que falte se queda en su rama.

**Calendario.** La entrega es el 15-01-2027 y la placa solo se puede probar en el laboratorio,
así que hay que aprovechar cada sesión para probar todo lo que esté listo, aunque sean varias
mejoras a la vez. Antes de cada sesión, cada mejora que se vaya a probar tiene que tener su
testbench en verde y el `TOP` actualizado en su rama.

## 7. Decisiones y alternativas

**Cómo organizarlo.** Se valoraron tres maneras:
- **Primero el contrato y luego una mejora cada vez** (elegida): igual que la base, nadie espera a nadie y las piezas encajan.
- Cada uno a su aire y el contrato al final: se descartó porque la reaparición, las vidas, el
  récord y el ancho tocan a varios módulos y no encajarían.
- Nada nuevo hasta que la base funcione: se descartó porque dejaría las 6 mejoras para el final, con poco margen.

**Decisiones del grupo**
- 6 mejoras, no 3.
- La victoria es batir el récord: verde si lo superas, rojo si no.
- Vidas en LD0–LD2, con pausa de 1 s y reaparición al chocar.
- Acelerómetro integrado, activable con SW15.
- El récord se ve en los 4 dígitos de la izquierda durante FIN.

**Decisiones de Erick (se pueden cambiar)**
- Acelerómetro con "inclinar y mantener", con un pulso cada 0,2 s. Paula puede cambiarlo, porque
  las alternativas dan los mismos pulsos:
  - "inclinar = pulsar": hay que volver a la horizontal entre un movimiento y otro;
  - "ángulo = carril": habría que cambiar COCHE.
- Teclas: ← y → para moverse, y Enter o espacio para BTNC.
- LEDs de vida: los 3 encendidos en ESPERA y apagados en FIN.
- El récord sobrevive a CPU_RESET.
- Interruptores: SW3–SW2 eligen el ancho, y los anchos son 2, 3 y 4.
- Valores de la velocidad creciente: 25 ms cada 10 pasos, con un mínimo de 100 ms.
- Orden de integración, con el teclado antes que la dificultad, para que entren pronto las sugerencias del tutor.
- Ramas por mejora, que se fusionan con `main` cuando funcionan en la placa. Para las mejoras,
  esto cambia la norma de "todos en `main`".

**Teclado:** cualquiera con cable USB-A, básico, sin puertos USB propios (el conversor de la
placa no admite hubs) y que no sea inalámbrico. Uno de oficina sirve.

## 8. Lo que decide quien lo programa

- La implementación interna de cada módulo: contadores, máquinas de estados internas, cómo se
  hace el SPI o la recepción PS/2. Se pueden mirar los ejemplos de Digilent que pasó el tutor,
  pero el código es nuestro, con el estilo de la base.
- Los valores exactos de los genéricos (umbral, brillo, tiempos), ajustándolos en la placa.
- Qué hace PANTALLA durante la PAUSA (por defecto, la carretera recta con el coche en el centro,
  que es lo que sale solo con la reaparición).
