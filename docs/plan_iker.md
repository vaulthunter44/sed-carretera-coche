# Plan de Iker · TEMPORIZADOR, MARCADOR y PANTALLA

> **Cómo usar este plan:** es el plan de **Iker Muñoz Arriero**. Se hace tarea por tarea
> y en orden, marcando las casillas (`- [ ]` → `- [x]`). Cada tarea termina con un commit de
> Iker. Las normas del grupo están en `docs/normas.md`. No toques ficheros de Erick ni de Paula.

**Objetivo:** el ritmo del juego, la cuenta de puntos y todo lo que se ve en los 8 displays.

**Arquitectura:** `TEMPORIZADOR` divide los 100 MHz y da dos pulsos: el paso del juego, de
periodo variable, y el refresco de los displays. `MARCADOR` cuenta los puntos en 4 cifras BCD.
`PANTALLA` multiplexa los 8 dígitos y dibuja la carretera o los puntos.

**Herramientas:** VHDL-93, nvc (`bash sim/run.sh <modulo>`) o EDA Playground, y git.

**Diseño:** `docs/diseno.md`, secciones 2, 4.2, 4.3, 4.4 y 5. Las entidades de ahí se copian **tal cual**.

## Cómo empezar (una sola vez)

```bash
git clone <url del repo que os pase Erick>
cd trabajo_vhdl
git config user.name "Iker Muñoz Arriero"
git config user.email "<tu correo>"
brew install nvc        # si no lo tienes; si no, usa EDA Playground
```
Después lee `docs/normas.md` y empieza por la tarea 1.

## Restricciones globales

- Puertos solo `std_logic` / `std_logic_vector`; por dentro `NUMERIC_STD`. Nada de `std_logic_arith`.
- `RESET_N` es activo a nivel bajo y asíncrono. Un pulso dura un único ciclo.
- Cada registro se declara con su valor de reset como valor inicial (por ejemplo, contadores `:= 0`), para que funcione sin pulsar CPU_RESET.
- Los puntos cuentan también el paso en el que se choca (diseño, sección 7). No lo "corrijas".
- Displays **activos a nivel bajo**, con `SEG(6)=a ... SEG(0)=g`. Fila de lejos = `SEG(6)`, de medio = `SEG(0)` y de cerca = `SEG(3)`.
- El dígito `d` (ánodo `AN(d)`) muestra el carril `7 - d`. `ANCHO = 3` por defecto.
- VHDL-93, comentarios sin tildes y testbench con la señal `fin` (diseño, sección 5).
- La `PANTALLA` usa el `DECODER` de la P2, que Erick deja en `src/decoder.vhd` en su tarea 0.
  Si todavía no está, cópialo de la P2 solo para probar y **no lo subas**.

## Puntos delicados (cada uno tiene su prueba en la tarea indicada)

1. **`EN` baja a mitad de un periodo:** no puede salir un `TICK_PASO` suelto, y al volver a subir el periodo empieza de cero (tarea 1).
2. **Marcador en 9999:** se queda en 9999 y no vuelve a 0000 (tarea 2).
3. **`REINICIAR` y `SUMAR` a la vez:** gana `REINICIAR` (tarea 2).
4. **Bordes en los dígitos de los extremos:** un borde en el carril 0 se ve en AN7 y uno en el carril 7 en AN0 (tarea 3).
5. **Coche encima de un borde:** el segmento d y el punto decimal se encienden a la vez en el mismo dígito (tarea 3).

---

### Tarea 1: TEMPORIZADOR

**Ficheros:**
- Crear: `src/temporizador.vhd`
- Crear: `sim/temporizador_tb.vhd`

**Interfaces:**
- Consume: `VELOCIDAD(1 downto 0)` (SW sincronizados) y `EN` (de `FSM_JUEGO`). En el testbench los mueves tú.
- Produce: `TICK_PASO`, para `CARRETERA` y `MARCADOR`, y `TICK_REFR`, para `PANTALLA`.

- [ ] **Paso 1: escribir el testbench `temporizador_tb`** (con `CICLOS_MS = 2` y `CICLOS_REFR = 3`)

Con `CICLOS_MS = 2`, los periodos de `TICK_PASO` en ciclos son: `"00"` → 1600, `"01"` → 1200,
`"10"` → 800 y `"11"` → 500. Casos, en este orden:
- `refresco`: con `EN = '0'`, entre dos pulsos seguidos de `TICK_REFR` hay exactamente 3 ciclos, y cada pulso dura 1 ciclo.
- `sin_en`: con `EN = '0'` durante 2000 ciclos no sale ningún `TICK_PASO`.
- `periodo_11`: `VELOCIDAD = "11"` y `EN` sube a `'1'` → el primer `TICK_PASO` llega a los 500 ciclos (±1), y el segundo exactamente 500 ciclos después del primero. Cada pulso dura 1 ciclo.
- `periodos`: repite la medida entre dos pulsos seguidos con `"00"` (1600), `"01"` (1200) y `"10"` (800). Pon `EN = '0'` un ciclo antes de cambiar `VELOCIDAD`.
- `en_corta`: con `"11"`, `EN = '1'` durante 300 ciclos, `EN = '0'` durante 50 y otra vez `EN = '1'` → no sale ningún pulso hasta los 500 ciclos (±1) después de la segunda subida.

- [ ] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh temporizador`
Resultado esperado: error, porque todavía no existe `src/temporizador.vhd`.

- [ ] **Paso 3: escribir `src/temporizador.vhd`**

Usa la entidad de `docs/diseno.md`, sección 4.2. Lleva tres contadores: uno de 0 a
`CICLOS_MS-1` que da el "tick de 1 ms", otro de milisegundos hasta `periodo-1`, que da
`TICK_PASO`, y otro libre de 0 a `CICLOS_REFR-1`, que da `TICK_REFR`. Con `EN = '0'`, los dos
primeros se quedan a 0.

- [ ] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh temporizador`
Resultado esperado: `TEMPORIZADOR: todas las pruebas OK`.

- [ ] **Paso 5: commit**

```bash
git add src/temporizador.vhd sim/temporizador_tb.vhd
git commit -m "Añade el temporizador del juego y del refresco con su testbench"
git pull --rebase && git push
```

---

### Tarea 2: MARCADOR

**Ficheros:**
- Crear: `src/marcador.vhd`
- Crear: `sim/marcador_tb.vhd`

**Interfaces:**
- Consume: `SUMAR` (`TICK_PASO`) y `REINICIAR` (de `FSM_JUEGO`). En el testbench los mueves tú.
- Produce: `PUNTOS(15 downto 0)` en BCD, para `PANTALLA`.

- [ ] **Paso 1: escribir el testbench `marcador_tb`**

Casos, en este orden:
- `reset`: con `RESET_N = '0'` → `PUNTOS = x"0000"`.
- `uno`: un pulso de `SUMAR` → `x"0001"`.
- `decenas`: 9 pulsos más → `x"0010"`.
- `centenas`: más pulsos hasta llegar a `x"0099"`; uno más → `x"0100"`.
- `millares`: hasta `x"0999"`; uno más → `x"1000"`.
- `satura`: hasta `x"9999"`; dos pulsos más → sigue en `x"9999"`.
- `reiniciar_gana`: `REINICIAR = '1'` y `SUMAR = '1'` en el mismo ciclo → `x"0000"`.
- `reiniciar_nivel`: con `REINICIAR = '1'` mantenido, 5 pulsos de `SUMAR` → sigue en `x"0000"`.

Para llegar a un valor, usa un `procedure sumar(n)` que dé `n` pulsos.

- [ ] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh marcador`
Resultado esperado: error, porque todavía no existe `src/marcador.vhd`.

- [ ] **Paso 3: escribir `src/marcador.vhd`**

Usa la entidad de `docs/diseno.md`, sección 4.3. Son cuatro cifras de 0 a 9, como el
`counter` de la P2, con acarreo: cada cifra sube cuando todas las de su derecha valen 9. Si
las cuatro valen 9, no se suma nada.

- [ ] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh marcador`
Resultado esperado: `MARCADOR: todas las pruebas OK`.

- [ ] **Paso 5: commit**

```bash
git add src/marcador.vhd sim/marcador_tb.vhd
git commit -m "Añade el marcador BCD de 4 cifras con su testbench"
git pull --rebase && git push
```

---

### Tarea 3: PANTALLA

**Ficheros:**
- Crear: `src/pantalla.vhd`
- Crear: `sim/pantalla_tb.vhd`

**Interfaces:**
- Consume: `TICK_REFR` (tarea 1), `PUNTOS` (tarea 2), `MODO_PUNTOS` (de `FSM_JUEGO`), `IZQ_LEJOS`, `IZQ_MEDIO` e `IZQ_CERCA` (de `CARRETERA`, de Paula), `CARRIL` (de `COCHE`, de Paula) y el componente `DECODER(code : in 4 bits; led : out 7 bits)` de la P2. En el testbench, todo salvo el `DECODER` lo mueves tú.
- Produce: `AN(7 downto 0)`, `SEG(6 downto 0)` y `DP`, que van directos a los pines.

- [ ] **Paso 1: escribir el testbench `pantalla_tb`** (con `ANCHO = 3`)

Da los pulsos de `TICK_REFR` a mano y mira las salidas 1 ns después del flanco. Casos, en este orden:
- `barrido`: después del reset, `AN = "11111110"`. Tras cada pulso de `TICK_REFR`, el `'0'` pasa al
  siguiente ánodo (`"11111101"`, `"11111011"`, ...), y tras 8 pulsos vuelve a `"11111110"`.
- `carretera`: `MODO_PUNTOS = '0'`, `IZQ_LEJOS = 1`, `IZQ_MEDIO = 2`, `IZQ_CERCA = 4` y `CARRIL = 5`.
  Resultados esperados para cada dígito:

  | dígito (AN) | carril | SEG (a b c d e f g) | DP |
  |---|---|---|---|
  | 0 | 7 | `"1110111"` (d) | `'1'` |
  | 1 | 6 | `"1111111"` | `'1'` |
  | 2 | 5 | `"1111110"` (g) | `'0'` |
  | 3 | 4 | `"0111111"` (a) | `'1'` |
  | 4 | 3 | `"1110111"` (d) | `'1'` |
  | 5 | 2 | `"1111111"` | `'1'` |
  | 6 | 1 | `"1111110"` (g) | `'1'` |
  | 7 | 0 | `"0111111"` (a) | `'1'` |

- `coche_en_borde`: lo mismo, pero con `CARRIL = 3` → en el dígito 4, `SEG = "1110111"` y `DP = '0'`.
- `puntos`: `MODO_PUNTOS = '1'` y `PUNTOS = x"1234"` → dígito 0: `"1001100"` (4), dígito 1: `"0000110"` (3),
  dígito 2: `"0010010"` (2), dígito 3: `"1001111"` (1), dígitos 4 a 7: `"1111111"`, y `DP = '1'` en todos.

- [ ] **Paso 2: ejecutarlo y ver que falla**

Ejecuta: `bash sim/run.sh pantalla`
Resultado esperado: error, porque todavía no existe `src/pantalla.vhd`.

- [ ] **Paso 3: escribir `src/pantalla.vhd`**

Usa la entidad de `docs/diseno.md`, sección 4.4. Lleva un contador `dig` (0..7) con
`TICK_REFR`; `AN`, `SEG` y `DP` son combinacionales a partir de `dig` y de las entradas. Para
las cifras, elige con `dig` el nibble de `PUNTOS` y pásalo por un `DECODER` declarado como
`component`. Haz las comparaciones con enteros (`to_integer`).

- [ ] **Paso 4: ejecutarlo y ver que pasa**

Ejecuta: `bash sim/run.sh pantalla`
Resultado esperado: `PANTALLA: todas las pruebas OK`.

- [ ] **Paso 5: commit**

```bash
git add src/pantalla.vhd sim/pantalla_tb.vhd
git commit -m "Añade la pantalla multiplexada (carretera y puntos) con su testbench"
git pull --rebase && git push
```

---

### Tarea 4: tu parte de la memoria

- [ ] Escribe un apartado por módulo (TEMPORIZADOR, MARCADOR y PANTALLA): qué hace, su entidad,
  cómo funciona por dentro y la captura de las ondas de su testbench
  (`bash sim/run.sh <modulo> --ondas` y ábrelo con GTKWave, o EPWave en EDA Playground).
  Explica también por qué se multiplexan los displays. Pásaselo a Erick, que junta la memoria en Overleaf.

### Después: ampliación (cuando la base funcione en la placa)

**Velocidad creciente:** el `TEMPORIZADOR` acorta el periodo cada cierto número de pasos. La
concretamos entre los tres cuando el TOP funcione, porque añade una entrada al contrato.
